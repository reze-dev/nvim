# Performance and validation

## Method

Side-by-side comparable measurements were collected on Linux (Fedora 45, x86-64 Ryzen 7 4800H, `schedutil` governor, ~1.89 GHz active sample during the run) using Neovim `0.13.0-dev+2226-73d86db043` and LuaJIT `2.1.1767980792`. Both the pre-overhaul baseline (`791ebcc` checkout) and the overhauled configuration shared the exact same installed plugin data and fixture directory (`/tmp/agy/test_projects/go_fixture`: Git repo with `go.mod`, `main.go`, and prebuilt binary) under isolated `XDG_*` state/cache homes with `NVIM_SKIP_MASON_INSTALL=1`.

Each startup row represents **100 measured runs after 5 warmups** (`scripts/benchmark.py`) with ShaDa disabled (`-i NONE`). Headless runs measure editor initialization (`--- NVIM STARTED ---`); TUI runs allocate a 100×30 PTY, reply to terminal queries, and measure through `first screen update`. `--rss` captures GNU `time` peak resident memory (`MiB`). Feature rows measure **20 runs after 5 warmups** using `scripts/feature-benchmark.lua`. Cold filesystem caches were not dropped.

## 100-run startup and memory results

| Scenario | Config | Min | Mean | Median | P95 | P99 | Max | SD | Peak RSS mean |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Headless empty | Before (`791ebcc`) | 56.27 | 63.56 | 60.55 | 79.58 | 82.36 | 82.68 | 6.55 | 18.40 MiB |
| **Headless empty** | **After (Overhaul)** | **15.52** | **19.48** | **16.75** | **26.62** | **27.88** | **34.31** | **4.45** | **13.42 MiB** |
| Headless directory (`.`) | Before (`791ebcc`) | 62.91 | 70.64 | 69.77 | 81.68 | 87.86 | 89.70 | 6.06 | 22.36 MiB |
| **Headless directory (`.`)** | **After (Overhaul)** | **27.46** | **32.01** | **29.24** | **39.60** | **40.45** | **46.52** | **4.54** | **15.88 MiB** |
| Headless `main.go` | Before (`791ebcc`) | 103.20 | 110.80 | 108.06 | 120.79 | 127.53 | 130.43 | 5.87 | 25.79 MiB |
| **Headless `main.go`** | **After (Overhaul)** | **76.37** | **83.44** | **81.55** | **89.67** | **91.47** | **104.88** | **5.02** | **21.99 MiB** |
| TUI empty | Before (`791ebcc`) | 68.08 | 74.75 | 72.54 | 82.47 | 94.08 | 96.00 | 5.66 | 20.17 MiB |
| **TUI empty** | **After (Overhaul)** | **18.12** | **23.41** | **19.69** | **30.43** | **37.96** | **41.56** | **5.49** | **14.11 MiB** |
| TUI `main.go` | Before (`791ebcc`) | 110.11 | 118.73 | 117.69 | 126.82 | 130.91 | 136.30 | 5.34 | 26.72 MiB |
| **TUI `main.go`** | **After (Overhaul)** | **78.26** | **84.44** | **82.17** | **91.01** | **94.25** | **98.72** | **4.89** | **22.28 MiB** |
| TUI directory (`.`) | Before (`791ebcc`) | — | — | — | — | — | — | — | — (errored in `v:errmsg`) |
| **TUI directory (`.`)** | **After (Overhaul)** | **28.72** | **35.32** | **36.61** | **41.64** | **55.99** | **56.08** | **5.61** | **18.58 MiB** |

- **Targets met:** Empty warm TUI mean (**23.41 ms**, median **19.69 ms**) and TUI P95 (**30.43 ms**) beat both the preferred **≤ 30 ms** mean and **≤ 35 ms** P95 targets (-68.7% vs baseline `74.75 ms`). Empty warm headless mean (**19.48 ms**, median **16.75 ms**, P95 **26.62 ms**) meets the **≤ 20 ms** stretch target (-69.4% vs baseline `63.56 ms`). Empty peak RSS dropped **27%–30%** (`20.17 → 14.11 MiB` TUI, `18.40 → 13.42 MiB` headless).
- **Real project & directory gains:** Headless directory startup improved 2.21× (`70.64 → 32.01 ms`), Go project TUI improved 28.9% (`118.73 → 84.44 ms`) while keeping full LSP/Treesitter/Blink/Gitsigns/go.nvim initialization intact, and TUI `nvim .` runs cleanly (`791ebcc` failed `v:errmsg` on `oil://` open).

## Process wall time (ms)

