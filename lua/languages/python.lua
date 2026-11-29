local M = {}
local overrides = {}
local debugpy_cache = {}

local markers = {
  "pyrightconfig.json", "pyproject.toml", "uv.lock", "setup.py", "setup.cfg", "requirements.txt", "Pipfile",
}

function M.root(file)
  if not file or file == "" then
    return vim.fn.getcwd()
  end
  return vim.fs.root(file, markers) or require("core.project").git_root(file) or vim.fs.dirname(file)
end

function M.venv_dirs(root)
  local workspace = vim.fs.root(root, "uv.lock") or root
  local dirs = {
    vim.env.UV_PROJECT_ENVIRONMENT or "",
    root .. "/.venv",
    root .. "/venv",
  }
  if workspace ~= root then
    dirs[#dirs + 1] = workspace .. "/.venv"
  end
  dirs[#dirs + 1] = vim.env.VIRTUAL_ENV or ""
  return dirs
end

function M.interpreter(root)
  if overrides[root] then
    return overrides[root]
  end
  for _, dir in ipairs(M.venv_dirs(root)) do
    if dir ~= "" then
      local python = vim.fs.joinpath(dir, "bin", "python")
      if vim.fn.executable(python) == 1 then
        return python
      end
    end
  end
  local python = vim.fn.exepath("python3")
  return python ~= "" and python or nil
end

--- Resolve a Python ecosystem tool binary (.venv/bin -> PATH -> Mason fallback).
function M.tool(root, exe)
  if root and root ~= "" then
    if overrides[root] then
      local override_tool = vim.fs.joinpath(vim.fs.dirname(overrides[root]), exe)
      if vim.fn.executable(override_tool) == 1 then
        return override_tool
      end
    end
    for _, dir in ipairs(M.venv_dirs(root)) do
      if dir ~= "" then
        local candidate = vim.fs.joinpath(dir, "bin", exe)
        if vim.fn.executable(candidate) == 1 then
          return candidate
        end
      end
    end
  end
  local path = vim.fn.exepath(exe)
  if path ~= "" then
    return path
  end
  local mason = vim.fn.stdpath("data") .. "/mason/bin/" .. exe
  if vim.fn.executable(mason) == 1 then
    return mason
  end
  return exe
end

function M.has_debugpy(python_exe)
  if not python_exe or python_exe == "" or vim.fn.executable(python_exe) ~= 1 then
    return false
  end
  if debugpy_cache[python_exe] ~= nil then
    return debugpy_cache[python_exe]
  end
  local ok, res = pcall(function()
    return vim.system({ python_exe, "-c", "import debugpy" }, { text = true }):wait()
  end)
  debugpy_cache[python_exe] = ok and res and res.code == 0 or false
  return debugpy_cache[python_exe]
end

local function venv_badge(root, interpreter)
  if not interpreter then
    return nil
  end
  local dir = vim.fs.basename(vim.fs.dirname(vim.fs.dirname(interpreter)))
  local proj_venv = root and (vim.fs.relpath(root, interpreter) ~= nil)
  if proj_venv and dir ~= "" then
    return "py:" .. dir
  end
  if vim.env.VIRTUAL_ENV and vim.fs.relpath(vim.env.VIRTUAL_ENV, interpreter) then
    return "py:" .. vim.fs.basename(vim.env.VIRTUAL_ENV)
  end
  return nil
end

function M.update_buffer_badge(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].filetype ~= "python" then
    return
  end
  local file = vim.api.nvim_buf_get_name(bufnr)
  local root = M.root(file ~= "" and file or vim.fn.getcwd())
  vim.b[bufnr].ide_python_venv = venv_badge(root, M.interpreter(root))
end

local function apply_interpreter(bufnr, root, interpreter)
  overrides[root] = interpreter
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "python" then
      local name = vim.api.nvim_buf_get_name(buf)
      if name == "" or M.root(name) == root then
        vim.b[buf].ide_python_venv = venv_badge(root, interpreter)
      end
    end
  end
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr, name = "basedpyright" })) do
    client.settings.python = vim.tbl_extend("force", client.settings.python or {}, { pythonPath = interpreter })
    client:notify("workspace/didChangeConfiguration", { settings = client.settings })
  end
  if package.loaded.lualine then
    require("lualine").refresh({ place = { "statusline" } })
  end
  vim.notify("Python interpreter for " .. vim.fs.basename(root) .. " → " .. interpreter, vim.log.levels.INFO)
end

function M.pick_interpreter(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  local file = vim.api.nvim_buf_get_name(bufnr)
  local root = M.root(file ~= "" and file or vim.fn.getcwd())
  local candidates = {}
  local seen = {}
  local function add(p)
    if p and p ~= "" and vim.fn.executable(p) == 1 then
      local norm = vim.fs.normalize(p)
      if not seen[norm] then
        seen[norm] = true
        candidates[#candidates + 1] = norm
      end
    end
  end
  add(M.interpreter(root))
  for _, dir in ipairs(M.venv_dirs(root)) do
    if dir ~= "" then
      add(vim.fs.joinpath(dir, "bin", "python"))
    end
  end
  add(vim.fn.exepath("python3"))
  candidates[#candidates + 1] = "Enter custom path..."

  vim.ui.select(candidates, { prompt = "Select Python interpreter:" }, function(choice)
    if not choice then
      return
    end
    if choice == "Enter custom path..." then
      vim.ui.input({ prompt = "Python path: ", default = root .. "/.venv/bin/python", completion = "file" }, function(raw)
        if not raw or raw == "" then
          return
        end
        local norm = vim.fs.normalize(vim.fn.fnamemodify(vim.fn.expand(raw), ":p"))
        if vim.fn.executable(norm) == 0 then
          vim.notify("Python interpreter is not executable: " .. norm, vim.log.levels.ERROR)
          return
        end
        apply_interpreter(bufnr, root, norm)
      end)
      return
    end
    apply_interpreter(bufnr, root, choice)
  end)
end

function M.command(root, args)
  if not overrides[root] and vim.fn.executable("uv") == 1 and vim.uv.fs_stat(root .. "/uv.lock")
      and vim.fn.executable(root .. "/.venv/bin/python") == 0 then
    return vim.list_extend({ "uv", "run", "--no-sync", "python" }, args)
  end
  local interpreter = M.interpreter(root)
  return interpreter and vim.list_extend({ interpreter }, args) or nil
end

function M.setup()
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("PythonToolchain", { clear = true }),
    pattern = "python",
    callback = function(event)
      M.update_buffer_badge(event.buf)

      vim.api.nvim_buf_create_user_command(event.buf, "PythonInterpreter", function(opts)
        local file = vim.api.nvim_buf_get_name(event.buf)
        local root = M.root(file ~= "" and file or vim.fn.getcwd())
        if opts.args == "" then
          vim.notify(M.interpreter(root) or "No Python interpreter found", vim.log.levels.INFO)
          return
        end

        local interpreter = vim.fs.normalize(vim.fn.fnamemodify(vim.fn.expand(opts.args), ":p"))
        if vim.fn.executable(interpreter) == 0 then
          vim.notify("Python interpreter is not executable: " .. interpreter, vim.log.levels.ERROR)
          return
        end
        apply_interpreter(event.buf, root, interpreter)
      end, { nargs = "?", complete = "file", desc = "Show or select the project's Python interpreter" })

      vim.keymap.set("n", "<leader>lp", function()
        M.pick_interpreter(event.buf)
      end, { buffer = event.buf, desc = "Python: select interpreter" })
    end,
  })
end

return M
