return {
  -- ─── Conform — Authoritative Formatter ───────────────────────
  {
    "stevearc/conform.nvim",
    event = { "BufWritePre" },
    cmd = { "ConformInfo", "Format" },
    keys = {
      { "<leader>uf", "<cmd>FormatToggleBuf<cr>", desc = "Toggle format on save for buffer" },
      {
        "<leader>cf",
        function()
          require("conform").format({
            async = true,
            timeout_ms = 3000,
            lsp_format = "fallback",
          })
        end,
        mode = { "n", "v" },
        desc = "Format buffer/selection",
      },
    },
    opts = {
      formatters_by_ft = {
        c = { "clang-format" },
        cpp = { "clang-format" },
        rust = { "rustfmt" },
        go = function()
          local imports = vim.fn.executable("goimports-reviser") == 1 and "goimports-reviser" or "goimports"
          local fmt = vim.fn.executable("gofumpt") == 1 and "gofumpt" or "gofmt"
          return { imports, fmt }
        end,
        zig = { "zigfmt" },
        lua = { "stylua" },
        python = { "ruff_organize_imports", "ruff_format" },
        toml = { "taplo" },
        javascript = { "prettier" },
        typescript = { "prettier" },
        javascriptreact = { "prettier" },
        typescriptreact = { "prettier" },
        html = { "prettier" },
        css = { "prettier" },
        scss = { "prettier" },
        json = { "prettier" },
        jsonc = { "prettier" },
        yaml = { "prettier" },
        ["yaml.docker-compose"] = { "prettier" },
        ["yaml.helm-values"] = { "prettier" },
        hcl = { "terraform_fmt" },
        terraform = { "terraform_fmt" },
        ["terraform-vars"] = { "terraform_fmt" },
        markdown = { "prettier" },
        graphql = { "prettier" },
        nix = { "nixfmt", "alejandra", stop_after_first = true },
        fish = { "fish_indent" },
        sh = { "shfmt" },
        bash = { "shfmt" },
        sql = { "sqlfluff" },
      },
      format_on_save = function(bufnr)
        if vim.bo[bufnr].buftype ~= "" or vim.b[bufnr].bigfile or vim.b[bufnr].disable_autoformat or vim.g.disable_autoformat then
          return
        end
        local ft = vim.bo[bufnr].filetype
        if ft == "gitcommit" or ft == "gitrebase" or ft == "markdown" then
          return
        end
        local file = vim.api.nvim_buf_get_name(bufnr)
        if file ~= "" and vim.fs.root(file, ".nvim-format-off") then
          return
        end
        return {
          timeout_ms = 750,
          lsp_format = "fallback",
        }
      end,
    },
    config = function(_, opts)
      local conform = require("conform")
      local function python_ruff(_, ctx)
        local root = require("languages.python").root(ctx.filename)
        return require("languages.python").tool(root, "ruff")
      end
      opts.formatters = vim.tbl_deep_extend("force", opts.formatters or {}, {
        ruff_format = { command = python_ruff },
        ruff_organize_imports = { command = python_ruff },
      })
      conform.setup(opts)
      vim.api.nvim_create_user_command("Format", function()
        conform.format({ async = true, lsp_format = "fallback" })
      end, { desc = "Format the current buffer" })
    end,
    init = function()
      vim.api.nvim_create_user_command("FormatToggle", function()
        vim.g.disable_autoformat = not vim.g.disable_autoformat
        vim.notify("Autoformat " .. (vim.g.disable_autoformat and "disabled" or "enabled"), vim.log.levels.INFO)
      end, { desc = "Toggle autoformat on save" })

      vim.api.nvim_create_user_command("FormatToggleBuf", function()
        vim.b.disable_autoformat = not vim.b.disable_autoformat
        vim.notify("Autoformat (buffer) " .. (vim.b.disable_autoformat and "disabled" or "enabled"), vim.log.levels.INFO)
      end, { desc = "Toggle autoformat on save (buffer)" })
    end,
  },

  -- ─── nvim-lint — Supplemental Linting ────────────────────────
  {
    "mfussenegger/nvim-lint",
    event = { "BufReadPost", "BufWritePost", "InsertLeave" },
    cmd = "Lint",
    keys = {
      { "<leader>cl", "<cmd>Lint<cr>", desc = "Lint current buffer" },
    },
    opts = {
      -- c/cpp intentionally omitted: clangd --clang-tidy owns C/C++ analysis.
      linters_by_ft = {
        sh = { "shellcheck" },
        bash = { "shellcheck" },
        python = { "ruff" },
        go = { "golangcilint" },
        yaml = { "yamllint" },
        ["yaml.docker-compose"] = { "yamllint" },
        dockerfile = { "hadolint" },
        terraform = { "tflint" },
        ["terraform-vars"] = { "tflint" },
        hcl = { "tflint" },
        sql = { "sqlfluff" },
      },
    },
    config = function(_, opts)
      local lint = require("lint")
      lint.linters_by_ft = opts.linters_by_ft
      if lint.linters.ruff then
        lint.linters.ruff.cmd = function()
          local file = vim.api.nvim_buf_get_name(0)
          local python = require("languages.python")
          return python.tool(python.root(file ~= "" and file or vim.fn.getcwd()), "ruff")
        end
      end

      local lint_augroup = vim.api.nvim_create_augroup("NvimLint", { clear = true })
      local save_only = { tflint = true }
      local manual_only = { golangcilint = true }

      local function run_lint(event)
        local bufnr = vim.api.nvim_get_current_buf()
        if vim.bo[bufnr].buftype ~= "" or (event and vim.b[bufnr].bigfile) then
          return
        end
        local ft = vim.bo[bufnr].filetype
        if not ft or ft == "" then
          return
        end
        local linters = lint.linters_by_ft[ft] or {}
        if type(linters) ~= "table" or #linters == 0 then
          return
        end

        local valid_linters = {}
        for _, name in ipairs(linters) do
          local enabled = not event
            or (not manual_only[name] and (event == "BufWritePost" or not save_only[name]))
          local linter = enabled and lint.linters[name]
          if linter then
            local cmd = type(linter) == "table" and linter.cmd or name
            if type(cmd) == "function" then
              cmd = cmd()
            end
            if type(cmd) == "table" then
              cmd = cmd[1]
            end
            if type(cmd) == "string" and vim.fn.executable(cmd) == 1 then
              table.insert(valid_linters, name)
            end
          end
        end

        if #valid_linters > 0 then
          lint.try_lint(valid_linters)
        elseif not event then
          vim.notify("No available linter for " .. ft, vim.log.levels.WARN)
        end
      end

      vim.api.nvim_create_autocmd({ "BufWritePost", "BufReadPost", "InsertLeave" }, {
        group = lint_augroup,
        callback = function(ev)
          vim.api.nvim_buf_call(ev.buf, function() run_lint(ev.event) end)
        end,
      })

      vim.api.nvim_create_user_command("Lint", function()
        run_lint()
      end, { desc = "Trigger linting for current buffer" })
    end,
  },
}
