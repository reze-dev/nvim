# Architecture

`init.lua` enables `vim.loader`, disables unused built-in runtime plugins (`gzip`, `matchit`, `matchparen`, `netrw`, `rplugin`, `spellfile`, `tarPlugin`, `tutor`, `2html`, `zip`, `dir`, `net`), sets leaders, invokes `core.options`, `core.keymaps`, `core.autocmds`, boots 45 plugins cleanly via `core.pack.setup(require("plugins"))` (backed by Neovim 0.13 `vim.pack` + `nvim-pack-lock.json`), and calls `core.theme.setup()`. Each file under `lua/plugins/` owns one architectural domain, and `lua/languages/` isolates Go, Python and infrastructure tooling.

## Core modules

- **`lua/core/pack.lua`:** Native Neovim 0.13 `vim.pack` wrapper + declarative lazy-loader. Registers `PackChanged` build hooks (`:TSUpdate`, `:MasonUpdate`), invokes `vim.pack.add(..., { confirm = false, load = ... })` using `nvim-pack-lock.json` for zero-script first-open provisioning, executes `init()` hooks and `lazy = false` specs (with merged `opts` / `opts_extend`), wires `VeryLazy`/`FileType`/`BufReadPre`/`BufReadPost`/`BufWritePre`/`InsertEnter`/`CmdlineEnter` triggers, user-command/keymap lazy proxies, a `vim.loader`-backed `package.loaders` autoloader, and `:PackStatus`/`:PackUpdate`/`:PackRestore`/`:PackClean` commands.
- **`lua/core/options.lua` & `autocmds.lua`:** Configures UI defaults including 0.13 FS-watcher `autoread`, deduplicates `PATH` with `stdpath("data") .. "/mason/bin"` as lowest-precedence fallback, keeps `foldmethod = "manual"` on startup before Treesitter/LSP opt-in (`vim.treesitter.foldexpr` / `vim.lsp.foldexpr` Lua functions), uses 0.13 `vim.hl.hl_op` for yank highlighting, defers clipboard provider setup via `vim.schedule`, disables `indent-blankline`/swap/undo on `BigFile` (>1 MiB), and binds `q` dismissal for utility/DAP/Neotest windows.
- **`lua/core/theme.lua`:** Compiles active Base46 integrations plus unified IDE highlights into `stdpath("cache")/base46/<theme>.luac` via `string.dump` so warm startups apply themes and populate `M.palette()` without loading the `base46` plugin repository. Caches automatically invalidate on `CACHE_VERSION`, `transparency`, LuaJIT version or Base46 modification stamps. `:NvChadTheme` provides live preview with theme restoration on cancel (`Snacks.picker` primary, `vim.ui.select` fallback).
- **`lua/core/lsp.lua`:** Lazily loads `nvim-lspconfig` on first source file, caches `blink.cmp` + `fileOperations` capabilities, attaches capability-gated LSP keybindings (`<leader>cr`/`<leader>rn`/`<F2>`, `<leader>cd`/`[d`/`]d`, call/type hierarchy, inlay hints), supplies `vim.lsp.foldexpr()` fallback when no Treesitter highlighter is active, and throttles `LspProgress` for the statusline.
- **`lua/core/project.lua`, `build.lua` & `run.lua`:** Shared root resolution (`git`, `.nvim-tasks.json`, language manifests, Rustaceanvim workspace metadata), asynchronous quickfix builds (`:Build [debug|release|check|clippy|configure|preset]`) with automatic Ninja selection and buffer status broadcast (`M.status`), `:Task` / `:Tasks` `.nvim-tasks.json` execution, and project-aware terminal runs (`:Run`, Python `-m`, C/C++/Zig executable discovery).
- **`lua/core/harpoon.lua` & `test-status.lua`:** Event-driven `vim.b.ide_harpoon_index` slot cache updated via Harpoon extensions (`ADD`, `REMOVE`, `REORDER`, `LIST_CHANGE`), `BufEnter`, `DirChanged` and `OilActionsPost`; Harpoon split/tab menu keys (`<C-v>`, `<C-s>`, `<C-t>`); and Neotest consumer broadcasting `TEST` / `TEST OK` / `TEST FAILED` / `TEST SKIPPED` plus pass/fail counts to `evil-lualine`.
- **`lua/core/debug.lua` & `ide/health.lua`:** Shared DAP server/executable helpers (`M.server`, `M.executable`, `M.has_gdb_dap` probing `gdb -i dap`), plus `:checkhealth ide` inspecting tools, Base46 bytecode cache state, LSP/DAP/test readiness and active Neovim runtime health.

