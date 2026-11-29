local M = {}

local function launch_terminal(command, root)
  if vim.fn.executable(command[1]) == 0 then
    vim.notify("Run executable unavailable: " .. command[1], vim.log.levels.WARN)
    return
  end
  Snacks.terminal.open(command, { cwd = root, interactive = false, win = { position = "bottom" } })
  vim.cmd.stopinsert()
end

function M.run(args)
  args = vim.list_extend({}, args or {})
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" or vim.bo.buftype ~= "" then
    vim.notify("Open a source file before running it", vim.log.levels.WARN)
    return
  end

  local project = require("core.project")
  local root = project.resolve()
  local ft = vim.bo.filetype

  if ft == "python" then
    local py_args = args[1] == "-m" and args or vim.list_extend({ file }, args)
    local command = require("languages.python").command(root, py_args)
    if not command then
      vim.notify("No Python interpreter found for " .. root, vim.log.levels.WARN)
      return
    end
    launch_terminal(command, root)
    return
  elseif ft == "go" then
    root = vim.fs.dirname(file)
    launch_terminal(require("languages.go").command(root, "run", vim.list_extend({ "." }, args)), root)
    return
  elseif ft == "rust" then
    launch_terminal(vim.list_extend({ "cargo", "run", "--" }, args), root)
    return
  elseif ft == "c" or ft == "cpp" or ft == "zig" then
    local exe = table.remove(args, 1)
    if exe then
      if vim.fn.isabsolutepath(exe) == 0 then
        exe = vim.fs.joinpath(root, exe)
      end
      launch_terminal(vim.list_extend({ exe }, args), root)
      return
    end

    local candidates = project.find_executables(root)
    if #candidates == 1 then
      launch_terminal(vim.list_extend({ candidates[1] }, args), root)
      return
    elseif #candidates > 1 then
      vim.ui.select(candidates, {
        prompt = "Select executable to run:",
        format_item = function(item)
          return vim.fs.relpath(root, item) or item
        end,
      }, function(choice)
        if choice then
          launch_terminal(vim.list_extend({ choice }, args), root)
        end
      end)
      return
    end
    vim.notify("No built executable found. Run :Build or pass :Run path/to/executable", vim.log.levels.WARN)
    return
  end

  vim.notify("No run command available for filetype: " .. ft, vim.log.levels.WARN)
end

return M
