local plain_icons = vim.env.NVIM_PLAIN_ICONS == "1"

-- Harpoon 2 working-set keybindings
local function harpoon_add()
  if vim.bo.buftype == "" and vim.api.nvim_buf_get_name(0) ~= "" then
    require("core.harpoon").list():add()
  end
end

local function harpoon_menu()
  require("harpoon").ui:toggle_quick_menu(require("core.harpoon").list())
end

local harpoon_keys = {
  { "<leader>a", harpoon_add, desc = "Harpoon: add file" },
  { "<leader>ha", harpoon_add, desc = "Harpoon: add file" },
  { "<C-e>", harpoon_menu, desc = "Harpoon: toggle menu" },
  { "<leader>hh", harpoon_menu, desc = "Harpoon: toggle menu" },
  { "<leader>hr", function() require("core.harpoon").list():remove() end, desc = "Harpoon: remove file" },
  { "<leader>hf", function() require("core.harpoon").pick() end, desc = "Harpoon: find marked file" },
  { "[h", function() require("core.harpoon").list():prev() end, desc = "Harpoon: previous file" },
  { "]h", function() require("core.harpoon").list():next() end, desc = "Harpoon: next file" },
}
for index = 1, 9 do
  local function select() require("core.harpoon").list():select(index) end
  local desc = "Harpoon: file " .. index
  harpoon_keys[#harpoon_keys + 1] = { "<leader>h" .. index, select, desc = desc }
  if index <= 5 then
    harpoon_keys[#harpoon_keys + 1] = { "<leader>" .. index, select, desc = desc }
  end
end

-- Oil directory startup detection
local function needs_oil(path)
  return vim.startswith(path, "oil://") or vim.startswith(path, "oil-ssh://") or vim.fn.isdirectory(path) == 1
end

local directory_start = false
for _, arg in ipairs(vim.fn.argv()) do
  if needs_oil(arg) then
    directory_start = true
    break
  end
end

local function toggle_float_terminal()
  if vim.bo.buftype == "terminal" then
    vim.cmd.hide()
  else
    Snacks.terminal.toggle(nil, { cwd = require("core.project").root(), win = { position = "float" } })
  end
end

local oil_columns = {}
if not plain_icons then
  oil_columns[#oil_columns + 1] = "icon"
end
if vim.fn.has("win32") == 0 then
  oil_columns[#oil_columns + 1] = "permissions"
end
oil_columns[#oil_columns + 1] = "size"

return {
  -- ─── Harpoon 2 (Working-Set Navigation) ──────────────────────
  {
    "ThePrimeagen/harpoon",
    branch = "harpoon2",
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = harpoon_keys,
    config = function()
      require("core.harpoon").setup()
    end,
  },

  -- ─── Oil.nvim (Primary Filesystem Interface) ─────────────────
  {
    "stevearc/oil.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    lazy = not directory_start,
    init = function(plugin)
      if directory_start or not plugin.installed then
        return
      end
      local group = vim.api.nvim_create_augroup("OilDirectoryBootstrap", { clear = true })
      local function load_and_replay(ev)
        vim.api.nvim_del_augroup_by_id(group)
        require("core.pack").load("oil.nvim")
        vim.api.nvim_exec_autocmds(ev.event, { group = "Oil", buffer = ev.buf, modeline = false })
      end
      vim.api.nvim_create_autocmd("BufAdd", {
        group = group,
        nested = true,
        callback = function(ev)
          if ev.file ~= "" and vim.fn.isdirectory(ev.file) == 1 then
            load_and_replay(ev)
          end
        end,
      })
      vim.api.nvim_create_autocmd("BufReadCmd", {
        group = group,
        pattern = { "oil://*", "oil-ssh://*" },
        nested = true,
        callback = load_and_replay,
      })
      vim.api.nvim_create_autocmd("User", {
        group = group,
        pattern = "PackLoad",
        callback = function(ev)
          if ev.data == "oil.nvim" then
            vim.api.nvim_del_augroup_by_id(group)
          end
        end,
      })
    end,
    keys = {
      { "<leader>E", "<cmd>Oil --float<cr>", desc = "Open floating file explorer" },
      { "<leader>fe", function() require("oil").open(require("core.project").root()) end, desc = "Explore project root" },
      { "<leader>pe", function() require("oil").open(require("core.project").root()) end, desc = "Explore project root" },
      { "<leader>e", "<cmd>Oil<cr>", desc = "Open file explorer (Oil)" },
      {
        "<leader>fR",
        function()
          vim.ui.input({ prompt = "SSH destination (user@host or alias): " }, function(host)
            if not host or host == "" then return end
            if not host:match("^[%w_][%w_.@:-]*$") then
              vim.notify("Enter an SSH host or alias", vim.log.levels.WARN)
              return
            end
            require("oil").open("oil-ssh://" .. host .. "/")
          end)
        end,
        desc = "Browse remote files (SSH)",
      },
      { "-", "<cmd>Oil<cr>", desc = "Open parent directory" },
    },
    cmd = "Oil",
    opts = {
      default_file_explorer = true,
      columns = oil_columns,
      buf_options = {
        buflisted = false,
        bufhidden = "hide",
      },
      win_options = {
        wrap = false,
        signcolumn = "no",
        cursorcolumn = false,
        foldcolumn = "0",
        spell = false,
        list = false,
        conceallevel = 3,
        concealcursor = "nvic",
      },
      delete_to_trash = true,
      skip_confirm_for_simple_edits = true,
      prompt_save_on_select_new_entry = true,
      cleanup_delay_ms = 2000,
      lsp_file_methods = {
        timeout_ms = 1000,
        autosave_changes = false,
      },
      constrain_cursor = "editable",
      watch_for_changes = true,
      keymaps = {
        ["g?"] = "actions.show_help",
        ["<CR>"] = "actions.select",
        ["<C-v>"] = { "actions.select", opts = { vertical = true }, desc = "Open in vsplit" },
        ["<C-s>"] = { "actions.select", opts = { horizontal = true }, desc = "Open in hsplit" },
        ["<C-t>"] = { "actions.select", opts = { tab = true }, desc = "Open in new tab" },
        ["<C-p>"] = "actions.preview",
        ["<C-c>"] = "actions.close",
        ["q"] = "actions.close",
        ["<C-r>"] = "actions.refresh",
        ["-"] = "actions.parent",
        ["_"] = "actions.open_cwd",
        ["`"] = "actions.cd",
        ["~"] = { "actions.cd", opts = { scope = "tab" }, desc = ":tcd to the directory" },
        ["gs"] = "actions.change_sort",
        ["gx"] = "actions.open_external",
        ["g."] = "actions.toggle_hidden",
        ["g\\"] = "actions.toggle_trash",
      },
      use_default_keymaps = false,
      view_options = {
        show_hidden = true,
        is_hidden_file = function(name, _)
          return vim.startswith(name, ".")
        end,
        is_always_hidden = function(name, _)
          return name == ".." or name == ".git"
        end,
        natural_order = true,
        case_insensitive = false,
        sort = {
          { "type", "asc" },
          { "name", "asc" },
        },
      },
      float = {
        padding = 2,
        max_width = 90,
        max_height = 0,
        border = "rounded",
        win_options = {
          winblend = 0,
        },
      },
    },
  },

  -- ─── Snacks.nvim (Picker, Dashboard, Notifier, Terminal) ─────
  {
    "folke/snacks.nvim",
    priority = 1000,
    lazy = false,
    opts = {
      dashboard = {
        enabled = vim.fn.argc(-1) == 0,
        preset = {
          header = "NEOVIM  //  SYSTEMS IDE",
          keys = {
            { icon = plain_icons and "" or "󰈞 ", key = "f", desc = "Find files", action = ":lua Snacks.picker.files()" },
            { icon = plain_icons and "" or "󰱼 ", key = "g", desc = "Search text", action = ":lua Snacks.picker.grep()" },
            { icon = plain_icons and "" or "󰙅 ", key = "e", desc = "Explore files", action = ":Oil" },
            { icon = plain_icons and "" or " ", key = "r", desc = "Recent files", action = ":lua Snacks.picker.recent()" },
            { icon = plain_icons and "" or " ", key = "p", desc = "Projects", action = ":lua Snacks.picker.projects()" },
            { icon = plain_icons and "" or " ", key = "s", desc = "Restore session", action = ":lua require('persistence').load()" },
            { icon = plain_icons and "" or " ", key = "n", desc = "New buffer", action = ":ene | startinsert" },
            { icon = plain_icons and "" or "󰈆 ", key = "q", desc = "Quit", action = ":qa" },
          },
        },
        sections = {
          { section = "header", padding = 1 },
          { section = "keys", gap = 1, padding = 1 },
          function()
            local stats = require("core.pack").stats()
            return {
              align = "center",
              text = {
                { "⚡ Neovim loaded ", hl = "footer" },
                { stats.loaded .. "/" .. stats.count, hl = "special" },
                { string.format(" plugins in %.2f ms", stats.startuptime), hl = "footer" },
              },
            }
          end,
        },
      },
      input = { enabled = true },
      scope = { enabled = true },
      lazygit = { enabled = true },
      notifier = { enabled = true, style = "compact" },
      quickfile = { enabled = true },
      statuscolumn = { enabled = true },
    },
    config = function(_, opts)
      require("snacks").setup(opts)
      vim.ui.select = function(...)
        return Snacks.picker.select(...)
      end
      vim.api.nvim_create_autocmd("User", {
        pattern = "VeryLazy",
        once = true,
        callback = function()
          Snacks.config.picker = { enabled = true, icons = { files = { enabled = not plain_icons } } }
        end,
      })
    end,
    keys = {
      { "<C-/>", toggle_float_terminal, desc = "Toggle project terminal" },
      { "<C-_>", toggle_float_terminal, desc = "Toggle project terminal" },
      { "<leader>th", function()
        Snacks.terminal.toggle(nil, { cwd = require("core.project").root(), count = 2, win = { position = "bottom" } })
      end, desc = "Toggle horizontal project terminal" },
      { "<leader>tv", function()
        Snacks.terminal.toggle(nil, { cwd = require("core.project").root(), count = 3, win = { position = "right" } })
      end, desc = "Toggle vertical project terminal" },
      { "<leader>f/", function() Snacks.picker.lines() end, desc = "Find line in buffer" },
      { "<leader>ff", function() Snacks.picker.files({ cwd = require("core.project").root(), hidden = true }) end, desc = "Find files" },
      { "<leader>pf", function() Snacks.picker.files({ cwd = require("core.project").root(), hidden = true }) end, desc = "Find project files" },
      { "<leader>fg", function() Snacks.picker.grep({ cwd = require("core.project").root() }) end, desc = "Live grep" },
      { "<leader>pg", function() Snacks.picker.grep({ cwd = require("core.project").root() }) end, desc = "Grep in project" },
      { "<leader>fb", function() Snacks.picker.buffers() end, desc = "Find buffers" },
      { "<leader>fh", function() Snacks.picker.help() end, desc = "Help tags" },
      { "<leader>fr", function() Snacks.picker.recent() end, desc = "Recent files" },
      { "<leader>fd", function() Snacks.picker.diagnostics() end, desc = "Diagnostics" },
      { "<leader>fw", function() Snacks.picker.grep_word() end, desc = "Find word under cursor" },
      { "<leader>fk", function() Snacks.picker.keymaps() end, desc = "Keymaps" },
      { "<leader>fc", function() Snacks.picker.commands() end, desc = "Commands" },
      { "<leader>fm", function() Snacks.picker.marks() end, desc = "Marks" },
      { "<leader>fs", function() Snacks.picker.lsp_symbols() end, desc = "Document symbols" },
      { "<leader>fS", function() Snacks.picker.lsp_workspace_symbols() end, desc = "Workspace symbols" },
      { "<leader>fG", function() Snacks.picker.git_files({ cwd = require("core.project").root() }) end, desc = "Find tracked files" },
      { "<leader>fp", function() Snacks.picker.projects() end, desc = "Switch project" },
      { "<leader>pp", function() Snacks.picker.projects() end, desc = "Switch project" },
      { "<leader>fj", function() Snacks.picker.jumps() end, desc = "Jump history" },
      { "<leader>gH", function() Snacks.picker.git_log_file() end, desc = "Git file history" },
      { "<leader>gc", function() Snacks.picker.git_log() end, desc = "Git commits" },
      { "<leader>gt", function() Snacks.picker.git_status() end, desc = "Git status" },
      { "<leader><leader>", function() Snacks.picker.resume() end, desc = "Resume last search" },
      { "<leader>un", function() Snacks.notifier.hide() end, desc = "Dismiss notifications" },
      { "<leader>snl", "<cmd>messages 1<cr>", desc = "Last editor message" },
      { "<leader>snh", function() Snacks.notifier.show_history() end, desc = "Notification history" },
      { "<leader>sna", "<cmd>messages<cr>", desc = "Editor messages" },
      { "<leader>snd", function() Snacks.notifier.hide() end, desc = "Dismiss notifications" },
      { "<leader>gg", function() Snacks.lazygit() end, desc = "Lazygit" },
      { "<leader>gl", function() Snacks.lazygit.log() end, desc = "Lazygit log (cwd)" },
    },
  },

  -- ─── Flash ───────────────────────────────────────────────────
  {
    "folke/flash.nvim",
    opts = {},
    keys = {
      { "s", mode = { "x", "o" }, function() require("flash").jump() end, desc = "Flash jump" },
      { "S", mode = { "x", "o" }, function() require("flash").treesitter() end, desc = "Flash treesitter" },
      { "r", mode = "o", function() require("flash").remote() end, desc = "Remote Flash" },
      { "R", mode = { "o", "x" }, function() require("flash").treesitter_search() end, desc = "Treesitter search" },
      { "<c-s>", mode = { "c" }, function() require("flash").toggle() end, desc = "Toggle Flash search" },
    },
  },

  -- ─── Tmux Split Navigator ────────────────────────────────────
  {
    "christoomey/vim-tmux-navigator",
    cmd = { "TmuxNavigateLeft", "TmuxNavigateDown", "TmuxNavigateUp", "TmuxNavigateRight" },
    keys = {
      { "<C-h>", "<cmd>TmuxNavigateLeft<cr>", desc = "Navigate left (tmux-aware)" },
      { "<C-j>", "<cmd>TmuxNavigateDown<cr>", desc = "Navigate down (tmux-aware)" },
      { "<C-k>", "<cmd>TmuxNavigateUp<cr>", desc = "Navigate up (tmux-aware)" },
      { "<C-l>", "<cmd>TmuxNavigateRight<cr>", desc = "Navigate right (tmux-aware)" },
    },
    init = function()
      vim.g.tmux_navigator_no_mappings = 1
      vim.g.tmux_navigator_save_on_switch = 2
      vim.g.tmux_navigator_disable_when_zoomed = 1
    end,
  },

  -- ─── Persistence (Sessions) ──────────────────────────────────
  {
    "folke/persistence.nvim",
    event = "BufReadPre",
    keys = {
      { "<leader>qs", function() require("persistence").load() end, desc = "Restore session" },
      { "<leader>ql", function() require("persistence").load({ last = true }) end, desc = "Restore last session" },
      { "<leader>qd", function() require("persistence").stop() end, desc = "Don't save current session" },
      { "<leader>ss", function() require("persistence").load() end, desc = "Restore session" },
      { "<leader>sl", function() require("persistence").load({ last = true }) end, desc = "Restore last session" },
      { "<leader>sd", function() require("persistence").stop() end, desc = "Don't save current session" },
    },
    opts = {
      options = { "buffers", "curdir", "tabpages", "winsize", "help", "globals", "skiprtp" },
    },
  },
}
