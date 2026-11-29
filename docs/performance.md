# Performance and validation

## Method

Comparable measurements were collected on Linux (Fedora 45, x86-64 Ryzen 7 4800H, `schedutil` governor) using Neovim `0.13.0-dev+2226-73d86db043` and LuaJIT `2.1.1767980792`. Both the pre-overhaul baseline (`791ebcc` checkout) and the final Neovim 0.13 `vim.pack` overhaul shared the exact same 45 pinned plugins and fixture directory (`/tmp/agy/test_projects/go_fixture`: Git repo with `go.mod`, `main.go`, and prebuilt binary) under isolated `XDG_*` directories with `NVIM_SKIP_MASON_INSTALL=1`.

Each startup row represents **100 measured runs after 5 warmups** (`scripts/benchmark.py`) with ShaDa disabled (`-i NONE`). Headless runs measure editor initialization (`--- NVIM STARTED ---`); TUI runs allocate a 100×30 PTY, reply to terminal queries, and measure through `first screen update`. `--rss` captures GNU `time` peak resident memory (`MiB`). Feature rows measure **20 runs after 5 warmups** using `scripts/feature-benchmark.lua`. Cold filesystem caches were not dropped.

## 100-run startup and memory results

| Scenario | Config | Min | Mean | Median | P95 | P99 | Max | SD | Peak RSS mean |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Headless empty | Before (`791ebcc`) | 56.27 | 63.56 | 60.55 | 79.58 | 82.36 | 82.68 | 6.55 | 18.40 MiB |
| **Headless empty** | **After (`vim.pack`)** | **15.76** | **17.43** | **16.55** | **25.17** | **26.98** | **28.65** | **2.77** | **12.96 MiB** |
| Headless directory (`.`) | Before (`791ebcc`) | 62.91 | 70.64 | 69.77 | 81.68 | 87.86 | 89.70 | 6.06 | 22.36 MiB |
| **Headless directory (`.`)** | **After (`vim.pack`)** | **34.30** | **40.31** | **38.55** | **47.90** | **53.33** | **59.53** | **4.93** | **16.91 MiB** |
| Headless `main.go` | Before (`791ebcc`) | 103.20 | 110.80 | 108.06 | 120.79 | 127.53 | 130.43 | 5.87 | 25.79 MiB |
| **Headless `main.go`** | **After (`vim.pack`)** | **71.27** | **77.08** | **74.37** | **83.98** | **85.92** | **90.73** | **4.69** | **21.66 MiB** |
| TUI empty | Before (`791ebcc`) | 68.08 | 74.75 | 72.54 | 82.47 | 94.08 | 96.00 | 5.66 | 20.17 MiB |
| **TUI empty** | **After (`vim.pack`)** | **18.43** | **24.36** | **24.92** | **30.26** | **37.72** | **38.05** | **5.22** | **15.85 MiB** |
| TUI `main.go` | Before (`791ebcc`) | 110.11 | 118.73 | 117.69 | 126.82 | 130.91 | 136.30 | 5.34 | 26.72 MiB |
| **TUI `main.go`** | **After (`vim.pack`)** | **73.35** | **80.71** | **78.29** | **87.27** | **90.00** | **98.15** | **5.16** | **25.31 MiB** |
| TUI directory (`.`) | Before (`791ebcc`) | — | — | — | — | — | — | — | — (errored in `v:errmsg`) |
| **TUI directory (`.`)** | **After (`vim.pack`)** | **36.38** | **45.56** | **47.81** | **50.88** | **52.98** | **55.29** | **4.95** | **21.14 MiB** |

- **Targets met:** Empty warm headless mean (**17.43 ms**, median **16.55 ms**, P95 **25.17 ms**) meets the **≤ 20 ms** stretch target (-72.6% vs baseline `63.56 ms`). Empty warm TUI mean (**24.36 ms**, P95 **30.26 ms**) beats both the **≤ 30 ms** preferred mean and **≤ 35 ms** P95 targets (-67.4% vs baseline `74.75 ms`). Headless peak RSS dropped **29.6%** (`18.40 → 12.96 MiB`).
- **Source & directory gains:** Go project headless startup dropped **30.4%** (`110.80 → 77.08 ms`), TUI Go project dropped **32.0%** (`118.73 → 80.71 ms`), and `nvim .` TUI launches cleanly (`791ebcc` exited with `v:errmsg`). Note that `Before (791ebcc)` runs were recorded on the same host prior to the final `vim.pack` run (`1.89 GHz` vs `1.87 GHz` sample).

## Process wall time (ms)

| Scenario | Before mean | After (`vim.pack`) mean | Before P95 | After (`vim.pack`) P95 |
| --- | ---: | ---: | ---: | ---: |
| Headless empty | 70.42 | **21.38** | 87.37 | **30.99** |
| Headless `.` | 107.55 | **45.91** | 125.05 | **54.87** |
| Headless `main.go` | 138.90 | **135.22** | 152.45 | **152.89** |
| TUI empty | 90.82 | **53.71** | 100.48 | **80.60** |
| TUI `main.go` | 153.81 | **186.47** | 164.99 | **203.18** |
| TUI `.` | — | **101.23** | — | **112.43** |

