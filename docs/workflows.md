# Project workflows

## Go

Open any package in a `go.mod` module or `go.work` workspace. `gopls` owns completion, diagnostics, go-to-implementation (`gri`), and import organization; Conform formats with `goimports` followed by `gofumpt` or `gofmt`. External `golangci-lint` runs on demand via `Space G l` alongside generators and coverage under `Space G`.

Run `:GoBuildTags tag1,tag2` (or clear with `:GoBuildTags clear`) to set `vim.g.go_build_tags`; active tags propagate into `gopls` (`-tags=...`), `:Build`, and `:Run`. `:Run` executes `go run .` from the buffer's package directory. Use `Space t t`, `t f`, `t a` for `neotest-golang`, and Delve (`F5` or `Space t d`) for package/file/test debugging.

## Python

Project interpreter discovery prioritizes `UV_PROJECT_ENVIRONMENT`, `.venv/bin/python`, `venv/bin/python`, workspace `uv.lock` `.venv`, `VIRTUAL_ENV`, and finally system `python3`. Basedpyright, `:Run`, `neotest-python` (`pytest`), and `nvim-dap-python` share the active selection; `evil-lualine` displays a cached `py:<venv>` badge in project venv buffers. Use `:PythonInterpreter [/path/to/python]` or buffer-local `Space l p` to pick or override the project interpreter interactively.

- `:Run [args...]` runs the active script with arguments.
- `:Run -m <module> [args...]` executes a package module (`python -m <module> ...`) from project root.
- Ruff handles formatting (`ruff_format`), import organization (`ruff_organize_imports`), and supplemental linting separately from Basedpyright type checks, resolving the executable via `.venv/bin/ruff` -> `PATH` -> `mason/bin/ruff`.
- Debugging runs the target under the selected `.venv` interpreter while choosing the adapter safely via `languages.python.has_debugpy()`: project `python -m debugpy.adapter` when `debugpy` is installed in the venv -> Mason/PATH `debugpy-adapter` -> `uv run --no-sync --with debugpy python -m debugpy.adapter`.

## Rust

Rustaceanvim owns a single `rust-analyzer` client, Cargo workspace root detection (`core.project.root`), Clippy diagnostics, inlay hints, macro expansion (`Space r e`), Cargo runnables/testables/debuggables (`Space r r/t/D`), and `docs.rs` links (`Space r O`). `:Build` (`cargo build`), `:Build debug`, `:Build release`, `:Build check`, and `:Build clippy` execute asynchronously and route compiler errors to quickfix.

`lua/plugins/testing.lua` wraps `rustaceanvim.neotest.discover_positions` so transient empty responses while `rust-analyzer` reloads sysroot metadata (`Fetching`, `Roots Scanned`, `Building CrateGraph`, `Indexing`) retry briefly in `nio` rather than poisoning Neotest's tree cache with `parse_tree({})`.

## C, C++ and Zig

`clangd` requires `compile_commands.json` or `.clangd`. Build commands adapt automatically:
- **CMake:** `:Build configure [preset]` creates `build/` with `-DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DCMAKE_BUILD_TYPE=Debug` (selecting `-G Ninja` automatically when `ninja` is available) or runs `cmake --preset <preset>`. `:Build`, `:Build debug`, `:Build release`, and `:Build preset [name]` (with `vim.ui.select` when omitted) build targets asynchronously; set `b:cmake_build_dir` for custom build directories.
- **Make / Ninja / Zig:** `:Build`, `:Build debug`, and `:Build release` dispatch `make`, `ninja`, or `zig build`.
- **Execution:** `:Run` auto-discovers built project executables (`build*/`, `out/`, `target/`, `zig-out/`, root), runs a single binary immediately or prompts via `vim.ui.select`, or accepts `:Run path/to/exe [args...]`.
- **Debugging & Tests:** CodeLLDB is primary (including **Load Core Dump**), with native `gdb -q --interpreter=dap` (`Launch Binary (GDB)`) as an explicit configuration and automatic primary fallback. `Space t t`/`t f` run `neotest-gtest` once executables are linked (`:ConfigureGtestAll` / `:ConfigureGtest`).

## Infrastructure and platform tooling

`lua/languages/infrastructure.lua` routes files without `.env` overrides or duplicate YAML LSP attachment:
- Dedicated filetypes: `systemd` (`.service`, `.socket`, `.timer`, `.target`, `.mount`, `.automount`, `.swap`, `.path`, `.slice`, `.scope`, `.container`, `/systemd/*.conf`), `dockerfile` (`Dockerfile*`, `Containerfile*`), `gitconfig` (`.gitconfig`, `git/config`), `terraform-vars` (`.tfvars`), `hcl` (`docker-bake.hcl`), `groovy` (`Jenkinsfile`).
- YAML separation: `yaml.docker-compose`, `helm` (`Chart.yaml` `templates/`), `yaml.helm-values` (`Chart.yaml` `values*.yaml`), `yaml.ansible` (`ansible.cfg`, `.ansible-lint`, `roles`, `group_vars`, `host_vars`), and plain `yaml` (`k8s`/`kubernetes` Kubernetes schemas + SchemaStore + GitHub Actions/GitLab CI). `yamlls` runs exclusively on plain `yaml` buffers, leaving Ansible, Helm, and Compose to their dedicated servers.

## Tasks and themes

- Define project tasks as JSON argument vectors in `<project_root>/.nvim-tasks.json`; invoke via `:Task <name>` (tab-completed), `Space c k` (`:Tasks` picker), and cancel via `:BuildStop`.
- `evil-lualine` renders per-project `BUILD` / `BUILD OK` / `BUILD FAILED` and `TEST` / `TEST OK` / `TEST FAILED` / `TEST SKIPPED` indicators, `H:<n>` Harpoon slot, LSP progress, and context labels (`OIL`, `TERM`, `DAP`, `QUICKFIX`, `HELP`).
- Use `Space u t` (`:NvChadTheme`) to live-preview Base46 themes (restoring the previous theme cleanly on `<Esc>`) or `:Base46Compile` to recompile `.luac` caches.