## Choices and trade-offs

| Observation | Change and alternative | Trade-off |
| --- | --- | --- |
| Maintaining `lazy.nvim` + `bootstrap.sh` added an extra plugin manager and manual bootstrap step despite Neovim 0.13 shipping `vim.pack`. | Replaced `lazy.nvim` and `scripts/bootstrap.sh` with `core.pack` on native `vim.pack` (`site/pack/core/opt/` + `nvim-pack-lock.json`) and domain modules loaded statically via `require("plugins")`. | First open on an empty data directory auto-downloads all 45 locked plugins automatically; native `vim.pack` itself is still tagged experimental upstream, and new `lua/plugins/*.lua` files must be listed in `lua/plugins/init.lua`. |
| Base46 compiled ~20 integration tables at runtime on every launch; `BufferLineIndicatorSelected` was invisible; `:NvChadTheme` bypassed `ColorScheme`. | Built `stdpath("cache")/base46/<theme>.luac` LuaJIT bytecode cache with explicit invalidation keys; unified `FloatBorder`/`WhichKey`/`Oil`/`Snacks`/`BufferLine`/`DiagnosticVirtualText` highlights and live-preview picker. | Theme plugin updates or manual `base46` file edits rely on mtime/version stamps or `:Base46Compile`; switching themes updates the compiled cache on demand. |
| Multiple explorer, message and reference-highlight plugins overlapped. | Consolidated file operations onto `oil.nvim` (+ LSP rename), notifications/pickers onto `snacks.nvim`, and reference highlights onto native LSP `DocumentHighlight`. | Reference highlights require server `textDocument/documentHighlight`; command history uses `:messages` or `<leader>sn*`. |
| `go.nvim` `golangci-lint` setup spawned synchronous subprocesses while loading. | Removed automatic lint adapter; retained `gopls`, Conform `goimports`/`gofumpt`/`gofmt`, `<leader>Gl` explicit `GoLint`, and `:GoBuildTags`. | `golangci-lint` runs on demand rather than continuously on save. |
| Upstream `rustaceanvim.neotest` crashes inside `parse_tree({})` while `rust-analyzer` briefly reports 0 runnables during initial sysroot loading. | Wrapped `rustaceanvim.neotest.discover_positions` in `lua/plugins/testing.lua` to yield briefly via `nio.sleep` while `rust-analyzer` progress is active. | File-level Cargo discovery on cold workspace open waits for sysroot indexing (bounded timeout) instead of poisoning Neotest's cache. |
| C/C++/Rust/Python debugging failed completely without Mason's `codelldb` / `debugpy-adapter`. | Added native `gdb -q --interpreter=dap` adapter & fallback, `python -m debugpy.adapter` project-venv fallback, and root `.vscode/launch.json` provider. | GDB DAP requires GDB 14+; CodeLLDB remains primary when installed for core-dump target commands. |
| `evil-lualine` called filesystem/LSP APIs during redraw. | Reused Gitsigns buffer dict, cached `vim.b.ide_harpoon_index`, cached LSP client names/progress, and surfaced context labels (`OIL`/`TERM`/`DAP`). | Git summary waits for Gitsigns attach; minimal utility buffers intentionally omit code noise. |

