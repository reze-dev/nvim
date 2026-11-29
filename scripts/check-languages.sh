#!/bin/sh
set -eu

config=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
export XDG_STATE_HOME="$fixture/state"
mkdir -p "$fixture/go" "$fixture/python" "$fixture/rust/src" "$fixture/cpp"
printf 'module example.com/smoke\n\ngo 1.22\n' > "$fixture/go/go.mod"
printf 'package main\n\nfunc square(x int) int { return x*x }\nfunc main() { _ = square(2) }\n' > "$fixture/go/main.go"
printf '[project]\nname = "fixture"\nversion = "0.1.0"\n' > "$fixture/python/pyproject.toml"
printf 'def square(x: int) -> int:\n    return x*x\n\nsquare(2)\n' > "$fixture/python/main.py"
printf '[package]\nname = "ide_smoke"\nversion = "0.1.0"\nedition = "2021"\n' > "$fixture/rust/Cargo.toml"
printf 'fn square(x: i32) -> i32 { x*x }\nfn main() { let _ = square(2); }\n' > "$fixture/rust/src/main.rs"
printf 'CompileFlags:\n  Add: [-std=c++20]\n' > "$fixture/cpp/.clangd"
printf 'int square(int x) { return x*x; }\nint main() { return square(2); }\n' > "$fixture/cpp/main.cpp"

run() {
  (
    cd "$fixture/$1"
    NVIM_SMOKE_CONFIG="$config" NVIM_SMOKE_SERVER="$3" nvim --headless -i NONE "$2" \
      '+lua dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/lsp-smoke.lua")'
  )
}

run go main.go gopls
run python main.py basedpyright
run rust src/main.rs rust-analyzer
run cpp main.cpp clangd

(
  cd "$fixture/go"
  NVIM_SMOKE_CONFIG="$config" nvim --headless -i NONE main.go \
    '+lua dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/completion-smoke.lua")'
)

run_action() {
  (
    cd "$fixture/$1"
    NVIM_SMOKE_CONFIG="$config" NVIM_SMOKE_ACTION="$3" nvim --headless -i NONE "$2" \
      '+lua dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/build-smoke.lua")'
  )
}

printf 'package main\n\nimport "testing"\n\nfunc TestSquare(t *testing.T) { if square(2) != 4 { t.Fatal("square") } }\n' > "$fixture/go/main_test.go"
printf '\n#[cfg(test)]\nmod tests {\n    use super::*;\n    #[test]\n    fn square_works() { assert_eq!(square(2), 4); }\n}\n' >> "$fixture/rust/src/main.rs"
printf 'all:\n\tcc -g -o fixture main.c\n' > "$fixture/cpp/Makefile"
cp "$fixture/cpp/main.cpp" "$fixture/cpp/main.c"
python3 -m venv --without-pip "$fixture/python/.venv"
printf 'import sys\n\nprint(sys.executable)\n' > "$fixture/python/run.py"

run_action go main.go build
run_action go main_test.go test
run_action rust src/main.rs build
run_action rust src/main.rs test
run_action cpp main.c build
run_action python run.py python-run

(
  cd "$fixture/rust"
  NVIM_SMOKE_CONFIG="$config" timeout 25s nvim --headless -i NONE \
    '+lua dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/statusline-indexing.lua")'
)