| Scenario | Before mean | After mean | Before P95 | After P95 |
| --- | ---: | ---: | ---: | ---: |
| Headless empty | 70.42 | **24.19** | 87.37 | **32.26** |
| Headless `.` | 107.55 | **36.91** | 125.05 | **45.31** |
| Headless `main.go` | 138.90 | **144.59** | 152.45 | **163.50** |
| TUI empty | 90.82 | **36.27** | 100.48 | **44.92** |
| TUI `main.go` | 153.81 | **155.45** | 164.99 | **172.11** |
| TUI `.` | — | **66.73** | — | **78.62** |

## First-use feature latency (20 runs, 5 warmups)

Measured on the Overhauled configuration inside the Go fixture (`main.go`):

| Operation | Unit | Min | Mean | Median | P95 | P99 | Max | SD |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Oil first directory entry | ms | 45.71 | 52.93 | 53.40 | 57.03 | 57.90 | 57.90 | 3.01 |
| Snacks file picker first item | ms | 24.90 | 33.12 | 30.78 | 36.97 | 75.39 | 75.39 | 9.98 |
| `gopls` attach after open | ms | 27.60 | 50.08 | 35.35 | 78.61 | 89.81 | 89.81 | 22.67 |
| DAP View open (`:DapViewOpen`) | ms | 82.02 | 95.05 | 95.66 | 105.81 | 107.02 | 107.02 | 8.14 |
| Statusline eval (500 cursor moves) | µs | 2.90 | 3.05 | 3.00 | 3.20 | 4.10 | 4.10 | 0.26 |

Additional measured smoke timings:
- `check-debug.sh` time to first live breakpoint: Go **580.1 ms**, Python **1021.5 ms**, C **675.3 ms**, Rust **752.1 ms**.
- `check-languages.sh` statusline eval under live Load: Insert + Blink **3.09 µs/iter** (`gopls` completion shown in **69.6 ms**); Rust workspace indexing **9.06 µs/iter**.

## Root causes eliminated

1. **Base46 runtime compilation (`11–15 ms`)**: Compiled active integrations and unified IDE highlights once into `stdpath("cache")/base46/<theme>.luac`; warm launches skip loading `base46` completely.
2. **`{ import = "plugins" }` scanning (`24 × loadfile()`)**: Switched to `require("plugins")` loading a static list of 11 domain modules so `vim.loader` bytecode-caches every plugin spec.
3. **Synchronous startup work**: Deferred `vim.opt.clipboard` via `vim.schedule`, defaulted `foldmethod = "manual"` (avoiding eager `vim.treesitter` load on empty frames), deduplicated `PATH` setup with hash lookup, disabled unused built-in runtime plugins (`dir`, `net`, `netrw`, `rplugin`, `spellfile`, `zip`, `2html`), and avoided eager `snacks.picker` loading on `UIEnter`.
4. **LSP, lint & UI overhead**: Replaced `mason-lspconfig`, `noice.nvim`, `nvim-notify`, and `vim-illuminate` with native `vim.lsp`, `snacks.notifier`, and LSP `DocumentHighlight`; removed `go.nvim` eager `golangci-lint` probes; replaced O(N) Harpoon list scans with event-cached `vim.b.ide_harpoon_index`.

## Reproduce and verify

```sh
# 100-run side-by-side startup benchmark (repeat with main.go, ., and --ui)
python3 scripts/benchmark.py --runs 100 --warmups 5 --rss --cwd /path/to/fixture --config-home /path/to/xdg_config

# Integration & overhaul checks
NVIM_SMOKE_OIL_LSP=1 ./scripts/check.sh
./scripts/check-overhaul.sh
./scripts/check-languages.sh
./scripts/check-debug.sh
```

Note on optional suite scope: `scripts/check-projects.sh` requires `cmake`, `ninja`, `PYTEST_VENV`, and `GTEST_SOURCE`, which are not preinstalled on this host and therefore skipped as a full script; CMake preset command selection, Python `-m` runs, `.nvim-tasks.json` completion, and GDB DAP debugging are covered instead by `scripts/check-overhaul.sh`.

## Known limitations

- Native `gdb -i dap` requires GDB 14+; systems with older GDB require CodeLLDB for C/C++/Rust debugging and CodeLLDB remains required for core-dump attach (`target create -c`).
- Very first launch on a freshly cleared cache directory compiles Base46 `.luac` once (~10–15 ms one-time cost) before entering steady-state sub-25 ms TUI startup.
- On cold Rust workspaces, upstream `rustaceanvim.neotest` relies on `rust-analyzer`'s `experimental/runnables`; the adapter wrapper waits cleanly while sysroot indexing finishes rather than failing test discovery.
