# Debugging

Open a source buffer, set a breakpoint with `F9` (`Space d b`), and start with `F5` (`Space d c`). DAP View (`1.3.0`) opens automatically with winbar controls and sections for `scopes`, `watches`, `breakpoints`, `threads`, `exceptions`, `repl` and `console`. The statusline shows `DEBUG` while an initialized session is active. Use `Space d e` to watch an expression, `Space d w` for hover inspection, `:DapViewWatch` to add a watch directly, and `Space d R` (`:DapToggleRepl`) for the REPL.

| Language | Launch capabilities | Adapter & fallback |
| --- | --- | --- |
| Go | Package, current file, package with arguments, test, test package, local process attach | `dlv` from `PATH` or Mason (`delve`) |
| Python | Active script, project configurations, `Space t d` for `pytest`, remote attach | `.venv` `python -m debugpy.adapter` when `debugpy` is installed (`languages.python.has_debugpy`) -> `debugpy-adapter` from `PATH`/Mason -> `uv run --no-sync --with debugpy` fallback while executing the target in `.venv` |
| Rust | Smart binary picker, with arguments, process attach, Cargo debuggables (`Space r D`), `Space t d` test debug | CodeLLDB primary; native `gdb -q --interpreter=dap` (`gdb` config & fallback when CodeLLDB absent) |
| C / C++ / Zig | Smart binary picker, with arguments, process attach, **Load Core Dump** (CodeLLDB), `Space t d` GoogleTest | CodeLLDB primary; native `gdb -q --interpreter=dap` (`Launch Binary (GDB)` when GDB 14+ available, automatic primary fallback if CodeLLDB absent) |

Choose **Load Core Dump** from a C, C++ or Rust buffer with CodeLLDB installed and enter the core dump file path. Interactive prompts (`Breakpoint condition`, `Arguments`, `Path to core dump`, `Path to executable`) use `Snacks.input` asynchronously inside the UI and fall back cleanly to `vim.fn.input` in headless test harnesses.

Project configurations in `<project_root>/.vscode/launch.json` load automatically via `ide.project_launch_json` even when Neovim's working directory is a subdirectory, supporting types `python`, `debugpy`, `go`, `delve`, `codelldb`, `lldb` and `gdb`.

## Verification

- Run `scripts/check-debug.sh` to execute Delve (Go), debugpy (Python), CodeLLDB (C & Rust), Neotest Go/Rust test debugging, live process attach/detach and core-dump evaluation (`value == 41`).
- Run `scripts/check-overhaul.sh` to verify native `gdb -i dap` launch, breakpoint hit, local variable evaluation (`x`), step over, and clean session termination on a compiled C binary.
- Use `:DapShowLog` and `:checkhealth ide` to diagnose adapter path or target-permission issues (such as `ptrace_scope` restrictions on attach).
