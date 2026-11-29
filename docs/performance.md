# Performance and validation

## Method

Current steady-state measurements were collected on Linux (`7.3.6-300.fc45.x86_64`, Ryzen 7 4800H) using Neovim `v0.13.0-dev+2226-73d86db043` and LuaJIT against the live clean-slate bootstrapped environment (`~/.local/share/nvim`, `~/.cache/nvim`, `~/.local/state/nvim` wiped and auto-provisioned via `nvim ~/Projects/math/src/mathviz/heart.py`). Pre-overhaul `791ebcc` reference numbers below reflect the earlier isolated `/tmp/agy/test_projects/go_fixture` run on the same host with the same 45 pinned plugins; post-overhaul numbers reflect direct 100-run measurements on the final config (`NVIM_SKIP_MASON_INSTALL=1 NVIM_SKIP_AUTO_INSTALL=1`, `-i NONE`).

Each startup row represents **100 measured runs after 5 warmups** (`scripts/benchmark.py`). Headless runs measure editor initialization (`--- NVIM STARTED ---`); TUI runs allocate a 100×30 PTY, reply to terminal queries, and measure through `first screen update`. `--rss` captures GNU `time` peak resident memory (`MiB`). Feature rows measure **20 runs after 3 warmups** using `scripts/feature-benchmark.lua`. Cold filesystem caches were not dropped.

## Clean-slate bootstrap (cold zero state)

Starting with empty `~/.cache/nvim`, `~/.local/share/nvim`, and `~/.local/state/nvim` on `nvim ~/Projects/math/src/mathviz/heart.py` in a live PTY:
- **`9.8 s`**: 45 `vim.pack` plugins cloned and `blink.cmp` prebuilt Rust fuzzy `.so` ready
- **`10.6 s`**: `python` Tree-sitter parser built and immediately active (`foldmethod=expr`) in the open buffer
- **`14.4 s`**: All 15 downloaded core Tree-sitter parsers compiled (plus 7 bundled runtime parsers = 22 total) and `.core-bootstrapped` written
- **`25.7–27.18 s`**: `basedpyright` attached (`diags=2`), 14 Mason primary packages installed into `mason/bin` (`basedpyright`, `codelldb`, `debugpy`, `delve`, `gofumpt`, `goimports`, `goimports-reviser`, `golangci-lint`, `gomodifytags`, `gopls`, `iferr`, `impl`, `lua-language-server`, `stylua`), `mason/.primary-bootstrapped` written, and Base46 `rosepine.luac` cached

## 100-run startup and memory results

| Scenario | Config | Min | Mean | Median | P95 | P99 | Max | SD | Peak RSS mean |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Headless empty | Before (`791ebcc` ref) | 56.27 | 63.56 | 60.55 | 79.58 | 82.36 | 82.68 | 6.55 | 18.40 MiB |
| **Headless empty** | **After (final `vim.pack`)** | **15.29** | **19.27** | **16.69** | **26.30** | **26.76** | **37.45** | **4.39** | **12.93 MiB** |
| Headless directory (`.`) | Before (`791ebcc` ref) | 62.91 | 70.64 | 69.77 | 81.68 | 87.86 | 89.70 | 6.06 | 22.36 MiB |
| **Headless directory (`.`)** | **After (final `vim.pack`)** | **34.84** | **42.83** | **42.08** | **50.46** | **56.08** | **57.64** | **5.09** | **16.96 MiB** |
| **Headless `go-hello/main.go`** | **After (final `vim.pack`)** | **76.13** | **83.25** | **80.90** | **96.82** | **101.57** | **102.71** | **6.00** | **21.72 MiB** |
| **Headless `math/heart.py`** | **After (final `vim.pack`)** | **115.03** | **125.60** | **124.12** | **136.60** | **144.16** | **147.33** | **6.81** | **23.35 MiB** |
| TUI empty | Before (`791ebcc` ref) | 68.08 | 74.75 | 72.54 | 82.47 | 94.08 | 96.00 | 5.66 | 20.17 MiB |
| **TUI empty** | **After (final `vim.pack`)** | **22.33** | **27.94** | **27.68** | **33.87** | **35.00** | **36.26** | **4.65** | **16.68 MiB** |
| **TUI directory (`.`)** | **After (final `vim.pack`)** | **39.43** | **48.88** | **49.86** | **56.04** | **58.10** | **66.62** | **5.31** | **21.49 MiB** |
| **TUI `go-hello/main.go`** | **After (final `vim.pack`)** | **83.90** | **91.01** | **89.47** | **98.83** | **106.61** | **112.49** | **5.37** | **38.31 MiB** |
| **TUI `math/heart.py`** | **After (final `vim.pack`)** | **125.84** | **134.65** | **134.25** | **146.59** | **152.78** | **156.85** | **6.91** | **28.21 MiB** |

- **Targets met:** Empty warm headless mean (**19.27 ms**, median **16.69 ms**, P95 **26.30 ms**) meets the **≤ 20 ms** stretch target (`-69.7%` vs `791ebcc` `63.56 ms`). Empty warm TUI mean (**27.94 ms**, P95 **33.87 ms**) beats both the **≤ 30 ms** preferred mean and **≤ 35 ms** P95 targets (`-62.6%` vs `791ebcc` `74.75 ms`). Headless peak RSS dropped **29.7%** (`18.40 → 12.93 MiB`), and `nvim .` TUI launches cleanly without `v:errmsg`.
- **Clean-slate bootstrap & Mason stay `0 ms` on warm boots:** `core.toolchain` and `mason.nvim` remain completely unloaded on empty warm startups (`scripts/verify-overhaul.lua`).

