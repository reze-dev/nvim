-- ─── LSP & Self-Bootstrapping External Tooling ───────────────
return {
  {
    "mason-org/mason.nvim",
    cmd = { "Mason", "MasonInstall", "MasonUpdate", "MasonUninstall" },
    build = ":MasonUpdate",
    init = function()
      vim.api.nvim_create_autocmd("User", {
        pattern = "VeryLazy",
        once = true,
        callback = function()
          local marker = vim.fn.stdpath("data") .. "/mason/.primary-bootstrapped"
          if not vim.uv.fs_stat(marker) then
            require("core.toolchain").bootstrap_primary()
          end
        end,
      })
    end,
    opts = {
      PATH = "append",
      ui = {
        border = "rounded",
        icons = {
          package_installed = "✓",
          package_pending = "➜",
          package_uninstalled = "✗",
        },
      },
    },
  },
  {
    "WhoIsSethDaniel/mason-tool-installer.nvim",
    dependencies = { "mason-org/mason.nvim" },
    cmd = {
      "MasonToolsInstall", "MasonToolsInstallSync",
      "MasonToolsUpdate", "MasonToolsUpdateSync", "MasonToolsClean",
    },
    opts = function()
      return {
        run_on_start = false,
        auto_update = false,
        ensure_installed = require("core.toolchain").mason_ensure_installed(),
      }
    end,
  },
  {
    "neovim/nvim-lspconfig",
    event = "FileType " .. table.concat({
      "rust", "c", "cpp", "objc", "objcpp", "cuda", "proto", "lua", "python",
      "go", "gomod", "gowork", "gotmpl", "javascript", "javascriptreact",
      "typescript", "typescriptreact", "html", "css", "scss", "less", "json", "jsonc",
      "yaml", "yaml.docker-compose", "yaml.ansible", "yaml.helm-values", "helm", "dockerfile",
      "terraform", "terraform-vars", "hcl", "toml", "zig", "zir", "sh", "bash", "nix",
      "xml", "xsd", "xsl", "xslt", "svg", "cmake", "markdown", "markdown.mdx", "groovy",
    }, ","),
    config = function()
      local core = require("core.lsp")
      core.setup()

      local capabilities = core.capabilities()
      vim.lsp.config("*", { capabilities = capabilities })

      -- Clangd (C/C++)
      vim.lsp.config("clangd", {
        capabilities = vim.tbl_deep_extend("force", capabilities, {
          offsetEncoding = { "utf-16", "utf-8" },
        }),
        cmd = {
          "clangd",
          "--background-index",
          "--clang-tidy",
          "--header-insertion=iwyu",
          "--completion-style=detailed",
          "--function-arg-placeholders",
          "--fallback-style=llvm",
          "--pch-storage=memory",
        },
        init_options = {
          usePlaceholders = true,
          completeUnimported = true,
          clangdFileStatus = true,
        },
      })

      -- Lua
      vim.lsp.config("lua_ls", {
        settings = {
          Lua = {
            runtime = { version = "LuaJIT" },
            workspace = {
              checkThirdParty = false,
              library = {
                vim.env.VIMRUNTIME,
                "${3rd}/luv/library",
              },
            },
            completion = {
              callSnippet = "Replace",
            },
            diagnostics = {
              globals = { "vim" },
            },
            telemetry = { enable = false },
            hint = { enable = true },
          },
        },
      })

      require("languages.python").setup()
      require("languages.go").setup()

      -- Python — basedpyright
      vim.lsp.config("basedpyright", {
        root_dir = function(bufnr, on_dir)
          on_dir(require("languages.python").root(vim.api.nvim_buf_get_name(bufnr)))
        end,
        before_init = function(_, config)
          local interpreter = require("languages.python").interpreter(config.root_dir or vim.fn.getcwd())
          if interpreter then
            config.settings = vim.tbl_deep_extend("force", config.settings, { python = { pythonPath = interpreter } })
          end
        end,
        settings = {
          basedpyright = {
            analysis = {
              typeCheckingMode = "standard",
              autoImportCompletions = true,
              diagnosticSeverityOverrides = {
                reportUnusedImport = "none",
                reportUnusedVariable = "none",
              },
            },
          },
        },
      })

      -- Go — gopls
      vim.lsp.config("gopls", {
        settings = {
          gopls = {
            gofumpt = true,
            codelenses = {
              gc_details = false,
              generate = true,
              regenerate_cgo = true,
              run_govulncheck = true,
              test = true,
              tidy = true,
              upgrade_dependency = true,
              vendor = true,
            },
            hints = {
              assignVariableTypes = true,
              compositeLiteralFields = true,
              compositeLiteralTypes = true,
              constantValues = true,
              functionTypeParameters = true,
              parameterNames = true,
              rangeVariableTypes = true,
            },
            analyses = {
              fieldalignment = true,
              nilness = true,
              unusedparams = true,
              unusedwrite = true,
              useany = true,
            },
            usePlaceholders = true,
            completeUnimported = true,
            staticcheck = true,
            directoryFilters = { "-.git", "-.vscode", "-.idea", "-node_modules" },
            semanticTokens = true,
          },
        },
      })

      -- JSON
      vim.lsp.config("jsonls", {
        settings = {
          json = {
            validate = { enable = true },
          },
        },
      })

      -- YAML (disjoint from ansiblels, helm_ls, and docker-compose)
      vim.lsp.config("yamlls", {
        filetypes = { "yaml" },
        settings = require("languages.infrastructure").yaml_settings(),
      })

      -- Zig
      vim.lsp.config("zls", {
        filetypes = { "zig", "zir" },
        root_markers = { "build.zig.zon", "build.zig", "zig-out", "compile_commands.json" },
      })

      -- Terraform / HCL
      vim.lsp.config("terraformls", {
        filetypes = { "terraform", "terraform-vars", "hcl" },
      })

      local toolchain = require("core.toolchain")
      toolchain.ensure_mason_path()

      local enabled = {
        "clangd",
        "lua_ls",
        "basedpyright",
        "gopls",
        "ts_ls",
        "html",
        "cssls",
        "jsonls",
        "yamlls",
      }
      for srv, bin in pairs(toolchain.SECONDARY_SERVER_BINS) do
        if toolchain.has_exe(bin) then
          enabled[#enabled + 1] = srv
        end
      end
      core.enable(enabled)

      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("ToolchainAutoProvision", { clear = true }),
        callback = function(ev)
          if vim.bo[ev.buf].buftype ~= "" or vim.b[ev.buf].bigfile then
            return
          end
          toolchain.ensure_for_filetype(ev.match)
          -- Activate newly available secondary servers dynamically when opened.
          for srv, bin in pairs(toolchain.SECONDARY_SERVER_BINS) do
            if not vim.lsp.is_enabled(srv) and toolchain.has_exe(bin) then
              core.enable({ srv })
            end
          end
        end,
      })
    end,
  },
}
