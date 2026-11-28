-- ─── Oil — File Explorer as a Buffer ──────────────────────────
return {
  "stevearc/oil.nvim",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  -- Must load at startup to hijack `nvim .` / `nvim <dir>` (netrw replacement)
  lazy = false,
  keys = {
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
    columns = {
      "icon",
      "size",
    },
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
}
