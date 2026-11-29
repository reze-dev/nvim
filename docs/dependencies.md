# External dependencies

Install tools for the ecosystems you develop in; plugin revisions and external binaries have independent lifecycles. On clean interactive first launch (`#vim.api.nvim_list_uis() > 0`), `lua/core/toolchain.lua` automatically installs missing **primary** Mason tools (Python, Go, Rust, C/C++, Lua — writing `stdpath("data")/mason/.primary-bootstrapped`), `lua/plugins/treesitter.lua` installs missing core parsers (`treesitter/.core-bootstrapped`), and `blink.cmp` downloads its prebuilt Rust matcher binary (`PackChanged`). Missing secondary filetype parsers also auto-install on first open in interactive UI sessions. Inherited `PATH` and project-local environments always take precedence over `$XDG_DATA_HOME/nvim/mason/bin`.

| Area | Tools |
| --- | --- |
| Editor & search | Neovim 0.13+ (`vim.pack`, `vim.hl.hl_op`, function `foldexpr`, `nvim.undotree`, `nvim.difftool`, `cfilter`), Git, `ripgrep` (`rg`), `fd`. Nerd Font (`NVIM_PLAIN_ICONS=1` selects ASCII fallbacks; all 87 UI glyphs verified against Symbols Nerd Font). Wayland/X11 clipboard helper (`wl-copy`/`xclip`). Trash backend for Oil deletions. |
| Tree-sitter builders | Tree-sitter CLI, C compiler (`gcc`/`clang`), archive/fetch tools (`curl`/`tar`) per `:checkhealth nvim-treesitter`. Core parsers auto-install on first UI boot; `:InstallParsers` installs the full extended list. |
| Go | `go`, `gopls`, Delve (`dlv`), `goimports`, `gofumpt`/`gofmt`; optional `golangci-lint`, `gomodifytags`, `impl`, `iferr`. |
| Python | `python3` or `uv`, `basedpyright` (`basedpyright-langserver`), `ruff`, `debugpy-adapter` (or `debugpy` in project venv, or `uv --with debugpy` fallback). `pytest` inside projects that run Python tests. |
| Rust | `rustc`, `cargo`, `rust-analyzer`, `rustfmt`, `clippy`; CodeLLDB and/or GDB 14+ (`gdb -i dap`). |
| C / C++ / Zig | `clangd`, `clang-format`, `gcc`/`g++` or `clang`, `make`, `cmake` / `ninja` when using CMake projects; CodeLLDB and/or GDB 14+; `zls` + `zig` for Zig. |
| Infrastructure & DevOps | `yaml-language-server` (`yamlls`), `docker-langserver`, `docker-compose-langserver`, `helm_ls`, `ansible-language-server` + Ansible, `terraform-ls` + `tflint`, `nil` + `nixfmt`, `bash-language-server` + `shellcheck` + `shfmt`, `hadolint`, `yamllint`. |
| Web & config | `lua-language-server` + `stylua`, `typescript-language-server`, `vscode-html/css/json-language-server`, `prettier`, `taplo`, `lemminx`, `cmake-language-server`, `marksman`, `groovyls`. |
| Optional workflows | `lazygit`, `tmux` (`vim-tmux-navigator`), OpenSSH (`oil-ssh://`). |

Auto-bootstrapping skips cleanly in headless runs, NixOS (`/etc/NIXOS`), and when `NVIM_SKIP_MASON_INSTALL=1` or `NVIM_SKIP_AUTO_INSTALL=1` is set. `:MasonToolsInstall` installs the full primary + secondary Mason bundle on demand and leaves existing `PATH` binaries untouched; missing tools degrade cleanly with actionable notifications rather than crashing startup.

## Health checks and rollback

1. Run `:checkhealth ide` to inspect Mason tool directory count, `blink.cmp` Rust matcher library, Base46 cache status, active language executables, Python/Go/Rust/C resolvers and debugger adapters (`delve`, `codelldb`, `gdb -i dap`, `debugpy`).
2. Run `:checkhealth vim.lsp` from an open source file (`0` missing-executable warnings cleanly) and `:ConformInfo` for active formatter chains.
3. Run `:PackStatus`, `:PackUpdate`, `:PackRestore`, and `:PackClean` for plugin management and `nvim-pack-lock.json` alignment; run `:Base46Compile` to rebuild theme bytecode caches.
4. Keep an isolated baseline checkout (`791ebcc`) in a separate directory launched with separate `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, `XDG_STATE_HOME` and `XDG_CACHE_HOME` if evaluating side-by-side.
