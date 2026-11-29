# External dependencies

Install tools for the ecosystems you develop in; plugin revisions and external binaries have independent lifecycles. Inherited `PATH` and project-local environments always take precedence over `$XDG_DATA_HOME/nvim/mason/bin`.

| Area | Tools |
| --- | --- |
| Editor & search | Neovim 0.13+ (`vim.pack`, `vim.hl.hl_op`, function `foldexpr`), Git, `ripgrep` (`rg`), `fd`. Optional Nerd Font (`NVIM_PLAIN_ICONS=1` selects ASCII fallbacks). Wayland/X11 clipboard helper (`wl-copy`/`xclip`). Trash backend for Oil deletions. |
| Tree-sitter builders | Tree-sitter CLI, C compiler (`gcc`/`clang`), archive/fetch tools (`curl`/`tar`) per `:checkhealth nvim-treesitter`. Run `:InstallParsers` explicitly. |
| Go | `go`, `gopls`, Delve (`dlv`), `goimports`, `gofumpt`/`gofmt`; optional `golangci-lint`, `gomodifytags`, `impl`, `iferr`. |
| Python | `python3` or `uv`, `basedpyright` (`basedpyright-langserver`), `ruff`, `debugpy-adapter` (or `debugpy` in project venv). `pytest` inside projects that run Python tests. |
| Rust | `rustc`, `cargo`, `rust-analyzer`, `rustfmt`, `clippy`; CodeLLDB and/or GDB 14+ (`gdb -i dap`). |
| C / C++ / Zig | `clangd`, `clang-format`, `gcc`/`g++` or `clang`, `make`, `cmake` / `ninja` when using CMake projects; CodeLLDB and/or GDB 14+; `zls` + `zig` for Zig. |
| Infrastructure & DevOps | `yaml-language-server` (`yamlls`), `docker-langserver`, `docker-compose-langserver`, `helm_ls`, `ansible-language-server` + Ansible, `terraform-ls` + `tflint`, `nil` + `nixfmt`, `bash-language-server` + `shellcheck` + `shfmt`, `hadolint`, `yamllint`. |
| Web & config | `lua-language-server` + `stylua`, `typescript-language-server`, `vscode-html/css/json-language-server`, `prettier`, `taplo`, `lemminx`, `cmake-language-server`, `marksman`, `groovyls`. |
| Optional workflows | `lazygit`, `tmux` (`vim-tmux-navigator`), OpenSSH (`oil-ssh://`). |

`:MasonToolsInstall` installs missing tools from the optional Mason bundle and leaves existing `PATH` binaries untouched; missing tools degrade cleanly with actionable notifications rather than crashing startup.

## Health checks and rollback

1. Run `:checkhealth ide` and `:checkhealth vim.pack` to inspect Base46 cache status, native `vim.pack` plugin state, active language executables, Python/Go/Rust/C resolvers and debugger adapters (`delve`, `codelldb`, `gdb -i dap`, `debugpy`).
2. Run `:checkhealth vim.lsp` from an open source file and `:ConformInfo` for active formatter chains.
3. Run `:PackStatus`, `:PackUpdate`, `:PackRestore`, and `:PackClean` for plugin management and `nvim-pack-lock.json` alignment; run `:Base46Compile` to rebuild theme bytecode caches.
4. Keep an isolated baseline checkout (`791ebcc`) in a separate directory launched with separate `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, `XDG_STATE_HOME` and `XDG_CACHE_HOME` if evaluating side-by-side.