See [performance.md](performance.md) for measured gains against the `791ebcc` baseline; the `nvim-treesitter` lockfile pin `ff9ed1238a7ddc18bdce65b5ef94e62b441fb5f1` is preserved.

## Plugin inventory

All 45 active plugin specifications in `nvim-pack-lock.json` reside across 11 domain files under `lua/plugins/`:

| Module | Plugins and responsibility |
| --- | --- |
| `lua/plugins/ui.lua` | `AvengeMedia/base46`, `lualine.nvim` (`evil-lualine`), `akinsho/bufferline.nvim`, `nvim-tree/nvim-web-devicons`, `lukas-reineke/indent-blankline.nvim`, `NvChad/nvim-colorizer.lua`, `folke/which-key.nvim`, `folke/todo-comments.nvim`, `folke/trouble.nvim`. |
| `lua/plugins/navigation.lua` | `ThePrimeagen/harpoon` (`harpoon2`), `stevearc/oil.nvim`, `folke/snacks.nvim` (`picker`, `dashboard`, `notifier`, `input`, `terminal`, `lazygit`), `folke/flash.nvim`, `christoomey/vim-tmux-navigator`, `folke/persistence.nvim`. |
| `lua/plugins/editor.lua` | `windwp/nvim-autopairs`, `echasnovski/mini.surround`, `echasnovski/mini.ai`, `m4xshen/hardtime.nvim` (`<leader>uh`), `tris203/precognition.nvim` (`<leader>up`). |
| `lua/plugins/treesitter.lua` | `nvim-treesitter`, `nvim-treesitter-textobjects`, `:InstallParsers`. |
| `lua/plugins/completion.lua` | `saghen/blink.cmp` (LSP, path, snippets, buffer, cmdline with `preselect=false`), `rafamadriz/friendly-snippets`. |
| `lua/plugins/lsp.lua` | `neovim/nvim-lspconfig`, `mason-org/mason.nvim`, `WhoIsSethDaniel/mason-tool-installer.nvim`, `SchemaStore.nvim`, server configurations for Go, Python, C/C++, TypeScript, Lua, Bash, Nix, Terraform, Helm, Ansible, Docker/Compose, YAML, JSON, XML, Taplo, CMake, Marksman, Zig, Groovy. |
| `lua/plugins/formatting.lua` | `stevearc/conform.nvim` (750 ms format-on-save + `:Format`), `mfussenegger/nvim-lint` (`:Lint`). |
| `lua/plugins/git.lua` | `lewis6991/gitsigns.nvim` (hunks, blame, diff, `ih` text object, statusline summary). |
| `lua/plugins/debugging.lua` | `mfussenegger/nvim-dap`, `igorlfs/nvim-dap-view` (all 7 winbar sections + controls), `theHamsta/nvim-dap-virtual-text`, `mfussenegger/nvim-dap-python`, Delve, CodeLLDB, native GDB DAP, `.vscode/launch.json` root lookup. |
| `lua/plugins/testing.lua` | `nvim-neotest/neotest`, `plenary.nvim`, `nvim-nio`, `neotest-golang`, `neotest-python`, `neotest-gtest`, guarded `rustaceanvim.neotest`. |
| `lua/plugins/languages.lua` | `ray-x/go.nvim` (`guihua.lua`), `mrcjkb/rustaceanvim`, `p00f/clangd_extensions.nvim`. |

## Removed vs. pre-overhaul baseline (`791ebcc`)

- Removed `lazy.nvim`, `mason-lspconfig.nvim`, `noice.nvim`, `nvim-notify` and `vim-illuminate` in favor of Neovim 0.13 `vim.pack` (`core.pack`), native `vim.lsp`, `snacks.notifier` and native LSP `DocumentHighlight`.
- Consolidated 18 per-plugin files in `lua/plugins/` into 11 domain modules and `lua/plugins/init.lua`, preserving all 45 plugin revisions in `nvim-pack-lock.json`.
- Replaced uncached runtime Base46 highlight generation with LuaJIT bytecode caching (`stdpath("cache")/base46/`).
