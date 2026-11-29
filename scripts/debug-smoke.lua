local ok, err = xpcall(function()
  require("lazy").load({ plugins = { "nvim-dap", "lualine.nvim" } })
  local dap = require("dap")
  local ft = vim.bo.filetype
  local file = vim.api.nvim_buf_get_name(0)
  local cases = {
    python = { "python", file, 2 },
    go = { "delve", vim.fs.dirname(file), 7 },
    c = { "codelldb", vim.fn.getcwd() .. "/prog", 5 },
    rust = { "codelldb", vim.fn.getcwd() .. "/target/debug/fixture", 3 },
  }
  local case = assert(cases[ft], ft)
  local adapter, program, line = unpack(case)
  vim.api.nvim_win_set_cursor(0, { line, 0 })
  dap.toggle_breakpoint()
  local config = { type = adapter, name = "fixture", request = "launch", program = program, cwd = vim.fn.getcwd() }
  if adapter == "codelldb" then config.initCommands = { "settings set target.disable-aslr false" } end
  local started = vim.uv.hrtime()
  dap.run(config)
  assert(vim.wait(15000, function()
    local session = dap.session()
    return session and session.current_frame and session.current_frame.line == line
  end), "Debugger didn't reach breakpoint")
  local elapsed = (vim.uv.hrtime() - started) / 1e6
  assert(vim.g.ide_debug_active, "Debug state missing")
  assert(vim.wait(2500, function()
    local status = vim.api.nvim_eval_statusline(vim.o.statusline, { maxwidth = 160 })
    return status.str:find("DEBUG", 1, true) ~= nil
  end), "Evil-lualine did not render the debug indicator")
  local function view_open()
    return vim.iter(vim.api.nvim_list_wins()):any(function(win)
      return vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "dap-view"
    end)
  end
  assert(view_open(), "Debug view did not open")
  dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/statusline-sample.lua")(ft .. " debugging")
  local session = dap.session()
  local value, eval_err
  session:evaluate({ expression = "value", context = "watch", frameId = session.current_frame.id }, function(e, result)
    value, eval_err = result and result.result, e
  end)
  assert(vim.wait(3000, function() return value or eval_err end), "Variable inspection timed out")
  assert(not eval_err and value:find("41", 1, true), vim.inspect({ value, eval_err }))
  dap.step_over()
  assert(vim.wait(5000, function()
    return session.current_frame and session.current_frame.line > line
  end), "Step over did not advance")
  dap.terminate()
  assert(vim.wait(5000, function() return not dap.session() and not vim.g.ide_debug_active end), "Debugger did not terminate")
  assert(vim.wait(3000, function() return not view_open() end), "Debug view did not close")
  print(("%s debug passed (first breakpoint %.1f ms)"):format(ft, elapsed))
end, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n" .. vim.fn.execute("messages") .. "\n")
  vim.cmd("cquit 1")
end
vim.cmd("qa!")
