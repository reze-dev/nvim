local M = {}

function M.check()
  local health = vim.health
  health.start("Neovim IDE")
  if vim.fn.has("nvim-0.13") == 1 then
    health.ok("Neovim " .. tostring(vim.version()) .. " (vim.pack native)")
  elseif vim.fn.has("nvim-0.12") == 1 then
    health.ok("Neovim " .. tostring(vim.version()))
  else
    health.error("Neovim 0.12 or newer is required")
  end

  local pack = package.loaded["core.pack"] and require("core.pack").stats()
  if pack then
    health.info(string.format("vim.pack managed plugins: %d/%d currently loaded", pack.loaded, pack.count))
  end

  local theme = require("core.theme")
  local active = theme.read_base46_theme() or theme.DEFAULT_THEME
  local cache_file = theme.cache_dir .. "/" .. active .. ".luac"
  if vim.uv.fs_stat(cache_file) then
    health.ok("Base46 compiled theme cache active (" .. active .. ") → " .. cache_file)
  else
    health.info("Base46 theme cache not compiled yet (" .. active .. "); run :Base46Compile")
  end

  local tools = {
    ["Navigation"] = { "git", "rg", "fd" },
    ["Go"] = { "go", "gopls", "gofmt", "gofumpt", "goimports", "goimports-reviser", "dlv", "golangci-lint", "gomodifytags", "iferr", "impl" },
    ["Python"] = { "python3", "uv", "basedpyright-langserver", "ruff", "debugpy-adapter" },
    ["Rust"] = { "cargo", "rust-analyzer", "rustfmt", "codelldb" },
    ["C/C++"] = { "clangd", "clang-format", "clang-tidy", "cmake", "ninja", "make", "gdb", "codelldb" },
    ["Infrastructure"] = {
      "yaml-language-server", "helm_ls", "ansible-language-server",
      "terraform-ls", "nil", "shellcheck", "shfmt", "taplo", "sqlfluff",
    },
  }
  for name, executables in vim.spairs(tools) do
    health.start(name)
    for _, exe in ipairs(executables) do
      local path = vim.fn.exepath(exe)
      if path ~= "" then
        health.ok(exe .. " → " .. path)
      else
        health.warn(exe .. " is missing from PATH", { "See docs/dependencies.md for installation options." })
      end
    end
  end

  health.start("Project Python")
  local python = require("languages.python")
  local root = python.root(vim.api.nvim_buf_get_name(0)) or vim.fn.getcwd()
  local interpreter = python.interpreter(root)
  if interpreter then
    health.info("Interpreter for " .. root .. " → " .. interpreter)
  else
    health.warn("No Python interpreter found for " .. root)
  end
end

return M