## First-use feature latency (20 runs, 5 warmups)

Measured after the `vim.pack` overhaul inside the Go fixture (`main.go`):

| Operation | Unit | Min | Mean | Median | P95 | P99 | Max | SD |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Oil first directory entry | ms | 38.54 | 50.91 | 44.78 | 67.77 | 68.59 | 68.59 | 11.65 |
| Snacks file picker first item | ms | 22.70 | 24.28 | 24.41 | 25.44 | 25.45 | 25.45 | 0.85 |
| DAP View open (`:DapViewOpen`) | ms | 84.44 | 97.58 | 95.97 | 111.41 | 112.35 | 112.35 | 9.52 |
| Statusline eval (500 cursor moves) | µs | 2.70 | 3.11 | 2.90 | 4.20 | 4.20 | 4.20 | 0.51 |

Additional post-`vim.pack` workflow timings observed on installed host tools:
- `rust-analyzer` attach **64.7 ms**, statusline during Rust workspace indexing **3.04 µs/iter**, `clangd` attach **27.3 ms**.
- Earlier Mason-backed suite timings prior to external removal of `~/.local/share/nvim/mason/bin` (with the same core/LSP/DAP logic before the `lazy → vim.pack` swap): `gopls` attach **50.08 ms** mean (20 runs), Delve/debugpy/CodeLLDB live breakpoints (Go **653.3 ms**, Python **1008.8 ms**, C **684.6 ms**, Rust **717.1 ms**).

## Root causes eliminated

1. **Plugin manager overhead & bootstrap script**: Replaced `lazy.nvim` + `scripts/bootstrap.sh` with Neovim 0.13's `vim.pack` (`lua/core/pack.lua`) using `load = function` deferred loading, static `require("plugins")`, and a `vim.loader`-backed `package.loaders` fallback so warm startups keep 44/45 plugins unloaded until triggered.
2. **Base46 runtime compilation (`11–15 ms`)**: Compiled active integrations and unified IDE highlights once into `stdpath("cache")/base46/<theme>.luac`; warm launches skip loading `base46` completely.
3. **Synchronous startup work**: Deferred `vim.opt.clipboard` via `vim.schedule`, defaulted `foldmethod = "manual"` (with direct Lua `vim.treesitter.foldexpr` / `vim.lsp.foldexpr` functions), deduplicated `PATH`, disabled unused built-in runtime plugins (`gzip`, `matchit`, `matchparen`, `netrw`, `rplugin`, `spellfile`, `tarPlugin`, `tutor`, `2html`, `zip`, `dir`, `net`), and avoided eager `snacks.picker` loading on `UIEnter`.
4. **LSP, lint & UI overhead**: Replaced `mason-lspconfig`, `noice.nvim`, `nvim-notify`, and `vim-illuminate` with native `vim.lsp`, `snacks.notifier`, and LSP `DocumentHighlight`; removed `go.nvim` eager `golangci-lint` probes; replaced O(N) Harpoon list scans with event-cached `vim.b.ide_harpoon_index`.

## Reproduce and verify

```sh
# 100-run startup & RSS benchmark (repeat with main.go, ., and --ui)
python3 scripts/benchmark.py --runs 100 --warmups 5 --rss --cwd /path/to/fixture --config-home /path/to/xdg_config

# Verification suites
./scripts/check.sh                   # + NVIM_SMOKE_OIL_LSP=1 when typescript-language-server is installed
./scripts/check-overhaul.sh
./scripts/check-languages.sh         # requires gopls, basedpyright-langserver
./scripts/check-debug.sh             # requires dlv, debugpy-adapter, codelldb
```

Note on verification scope after `vim.pack` migration: `check.sh` (without `NVIM_SMOKE_OIL_LSP=1`), `check-overhaul.sh`, `:checkhealth vim.pack`, `:checkhealth vim.deprecated`, native `rust-analyzer`/`clangd`/Rust+C+Go builds, Rust+Go Neotest, Python `.venv` `:Run`, Conform first-save, Blink/Autopairs, and local-repo first-open auto-install all passed directly. Full `check-languages.sh`, `check-debug.sh`, and `NVIM_SMOKE_OIL_LSP=1` could not be re-run end-to-end after `vim.pack` because Mason binaries (`gopls`, `basedpyright-langserver`, `typescript-language-server`, `dlv`, `debugpy-adapter`, `codelldb`) were no longer present in `~/.local/share/nvim/mason/bin`, and `scripts/check-projects.sh` remains skipped on this host without `cmake`, `ninja`, `PYTEST_VENV`, and `GTEST_SOURCE`.

## Known limitations

- Native `gdb -i dap` requires GDB 14+; systems with older GDB require CodeLLDB for C/C++/Rust debugging and CodeLLDB remains required for core-dump attach (`target create -c`).
- Very first launch on a freshly cleared cache directory compiles Base46 `.luac` once (~10–15 ms one-time cost) before entering steady-state sub-25 ms TUI startup.
- On cold Rust workspaces, upstream `rustaceanvim.neotest` relies on `rust-analyzer`'s `experimental/runnables`; the adapter wrapper waits cleanly while sysroot indexing finishes rather than failing test discovery.
