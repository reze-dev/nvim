--[[
  ╔══════════════════════════════════════════════════════════════╗
  ║                    Neovim Configuration                      ║
  ║                     by reze · 2026                           ║
  ╚══════════════════════════════════════════════════════════════╝
--]]

vim.g.mapleader = " "
vim.g.maplocalleader = " "

vim.loader.enable()

-- Disable unused builtin plugins early before runtime/lazy initialization.
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
vim.g.loaded_remote_plugins = 1
vim.g.loaded_spellfile_plugin = 1
vim.g.loaded_nvim_dir_plugin = 1
vim.g.loaded_nvim_net_plugin = 1
vim.g.loaded_nvim_zip_plugin = 1

require("core.options")
require("core.keymaps")
require("core.autocmds")

if not require("core.bootstrap").setup() then
  return
end

require("lazy").setup({
  spec = require("plugins"),
  defaults = {
    lazy = false,
    version = false,
  },
  install = {
    missing = vim.env.NVIM_BOOTSTRAP == "1",
    colorscheme = { "habamax" },
  },
  pkg = {
    enabled = false,
  },
  checker = { enabled = false },
  change_detection = {
    notify = false,
  },
  rocks = {
    enabled = false,
  },
  performance = {
    rtp = {
      disabled_plugins = {
        "2html_plugin",
        "dir",
        "getscript",
        "getscriptPlugin",
        "gzip",
        "logipat",
        "matchit",
        "matchparen",
        "net",
        "netrwPlugin",
        "rplugin",
        "rrhelper",
        "spellfile",
        "spellfile_plugin",
        "tarPlugin",
        "tohtml",
        "tutor",
        "vimball",
        "vimballPlugin",
        "zip",
        "zipPlugin",
      },
    },
  },
  ui = {
    border = "rounded",
    icons = {
      cmd = " ",
      config = "",
      event = " ",
      ft = " ",
      init = " ",
      import = " ",
      keys = " ",
      lazy = "󰒲 ",
      loaded = "●",
      not_loaded = "○",
      plugin = " ",
      runtime = " ",
      require = "󰢱 ",
      source = " ",
      start = " ",
      task = "✔ ",
      list = {
        "●",
        "➜",
        "★",
        "‒",
      },
    },
  },
})
