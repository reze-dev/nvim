#!/bin/sh
set -eu

config=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
data=$(nvim --headless -u NONE -i NONE '+lua io.write(vim.fn.stdpath("data"))' '+qa!')
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
export XDG_DATA_HOME="$fixture/data" XDG_STATE_HOME="$fixture/state" NVIM_SMOKE_ROOT="$fixture" NVIM_SMOKE_CONFIG="$config"
mkdir -p "$XDG_DATA_HOME/nvim" "$fixture/project/sub" "$fixture/other"
for dir in lazy mason treesitter; do
  if [ -d "$data/$dir" ]; then
    ln -s -- "$data/$dir" "$XDG_DATA_HOME/nvim/$dir"
  fi
done
git init -q "$fixture/project"
git init -q "$fixture/other"
printf 'fixture\n' > "$fixture/project/sub/one.txt"
printf 'fixture\n' > "$fixture/project/sub/two.txt"
printf 'fixture\n' > "$fixture/other/other.txt"
git -C "$fixture/project" add sub
git -C "$fixture/project" -c user.name=Fixture -c user.email=fixture@example.invalid \
  -c core.hooksPath=/dev/null commit -qm fixture --no-gpg-sign

cd "$config"
nvim --headless -i NONE '+lua dofile("scripts/lock-check.lua")' '+qa!'
nvim --headless -i NONE '+lua dofile("scripts/smoke.lua")'
nvim --headless -i NONE '+lua dofile("scripts/workflow-smoke.lua")'
NVIM_SMOKE_RESTART=1 nvim --headless -i NONE '+lua dofile("scripts/workflow-smoke.lua")'
(
  cd "$fixture/project"
  nvim --headless -i NONE . '+lua if not vim.wait(5000, function() return vim.bo.filetype == "oil" and vim.api.nvim_buf_line_count(0) >= 1 and require("oil").get_entry_on_line(0,1) ~= nil end) then vim.cmd("cquit 1") end; print("Directory startup passed")' '+qa!'
)

if [ "${NVIM_SMOKE_OIL_LSP:-0}" = 1 ]; then
  mkdir -p "$fixture/typescript"
  printf '{"compilerOptions":{"module":"commonjs"}}\n' > "$fixture/typescript/tsconfig.json"
  printf 'export const n = 1;\n' > "$fixture/typescript/original.ts"
  printf 'import { n } from "./original";\nconsole.log(n);\n' > "$fixture/typescript/main.ts"
  git init -q "$fixture/typescript"
  (
    cd "$fixture/typescript"
    NVIM_SMOKE_CONFIG="$config" nvim --headless -i NONE main.ts \
      '+lua dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/oil-lsp-smoke.lua")'
  )
fi
