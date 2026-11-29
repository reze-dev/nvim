#!/bin/sh
set -eu

config=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
export XDG_STATE_HOME="$fixture/state" NVIM_SMOKE_CONFIG="$config"
mkdir -p "$fixture/go" "$fixture/python" "$fixture/c" "$fixture/rust/src"
printf 'module example.com/debug\n\ngo 1.22\n' > "$fixture/go/go.mod"
printf 'package main\n\nimport "fmt"\n\nfunc main() {\n value := 41\n value++\n fmt.Println(value)\n}\n' > "$fixture/go/main.go"
printf 'value = 41\nvalue += 1\nprint(value)\n' > "$fixture/python/main.py"
printf '#include <stdio.h>\n\nint main(void) {\n int value = 41;\n value++;\n printf("%%d\\n", value);\n}\n' > "$fixture/c/main.c"
printf '[package]\nname = "fixture"\nversion = "0.1.0"\nedition = "2021"\n' > "$fixture/rust/Cargo.toml"
printf 'fn main() {\n let mut value = 41;\n value += 1;\n println!("{value}");\n}\n' > "$fixture/rust/src/main.rs"
cc -g -O0 "$fixture/c/main.c" -o "$fixture/c/prog"
cargo build --offline --manifest-path "$fixture/rust/Cargo.toml"

run() {
  (
    cd "$fixture/$1"
    timeout 45s nvim --headless -i NONE "$2" '+lua dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/debug-smoke.lua")'
  )
}
run go main.go
run python main.py
run c main.c
run rust src/main.rs

printf 'package main\n\nimport "testing"\n\nfunc TestFixture(t *testing.T) {\n value := 41\n if value + 1 != 42 { t.Fatal(value) }\n}\n' > "$fixture/go/main_test.go"
printf 'fn main() {}\n#[cfg(test)]\nmod tests {\n #[test]\n fn fixture() {\n  let value = 41;\n  assert_eq!(value + 1, 42);\n }\n}\n' > "$fixture/rust/src/main.rs"

run_test() {
  (
    cd "$fixture/$1"
    timeout 45s nvim --headless -i NONE "$2" '+lua dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/debug-test-smoke.lua")'
  )
}
run_test go main_test.go
run_test rust src/main.rs

printf '#include <unistd.h>\nint main(void) { for (;;) sleep(1); }\n' > "$fixture/c/attach.c"
cc -g -O0 "$fixture/c/attach.c" -o "$fixture/c/attach"
(
  cd "$fixture/c"
  timeout 25s nvim --headless -i NONE attach.c '+lua dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/debug-extra-smoke.lua")'
)

if command -v gdb >/dev/null 2>&1; then
  (
    cd "$fixture/c"
    gdb -nx -q -batch -ex 'set debuginfod enabled off' -ex 'set disable-randomization off' \
      -ex 'break main.c:5' -ex run -ex "generate-core-file $fixture/c/fixture.core" ./prog
    NVIM_SMOKE_CORE="$fixture/c/fixture.core" timeout 25s nvim --headless -i NONE main.c \
      '+lua dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/debug-extra-smoke.lua")'
  )
fi
