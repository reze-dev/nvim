local M = {}
local overrides = {}

local markers = {
  "pyrightconfig.json", "pyproject.toml", "uv.lock", "setup.py", "setup.cfg", "requirements.txt", "Pipfile",
}

function M.root(file)
  return vim.fs.root(file, markers) or require("core.project").git_root(file) or vim.fs.dirname(file)
end

function M.interpreter(root)
  if overrides[root] then
    return overrides[root]
  end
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
  for _, dir in ipairs(dirs) do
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
      vim.api.nvim_buf_create_user_command(event.buf, "PythonInterpreter", function(opts)
        local root = M.root(vim.api.nvim_buf_get_name(event.buf))
        if opts.args == "" then
          vim.notify(M.interpreter(root) or "No Python interpreter found", vim.log.levels.INFO)
          return
        end

        local interpreter = vim.fs.normalize(vim.fn.fnamemodify(vim.fn.expand(opts.args), ":p"))
        if vim.fn.executable(interpreter) == 0 then
          vim.notify("Python interpreter is not executable: " .. interpreter, vim.log.levels.ERROR)
          return
        end
        overrides[root] = interpreter
        for _, client in ipairs(vim.lsp.get_clients({ bufnr = event.buf, name = "basedpyright" })) do
          client.settings.python = vim.tbl_extend("force", client.settings.python or {}, { pythonPath = interpreter })
          client:notify("workspace/didChangeConfiguration", { settings = client.settings })
        end
      end, { nargs = "?", complete = "file", desc = "Show or select the project's Python interpreter" })
    end,
  })
end

return M
