local plain_icons = vim.env.NVIM_PLAIN_ICONS == "1"

return {
  -- ─── Base46 Theme Architecture ───────────────────────────────
  {
    "AvengeMedia/base46",
    version = "v3.0",
    lazy = true,
  },

  -- ─── Web Devicons ────────────────────────────────────────────
  {
    "nvim-tree/nvim-web-devicons",
    lazy = true,
    opts = {},
  },

  -- ─── Evil-Lualine Statusline ─────────────────────────────────
  {
    "nvim-lualine/lualine.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    event = "VeryLazy",
    config = function()
      local lualine = require("lualine")
      local theme_mod = require("core.theme")

      local function hl_attr(group, attr, fallback)
        local ok, value = pcall(vim.api.nvim_get_hl, 0, { name = group, link = false })
        if not ok or not value[attr] then
          return fallback
        end
        if type(value[attr]) == "number" then
          return string.format("#%06x", value[attr])
        end
        return value[attr]
      end

      local cached_colors = nil
      local function colors()
        if cached_colors then
          return cached_colors
        end
        local base30, base16 = theme_mod.palette()
        if base30 then
          base16 = base16 or {}
          cached_colors = {
            bg = base30.statusline_bg or base30.black or base16.base00 or "#202328",
            fg = base30.white or base16.base05 or "#bbc2cf",
            muted = base30.grey_fg or base16.base03 or "#5c6370",
            yellow = base30.yellow or base30.sun or base16.base0A or "#ECBE7B",
            cyan = base30.cyan or base30.teal or base16.base0C or "#008080",
            green = base30.green or base30.vibrant_green or base16.base0B or "#98be65",
            orange = base30.orange or base16.base09 or "#FF8800",
            violet = base30.purple or base30.dark_purple or base16.base0E or "#a9a1e1",
            magenta = base30.pink or base30.baby_pink or base30.purple or base16.base0E or "#c678dd",
            blue = base30.blue or base30.nord_blue or base16.base0D or "#51afef",
            red = base30.red or base16.base08 or "#ec5f67",
          }
          return cached_colors
        end

        cached_colors = {
          bg = hl_attr("StatusLine", "bg", hl_attr("Normal", "bg", "#202328")),
          fg = hl_attr("StatusLine", "fg", hl_attr("Normal", "fg", "#bbc2cf")),
          muted = hl_attr("Comment", "fg", "#5c6370"),
          yellow = hl_attr("DiagnosticWarn", "fg", "#ECBE7B"),
          cyan = hl_attr("DiagnosticInfo", "fg", "#008080"),
          green = hl_attr("String", "fg", "#98be65"),
          orange = hl_attr("Number", "fg", "#FF8800"),
          violet = hl_attr("DiagnosticHint", "fg", "#a9a1e1"),
          magenta = hl_attr("Keyword", "fg", "#c678dd"),
          blue = hl_attr("Function", "fg", "#51afef"),
          red = hl_attr("DiagnosticError", "fg", "#ec5f67"),
        }
        return cached_colors
      end

      local function invalidate_colors()
        cached_colors = nil
      end

      local utility_fts = {
        oil = true,
        ["dap-view"] = true,
        ["dap-view-term"] = true,
        ["dap-repl"] = true,
        qf = true,
        help = true,
        man = true,
        ["nvim-undotree"] = true,
        ["neotest-summary"] = true,
        ["neotest-output"] = true,
        ["neotest-output-panel"] = true,
        checkhealth = true,
      }

      local conditions = {
        buffer_not_empty = function()
          return vim.bo.buftype == "" and vim.fn.empty(vim.fn.expand("%:t")) ~= 1
        end,
        hide_in_width = function()
          return vim.fn.winwidth(0) > 80
        end,
        source = function()
          return vim.bo.buftype == "" and not utility_fts[vim.bo.filetype]
        end,
      }

      local mode_colors
      local function mode_color()
        return mode_colors[vim.fn.mode():sub(1, 1)] or colors().red
      end

      local lsp_names, lsp_projects, git_projects = {}, {}, {}
      local function update_git(bufnr)
        local git = vim.b[bufnr].gitsigns_status_dict
        git_projects[bufnr] = git and git.root and vim.fs.basename(git.root) or nil
      end

      local function update_lsp(bufnr)
        if not vim.api.nvim_buf_is_valid(bufnr) then
          return
        end
        local names, project = {}, nil
        for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
          names[#names + 1] = client.name
          local root = client.root_dir
          if root and (not project or #root > #project or (#root == #project and root < project)) then
            project = root
          end
        end
        table.sort(names)
        lsp_names[bufnr] = table.concat(names, ", ")
        lsp_projects[bufnr] = project and vim.fs.basename(project) or nil
      end

      local group = vim.api.nvim_create_augroup("EvilineState", { clear = true })
      vim.api.nvim_create_autocmd({ "LspAttach", "LspDetach" }, {
        group = group,
        callback = function(ev)
          vim.schedule(function()
            update_lsp(ev.buf)
            lualine.refresh({ place = { "statusline" } })
          end)
        end,
      })
      vim.api.nvim_create_autocmd("User", {
        group = group,
        pattern = "GitSignsUpdate",
        callback = function(ev)
          if ev.data and ev.data.buffer and vim.api.nvim_buf_is_valid(ev.data.buffer) then
            update_git(ev.data.buffer)
          end
        end,
      })
      vim.api.nvim_create_autocmd("BufWipeout", {
        group = group,
        callback = function(ev)
          lsp_names[ev.buf], lsp_projects[ev.buf], git_projects[ev.buf] = nil, nil, nil
        end,
      })
      for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(bufnr) then
          update_git(bufnr)
          if package.loaded["vim.lsp"] then
            update_lsp(bufnr)
          end
        end
      end

      local function context_label()
        local ft = vim.bo.filetype
        local bt = vim.bo.buftype
        if ft == "oil" then
          local oil = package.loaded.oil
          local dir = oil and oil.get_current_dir()
          if dir then
            return "OIL " .. vim.fn.fnamemodify(dir:gsub("/$", ""), ":~")
          end
          return "OIL"
        elseif bt == "terminal" then
          local title = vim.b.term_title
          if type(title) == "string" and title ~= "" then
            return "TERM " .. vim.fn.fnamemodify(title, ":t")
          end
          return "TERM"
        elseif ft == "dap-view" or ft == "dap-view-term" or ft == "dap-repl" then
          return "DAP " .. ft:upper()
        elseif ft == "qf" then
          local info = vim.fn.getwininfo(vim.api.nvim_get_current_win())[1]
          return info and info.loclist == 1 and "LOCLIST" or "QUICKFIX"
        elseif ft == "help" or ft == "man" then
          return ft:upper() .. " " .. vim.fn.expand("%:t")
        elseif utility_fts[ft] then
          return ft:upper()
        end
        return ""
      end

      local function setup()
        local c = colors()
        mode_colors = {
          i = c.green,
          v = c.blue,
          V = c.blue,
          ["\22"] = c.blue,
          s = c.orange,
          S = c.orange,
          ["\19"] = c.orange,
          c = c.magenta,
          R = c.violet,
          r = c.cyan,
        }
        local config = {
          options = {
            component_separators = "",
            section_separators = "",
            globalstatus = true,
            disabled_filetypes = {
              statusline = { "dashboard", "snacks_dashboard", "lazy", "mason" },
            },
            theme = {
              normal = { c = { fg = c.fg, bg = c.bg } },
              inactive = { c = { fg = c.fg, bg = c.bg } },
            },
            refresh = {
              statusline = 1000,
            },
          },
          sections = {
            lualine_a = {},
            lualine_b = {},
            lualine_c = {},
            lualine_x = {},
            lualine_y = {},
            lualine_z = {},
          },
          inactive_sections = {
            lualine_a = {},
            lualine_b = {},
            lualine_c = {},
            lualine_x = {},
            lualine_y = {},
            lualine_z = {},
          },
        }

        local function ins_left(component)
          table.insert(config.sections.lualine_c, component)
        end

        local function ins_right(component)
          table.insert(config.sections.lualine_x, component)
        end

        ins_left({
          function()
            return "▊"
          end,
          color = function()
            return { fg = mode_color() }
          end,
          padding = { left = 0, right = 1 },
        })

        ins_left({
          function()
            return plain_icons and "NV" or ""
          end,
          color = function()
            return { fg = mode_color(), gui = "bold" }
          end,
          padding = { right = 1 },
        })

        ins_left({
          function()
            local buf = vim.api.nvim_get_current_buf()
            return lsp_projects[buf] or git_projects[buf] or ""
          end,
          cond = function()
            return conditions.source() and vim.fn.winwidth(0) > 95
          end,
          color = { fg = c.cyan, gui = "bold" },
        })

        ins_left({
          context_label,
          cond = function()
            return not conditions.source()
          end,
          color = { fg = c.blue, gui = "bold" },
        })

        ins_left({
          "filename",
          cond = function()
            return conditions.source() and conditions.buffer_not_empty()
          end,
          color = { fg = c.magenta, gui = "bold" },
          symbols = {
            modified = " ●",
            readonly = plain_icons and " RO" or " 󰌾",
            unnamed = "[No Name]",
            newfile = "[New]",
          },
        })

        ins_left({
          function()
            local idx = vim.b.ide_harpoon_index
            return idx and ("H:" .. idx) or ""
          end,
          cond = function()
            return conditions.source() and vim.b.ide_harpoon_index ~= nil
          end,
          color = { fg = c.orange, gui = "bold" },
        })

        ins_left({ "location", color = { fg = c.blue, gui = "bold" } })
        ins_left({ "progress", cond = conditions.source, color = { fg = c.violet, gui = "bold" } })

        ins_left({
          "diagnostics",
          sources = { "nvim_diagnostic" },
          cond = conditions.source,
          symbols = plain_icons and { error = "E", warn = "W", info = "I", hint = "H" }
            or { error = " ", warn = " ", info = " ", hint = "󰌵 " },
          diagnostics_color = {
            error = { fg = c.red },
            warn = { fg = c.yellow },
            info = { fg = c.cyan },
            hint = { fg = c.violet },
          },
        })

        ins_left({
          function()
            return "%="
          end,
        })

        ins_left({
          function()
            local buf = vim.api.nvim_get_current_buf()
            local names = lsp_names[buf]
            if not names or names == "" then
              return ""
            end
            local lsp_mod = package.loaded["core.lsp"]
            local prog = lsp_mod and lsp_mod.progress_text(buf)
            return prog and (names .. " (" .. prog .. ")") or names
          end,
          icon = plain_icons and "LSP:" or " LSP:",
          cond = function()
            return conditions.source() and conditions.hide_in_width()
          end,
          color = { fg = c.green, gui = "bold" },
        })

        ins_right({
          function()
            return vim.b.ide_python_venv or ""
          end,
          cond = function()
            return conditions.source() and vim.b.ide_python_venv ~= nil and vim.fn.winwidth(0) > 100
          end,
          color = { fg = c.cyan },
        })

        ins_right({
          function()
            return vim.g.ide_debug_active and "DEBUG" or ""
          end,
          color = { fg = c.orange, gui = "bold" },
        })

        ins_right({
          function()
            local build_mod = package.loaded["core.build"]
            return vim.b.ide_build_status or (build_mod and build_mod.status()) or ""
          end,
          color = function()
            local build_mod = package.loaded["core.build"]
            local st = vim.b.ide_build_status or (build_mod and build_mod.status())
            if st == "BUILD OK" then
              return { fg = c.green, gui = "bold" }
            elseif st == "BUILD FAILED" then
              return { fg = c.red, gui = "bold" }
            end
            return { fg = c.yellow, gui = "bold" }
          end,
        })

        ins_right({
          function()
            return vim.b.ide_test_status or ""
          end,
          color = function()
            local st = vim.b.ide_test_status
            if st == "TEST OK" then
              return { fg = c.green, gui = "bold" }
            elseif st == "TEST FAILED" then
              return { fg = c.red, gui = "bold" }
            end
            return { fg = c.cyan, gui = "bold" }
          end,
        })

        ins_right({
          "filetype",
          icons_enabled = false,
          cond = function()
            return vim.bo.filetype ~= "" and (not conditions.source()
              or (vim.fn.winwidth(0) > 105 and not vim.g.ide_debug_active and not vim.b.ide_build_status and not vim.b.ide_test_status))
          end,
          color = { fg = c.cyan },
        })

        ins_right({
          "o:encoding",
          fmt = string.upper,
          cond = function()
            return conditions.source() and vim.bo.fileencoding ~= "" and vim.bo.fileencoding ~= "utf-8"
          end,
          color = { fg = c.yellow, gui = "bold" },
        })

        ins_right({
          "fileformat",
          fmt = string.upper,
          icons_enabled = false,
          cond = function()
            return conditions.source() and vim.bo.fileformat ~= "unix"
          end,
          color = { fg = c.cyan, gui = "bold" },
        })

        ins_right({
          function()
            return vim.b.gitsigns_head or ""
          end,
          icon = plain_icons and "" or " ",
          color = { fg = c.violet, gui = "bold" },
        })

        ins_right({
          "diff",
          source = function()
            local status = vim.b.gitsigns_status_dict
            return status and { added = status.added, modified = status.changed, removed = status.removed }
          end,
          symbols = plain_icons and { added = "+", modified = "~", removed = "-" }
            or { added = " ", modified = "󰝤 ", removed = " " },
          diff_color = {
            added = { fg = c.green },
            modified = { fg = c.orange },
            removed = { fg = c.red },
          },
          cond = conditions.hide_in_width,
        })

        ins_right({
          function()
            return "▊"
          end,
          color = function()
            return { fg = mode_color() }
          end,
          padding = { left = 1 },
        })

        lualine.setup(config)
      end

      setup()
      vim.api.nvim_create_autocmd("ColorScheme", {
        group = vim.api.nvim_create_augroup("EvilineThemeRefresh", { clear = true }),
        callback = function()
          invalidate_colors()
          setup()
        end,
      })
    end,
  },

  -- ─── Bufferline ──────────────────────────────────────────────
  {
    "akinsho/bufferline.nvim",
    version = "*",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    event = "VeryLazy",
    keys = {
      { "<leader>bp", "<cmd>BufferLineTogglePin<cr>", desc = "Pin buffer" },
      { "<leader>bx", "<cmd>BufferLineCloseOthers<cr>", desc = "Close other buffers" },
      { "<leader>br", "<cmd>BufferLineCloseRight<cr>", desc = "Close buffers to the right" },
      { "<leader>bl", "<cmd>BufferLineCloseLeft<cr>", desc = "Close buffers to the left" },
      { "[b", "<cmd>BufferLineCyclePrev<cr>", desc = "Previous buffer" },
      { "]b", "<cmd>BufferLineCycleNext<cr>", desc = "Next buffer" },
    },
    opts = {
      options = {
        mode = "buffers",
        themable = true,
        numbers = "none",
        close_command = "bdelete %d",
        right_mouse_command = "bdelete %d",
        left_mouse_command = "buffer %d",
        middle_mouse_command = nil,
        indicator = {
          icon = "▎",
          style = "icon",
        },
        buffer_close_icon = plain_icons and "x" or "󰅖",
        modified_icon = "●",
        close_icon = "",
        left_trunc_marker = "",
        right_trunc_marker = "",
        max_name_length = 30,
        max_prefix_length = 30,
        truncate_names = true,
        tab_size = 21,
        diagnostics = "nvim_lsp",
        diagnostics_update_in_insert = false,
        diagnostics_indicator = function(count, level)
          local icons = plain_icons
              and { error = "E", warning = "W", info = "I", hint = "H" }
            or { error = "\u{F057}", warning = "\u{F071}", info = "\u{F06A}", hint = "\u{F0335}" }
          return (icons[level] or icons.info) .. count
        end,
        offsets = {
          {
            filetype = "oil",
            text = "  File Explorer",
            highlight = "Directory",
            text_align = "left",
            separator = true,
          },
        },
        color_icons = true,
        show_buffer_icons = not plain_icons,
        show_buffer_close_icons = true,
        show_close_icon = false,
        show_tab_indicators = true,
        show_duplicate_prefix = true,
        persist_buffer_sort = true,
        separator_style = "thin",
        enforce_regular_tabs = false,
        always_show_bufferline = false,
        hover = {
          enabled = true,
          delay = 200,
          reveal = { "close" },
        },
      },
    },
  },

  -- ─── Indent Guides ───────────────────────────────────────────
  {
    "lukas-reineke/indent-blankline.nvim",
    event = { "BufReadPost", "BufNewFile" },
    main = "ibl",
    opts = {
      indent = {
        char = "│",
        tab_char = "│",
      },
      scope = {
        show_start = false,
        show_end = false,
        include = {
          node_type = {
            ["*"] = {
              "argument_list", "arguments", "assignment_statement", "block", "chunk",
              "class", "do_block", "element", "except", "for", "function",
              "if_statement", "method", "object", "return_statement", "table", "try", "while",
            },
          },
        },
      },
      exclude = {
        filetypes = {
          "help", "dashboard", "snacks_dashboard", "lazy", "mason",
          "notify", "oil", "harpoon", "toggleterm", "dap-view", "dap-view-term", "dap-repl",
        },
      },
    },
    config = function(_, opts)
      local hooks = require("ibl.hooks")
      hooks.register(hooks.type.ACTIVE, function(bufnr)
        return not vim.b[bufnr].bigfile and not vim.b[bufnr].ibl_disable
      end)
      require("ibl").setup(opts)
    end,
  },

  -- ─── Inline Color Preview ────────────────────────────────────
  {
    "NvChad/nvim-colorizer.lua",
    main = "colorizer",
    ft = { "css", "scss", "html", "javascript", "typescript", "javascriptreact", "typescriptreact", "lua" },
    opts = {
      filetypes = { "css", "scss", "html", "javascript", "typescript", "javascriptreact", "typescriptreact", "lua" },
      user_default_options = {
        RGB = true,
        RRGGBB = true,
        names = false,
        RRGGBBAA = true,
        AARRGGBB = true,
        rgb_fn = true,
        hsl_fn = true,
        css = true,
        css_fn = true,
        mode = "background",
        tailwind = false,
        virtualtext = "■",
        always_update = false,
      },
    },
  },

  -- ─── Which-Key ───────────────────────────────────────────────
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
      preset = "modern",
      delay = 300,
      icons = {
        breadcrumb = "»",
        separator = "➜",
        group = "+",
        mappings = not plain_icons,
        rules = {},
      },
      spec = {
        { "<leader>f", group = "Find", icon = plain_icons and "" or " " },
        { "<leader>b", group = "Buffer", icon = plain_icons and "" or "󰓩 " },
        { "<leader>l", group = "LSP", icon = plain_icons and "" or " " },
        { "<leader>c", group = "Code/Build", icon = plain_icons and "" or "󰅩 " },
        { "<leader>r", group = "Rust", icon = plain_icons and "" or "󱘗 " },
        { "<leader>G", group = "Go", icon = plain_icons and "" or " " },
        { "<leader>h", group = "Harpoon", icon = plain_icons and "" or "󰛢 " },
        { "<leader>p", group = "Project", icon = plain_icons and "" or " ", mode = "n" },
        { "<leader>t", group = "Test/Terminal", icon = plain_icons and "" or "󰙨 " },
        { "<leader>d", group = "Debug", icon = plain_icons and "" or " " },
        { "<leader>u", group = "UI/Toggles", icon = plain_icons and "" or "󱄄 " },
        { "<leader>g", group = "Git", icon = plain_icons and "" or "󰊢 " },
        { "<leader>x", group = "Trouble/Diagnostics", icon = plain_icons and "" or "󰅙 " },
        { "<leader>s", group = "Session/Messages", icon = plain_icons and "" or "󰎟 " },
        { "<leader>sn", group = "Messages", icon = plain_icons and "" or "󰎟 " },
        { "<leader>q", group = "Quit/Session", icon = plain_icons and "" or "󰩈 " },
        { "<leader>e", icon = plain_icons and "" or "󰙅 " },
        { "<leader>E", icon = plain_icons and "" or "󰙅 " },
        { "<leader>a", icon = plain_icons and "" or "󰛢 " },
        { "<leader>w", icon = plain_icons and "" or "󰆓 " },
        { "<leader>L", icon = plain_icons and "" or "󰒲 " },
        { "<leader>lp", desc = "Python interpreter", icon = plain_icons and "" or " " },
        { "<leader>uu", desc = "Toggle Undotree", icon = plain_icons and "" or "󰕌 " },
        { "[h", desc = "Harpoon prev", icon = "󰛢 " },
        { "]h", desc = "Harpoon next", icon = "󰛢 " },
        { "[b", desc = "Prev buffer", icon = "󰓩 " },
        { "]b", desc = "Next buffer", icon = "󰓩 " },
        { "[t", desc = "Prev TODO", icon = "󰍡 " },
        { "]t", desc = "Next TODO", icon = "󰍡 " },
        { "[T", desc = "Prev failed test", icon = "󰙨 " },
        { "]T", desc = "Next failed test", icon = "󰙨 " },
        { "[d", desc = "Prev diagnostic", icon = "󰅙 " },
        { "]d", desc = "Next diagnostic", icon = "󰅙 " },
        { "[e", desc = "Prev error", icon = " " },
        { "]e", desc = "Next error", icon = " " },
        { "[g", desc = "Prev git hunk", icon = "󰊢 " },
        { "]g", desc = "Next git hunk", icon = "󰊢 " },
        { "[q", desc = "Prev quickfix", icon = "󰁨 " },
        { "]q", desc = "Next quickfix", icon = "󰁨 " },
      },
      win = {
        border = "rounded",
        padding = { 1, 2 },
        title = true,
        title_pos = "center",
        zindex = 1000,
      },
      layout = {
        width = { min = 20 },
        spacing = 3,
      },
      keys = {
        scroll_down = "<c-d>",
        scroll_up = "<c-u>",
      },
      show_help = true,
      show_keys = true,
      triggers = {
        { "<auto>", mode = "nxsot" },
      },
    },
    keys = {
      {
        "<leader>?",
        function()
          require("which-key").show({ global = false })
        end,
        desc = "Buffer-local keymaps (which-key)",
      },
    },
  },

  -- ─── TODO Comments ───────────────────────────────────────────
  {
    "folke/todo-comments.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    event = { "BufReadPost", "BufNewFile" },
    cmd = { "TodoTrouble", "TodoQuickFix", "TodoLocList" },
    keys = {
      { "]t", function() require("todo-comments").jump_next() end, desc = "Next TODO" },
      { "[t", function() require("todo-comments").jump_prev() end, desc = "Previous TODO" },
      { "<leader>ft", "<cmd>TodoTrouble<cr>", desc = "Find TODOs (Trouble)" },
      { "<leader>fT", "<cmd>TodoQuickFix keywords=TODO,FIX,FIXME<cr>", desc = "Find TODO/FIX/FIXME (quickfix)" },
    },
    opts = {
      signs = true,
      sign_priority = 8,
      keywords = {
        FIX = { icon = plain_icons and "F " or "\u{F188}", color = "error", alt = { "FIXME", "BUG", "FIXIT", "ISSUE" } },
        TODO = { icon = plain_icons and "T " or "\u{F00C}", color = "info" },
        HACK = { icon = plain_icons and "H " or "\u{F490}", color = "warning" },
        WARN = { icon = plain_icons and "W " or "\u{F071}", color = "warning", alt = { "WARNING", "XXX" } },
        PERF = { icon = plain_icons and "P " or "\u{F43A} ", alt = { "OPTIM", "PERFORMANCE", "OPTIMIZE" } },
        NOTE = { icon = plain_icons and "N " or "\u{F0368}", color = "hint", alt = { "INFO" } },
        TEST = { icon = plain_icons and "t " or "\u{F0668} ", color = "test", alt = { "TESTING", "PASSED", "FAILED" } },
      },
      merge_keywords = true,
      highlight = {
        multiline = true,
        multiline_pattern = "^.",
        multiline_context = 10,
        before = "",
        keyword = "wide",
        after = "fg",
        pattern = [[.*<(KEYWORDS)\s*:]],
        comments_only = true,
        max_line_len = 400,
        exclude = { "oil", "dap-view", "dap-repl" },
      },
      search = {
        command = "rg",
        args = { "--color=never", "--no-heading", "--with-filename", "--line-number", "--column" },
        pattern = [[\b(KEYWORDS):]],
      },
    },
  },

  -- ─── Trouble ─────────────────────────────────────────────────
  {
    "folke/trouble.nvim",
    cmd = { "Trouble" },
    keys = {
      { "<leader>xx", "<cmd>Trouble diagnostics toggle<cr>", desc = "Diagnostics (Trouble)" },
      { "<leader>xX", "<cmd>Trouble diagnostics toggle filter.buf=0<cr>", desc = "Buffer diagnostics (Trouble)" },
      { "<leader>xs", "<cmd>Trouble symbols toggle focus=false<cr>", desc = "Symbols (Trouble)" },
      { "<leader>xl", "<cmd>Trouble lsp toggle focus=false win.position=right<cr>", desc = "LSP references (Trouble)" },
      { "<leader>xL", "<cmd>Trouble loclist toggle<cr>", desc = "Location list (Trouble)" },
      { "<leader>xQ", "<cmd>Trouble qflist toggle<cr>", desc = "Quickfix list (Trouble)" },
    },
    opts = {},
  },
}
