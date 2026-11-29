#!/bin/sh
set -eu

NVIM_BOOTSTRAP=1 nvim --headless -i NONE \
  '+lua if vim.fn.exists(":Lazy") ~= 2 then vim.cmd("cquit 1") end' \
  '+Lazy! restore' \
  '+lua dofile(vim.fn.stdpath("config") .. "/scripts/lock-check.lua")' \
  '+qa!'