## Process wall time (ms)

| Scenario | Mean wall | P95 wall |
| --- | ---: | ---: |
| Headless empty | **23.97** | **32.10** |
| Headless `.` | **49.07** | **60.69** |
| Headless `go-hello/main.go` | **132.34** | **147.85** |
| Headless `math/heart.py` | **182.88** | **198.01** |
| TUI empty | **60.20** | **84.84** |
| TUI `.` | **103.50** | **114.03** |
| TUI `go-hello/main.go` | **184.96** | **198.06** |
| TUI `math/heart.py` | **235.18** | **249.75** |

## First-use feature latency (20 runs, 3 warmups)

Measured against the clean-bootstrapped environment (`go-hello/main.go` for LSP):

| Operation | Unit | Min | Mean | Median | P95 | P99 | Max | SD |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Oil first directory entry | ms | 34.41 | 39.46 | 40.24 | 44.40 | 45.19 | 45.19 | 3.08 |
| Snacks file picker first item | ms | 15.23 | 17.43 | 17.54 | 19.68 | 19.85 | 19.85 | 1.40 |
| First LSP attach (`gopls`) | ms | 25.12 | 33.10 | 27.46 | 71.27 | 72.17 | 72.17 | 13.67 |
| DAP View open (`:DapViewOpen`) | ms | 85.01 | 96.29 | 95.30 | 104.58 | 106.11 | 106.11 | 5.61 |
| Statusline eval (500 cursor moves) | µs | 1.00 | 1.01 | 1.00 | 1.10 | 1.10 | 1.10 | 0.03 |

## Root causes eliminated

1. **Plugin manager overhead & bootstrap script**: Replaced `lazy.nvim` + `scripts/bootstrap.sh` with Neovim 0.13's `vim.pack` (`lua/core/pack.lua`) using `load = function` deferred loading, static `require("plugins")`, gated `after/plugin` globbing, and a `vim.loader`-backed `package.loaders` fallback so warm startups keep plugins unloaded until triggered.
2. **Base46 runtime compilation (`11–15 ms`)**: Compiled active integrations and unified IDE highlights once into `stdpath("cache")/base46/<theme>.luac`; warm launches skip loading `base46` completely.
3. **Synchronous startup work**: Deferred `vim.opt.clipboard` via `vim.schedule`, defaulted `foldmethod = "manual"` (with direct Lua `vim.treesitter.foldexpr` / `vim.lsp.foldexpr` functions), deduplicated `PATH`, disabled unused built-in runtime plugins (`gzip`, `matchit`, `matchparen`, `netrw`, `rplugin`, `spellfile`, `tarPlugin`, `tutor`, `2html`, `zip`, `dir`, `net`), exposed `nvim.undotree`/`nvim.difftool`/`cfilter` lazily, and kept `mason.nvim`/`core.toolchain` unloaded until needed.
4. **LSP, lint & UI overhead**: Replaced `mason-lspconfig`, `noice.nvim`, `nvim-notify`, and `vim-illuminate` with native `vim.lsp`, `snacks.notifier`, and LSP `DocumentHighlight`; separated secondary LSP server activation from missing host binaries (`:checkhealth vim.lsp` shows zero warnings); cached `vim.b.ide_harpoon_index` and `vim.b.ide_python_venv` out of `evil-lualine` redraws.

## Reproduce and verify

```sh
# 100-run startup & RSS benchmark (repeat with --ui, ., main.go, heart.py)
python3 scripts/benchmark.py --runs 100 --warmups 5 --rss
python3 scripts/benchmark.py --ui --runs 100 --warmups 5 --rss

# Verification suites
./scripts/check.sh                   # + NVIM_SMOKE_OIL_LSP=1 when typescript-language-server is installed
./scripts/check-overhaul.sh
./scripts/check-languages.sh         # Go, Python, Rust, C/C++ LSP, Blink, builds, Neotest
./scripts/check-debug.sh             # Delve, debugpy, CodeLLDB, test debugging, attach, core dump
```

All four suites (`check.sh`, `check-overhaul.sh`, `check-languages.sh`, `check-debug.sh`) passed (`EXIT=0`) against the clean-slate bootstrapped environment (`~/Projects/math`, `~/Projects/go-hello`, `~/Projects/hello`, live DAP on `heart.py`, `:checkhealth ide` / `snacks` / `vim.lsp`). Remaining host-scoped exclusions: `NVIM_SMOKE_OIL_LSP=1` (TypeScript Oil import rename; `typescript-language-server` is a secondary package not preinstalled) and `scripts/check-projects.sh` (`cmake`, `ninja`, `pytest` not installed globally on host).

## Known limitations

- Native `gdb -i dap` requires GDB 14+; systems with older GDB require CodeLLDB for C/C++/Rust debugging and CodeLLDB remains required for core-dump attach (`target create -c`).
- First launch on an empty data/cache directory compiles Base46 `.luac` once (~10–15 ms) and runs background provisioning for plugins, core Treesitter parsers, `blink.cmp` `.so`, and missing primary Mason tools (~27 s wall time once) before steady-state sub-30 ms TUI startups.
- `:checkhealth vim.deprecated` reports one upstream warning from `bufferline.nvim` `v4.9.1` (`vim.F.if_nil`); zero deprecated calls remain in the config's own `lua/` modules.
- On cold Rust workspaces, upstream `rustaceanvim.neotest` relies on `rust-analyzer`'s `experimental/runnables`; the adapter wrapper waits cleanly while sysroot indexing finishes rather than failing test discovery.
