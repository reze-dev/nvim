local M = {}

local running = {}
local statuses = {}
local active_titles = {}

local commands = {
  ["Cargo.toml"] = { "cargo", "build", "--message-format=short" },
  ["build.zig"] = { "zig", "build" },
  ["Makefile"] = { "make" },
  ["makefile"] = { "make" },
  ["GNUmakefile"] = { "make" },
  ["build.ninja"] = { "ninja" },
}

local function notify_lualine()
  local lualine = package.loaded.lualine
  if lualine then
    lualine.refresh({ place = { "statusline" } })
  end
end

local function update_project_buffers(project_root, status)
  statuses[project_root] = status
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(bufnr) and vim.bo[bufnr].buftype == "" then
      local name = vim.api.nvim_buf_get_name(bufnr)
      if name ~= "" and vim.fs.relpath(project_root, name) then
        vim.b[bufnr].ide_build_status = status
      end
    end
  end
  notify_lualine()
end

function M.status(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  local local_status = vim.b[bufnr].ide_build_status
  if local_status then
    return local_status
  end
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name ~= "" then
    for root, status in pairs(statuses) do
      if vim.fs.relpath(root, name) then
        return status
      end
    end
  end
end

local function finish(id, directory, title, tab, result)
  -- Give errorformat the build directory so relative compiler paths resolve
  -- correctly even if the user switched windows before the process finished.
  local lines = { "Build directory: " .. directory }
  for _, stream in ipairs({ result.stdout or "", result.stderr or "" }) do
    vim.list_extend(lines, vim.split(stream, "\n", { plain = true, trimempty = true }))
  end
  local ok = result.code == 0 and result.signal == 0
  local canceled = result.signal == 15
  local status = canceled and "canceled" or ok and "succeeded" or "failed"
  if vim.fn.getqflist({ id = id }).id == id then
    vim.fn.setqflist({}, "r", {
      id = id,
      title = title .. " (" .. status .. ")",
      lines = lines,
      efm = "%-DBuild directory: %f,%f:%l:%c: %m,%f:%l: %m," .. vim.o.errorformat,
    })
    if not ok and not canceled and vim.api.nvim_get_current_tabpage() == tab and vim.fn.getqflist({ id = 0 }).id == id then
      vim.cmd.copen()
    end
  end
  vim.notify(title .. " " .. status, (ok or canceled) and vim.log.levels.INFO or vim.log.levels.ERROR)
end

local function start(cmd, root, project_root)
  if running[project_root] then
    vim.notify("Build already running in " .. (active_titles[project_root] or root), vim.log.levels.WARN)
    return
  end
  if vim.fn.executable(cmd[1]) == 0 then
    vim.notify("Build tool missing from PATH: " .. cmd[1], vim.log.levels.ERROR)
    return
  end
  local title = table.concat(cmd, " ") .. " · " .. root
  vim.fn.setqflist({}, " ", { title = title .. " (running)" })
  local id = vim.fn.getqflist({ id = 0 }).id
  local tab = vim.api.nvim_get_current_tabpage()
  local buf = vim.api.nvim_get_current_buf()
  active_titles[project_root] = title
  vim.b[buf].ide_build_status = "BUILD"
  update_project_buffers(project_root, "BUILD")

  local function on_exit(result)
    running[project_root] = nil
    active_titles[project_root] = nil
    local status = result.signal == 15 and "BUILD CANCELED"
      or (result.code == 0 and result.signal == 0) and "BUILD OK"
      or "BUILD FAILED"
    if vim.api.nvim_buf_is_valid(buf) then
      vim.b[buf].ide_build_status = status
    end
    update_project_buffers(project_root, status)
    finish(id, root, title, tab, result)
  end

  local ok, process = pcall(
    vim.system,
    cmd,
    { cwd = root, text = true, env = { NO_COLOR = "1" } },
    vim.schedule_wrap(on_exit)
  )
  if ok then
    running[project_root] = process
  else
    on_exit({ code = 1, stderr = tostring(process) })
  end
end

local function read_tasks(root)
  local path = vim.fs.joinpath(root, ".nvim-tasks.json")
  if vim.fn.filereadable(path) == 0 then
    return nil, path
  end
  local ok, tasks = pcall(vim.json.decode, table.concat(vim.fn.readfile(path), "\n"))
  if not ok or type(tasks) ~= "table" then
    return nil, path
  end
  return tasks, path
end

local function cmake_configure_cmd(build_type, preset)
  if preset then
    return { "cmake", "--preset", preset }
  end
  local bdir = build_type == "Release" and "build/release" or "build"
  local cmd = { "cmake", "-S", ".", "-B", bdir, "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON", "-DCMAKE_BUILD_TYPE=" .. build_type }
  if vim.fn.executable("ninja") == 1 then
    vim.list_extend(cmd, { "-G", "Ninja" })
  end
  return cmd
end

function M.run(args)
  local project = require("core.project")
  local root, manifest = project.resolve()
  local task, profile = args[1], args[2]
  local command = commands[manifest]
  local cwd = root

  if manifest == "go.mod" or manifest == "go.work" then
    command = require("languages.go").command(root, "build", { manifest == "go.work" and "all" or "./..." })
  elseif manifest == "Cargo.toml" then
    if task == "check" or task == "clippy" then
      command = { "cargo", task, "--message-format=short" }
    elseif task == "release" then
      command = { "cargo", "build", "--release", "--message-format=short" }
    elseif task == "debug" then
      command = { "cargo", "build", "--message-format=short" }
    elseif task then
      command = nil
    end
  elseif manifest == "build.zig" then
    if task == "release" then
      command = { "zig", "build", "-Doptimize=ReleaseSafe" }
    elseif task == "debug" then
      command = { "zig", "build" }
    elseif task then
      command = nil
    end
  elseif manifest == "CMakeLists.txt" then
    if task == "configure" then
      command = cmake_configure_cmd("Debug", profile)
    elseif task == "debug" or task == "release" then
      local btype = task == "release" and "Release" or "Debug"
      local dir = task == "release" and vim.fs.joinpath(root, "build/release") or project.cmake_dir(root)
      if dir and vim.uv.fs_stat(dir .. "/CMakeCache.txt") then
        cwd = dir
        command = { "cmake", "--build", ".", "--config", btype }
      else
        command = cmake_configure_cmd(btype)
      end
    elseif task == "preset" then
      if not profile then
        local _, build_presets = project.cmake_presets(root)
        if #build_presets == 0 then
          vim.notify("No buildPresets found in CMakePresets.json", vim.log.levels.WARN)
          return
        end
        vim.ui.select(build_presets, { prompt = "CMake build preset:" }, function(choice)
          if choice then
            start({ "cmake", "--build", "--preset", choice }, root, root)
          end
        end)
        return
      end
      command = { "cmake", "--build", "--preset", profile }
    elseif not task then
      cwd = project.cmake_dir(root)
      if not cwd or not vim.uv.fs_stat(cwd .. "/CMakeCache.txt") then
        vim.notify("Run :Build configure or set b:cmake_build_dir to an existing build tree.", vim.log.levels.WARN)
        return
      end
      command = { "cmake", "--build", "." }
    else
      command = nil
    end
  elseif task then
    command = nil
  end

  if not command then
    vim.notify("No build command for this project and task", vim.log.levels.WARN)
    return
  end
  start(command, cwd, root)
end

function M.task(name)
  local root = require("core.project").resolve()
  local tasks, path = read_tasks(root)
  if not tasks then
    vim.notify("No valid project task file at " .. path, vim.log.levels.WARN)
    return
  end
  local command = tasks[name]
  if type(command) ~= "table" or not vim.islist(command) or #command == 0
      or not vim.iter(command):all(function(arg) return type(arg) == "string" end) then
    vim.notify("Expected an argv array for task '" .. name .. "' in " .. path, vim.log.levels.ERROR)
    return
  end
  start(command, root, root)
end

function M.complete_tasks(arg_lead)
  local root = require("core.project").resolve()
  local tasks = read_tasks(root)
  if not tasks then
    return {}
  end
  local names = {}
  for k in pairs(tasks) do
    if arg_lead == "" or vim.startswith(k, arg_lead) then
      names[#names + 1] = k
    end
  end
  table.sort(names)
  return names
end

function M.pick_task()
  local root = require("core.project").resolve()
  local tasks, path = read_tasks(root)
  if not tasks then
    vim.notify("No valid project task file at " .. path, vim.log.levels.WARN)
    return
  end
  local names = vim.tbl_keys(tasks)
  table.sort(names)
  if #names == 0 then
    vim.notify("No tasks defined in " .. path, vim.log.levels.WARN)
    return
  end
  vim.ui.select(names, {
    prompt = "Run task:",
    format_item = function(name)
      local cmd = tasks[name]
      return type(cmd) == "table" and (name .. "  (" .. table.concat(cmd, " ") .. ")") or name
    end,
  }, function(choice)
    if choice then
      M.task(choice)
    end
  end)
end

function M.stop()
  local root = require("core.project").resolve()
  local process = running[root]
  if process and not process:is_closing() then
    process:kill(15)
  else
    vim.notify("No build is running for this project", vim.log.levels.INFO)
  end
end

return M
