local function pytest()
  local buf = vim.api.nvim_get_current_buf()
  local file = vim.api.nvim_buf_get_name(buf)
  vim.api.nvim_win_set_cursor(0, { 2, 0 })
  local test = require("neotest")
  local function check(action, expected)
    vim.b[buf].ide_test_status = nil
    action()
    assert(vim.wait(12000, function()
      local status = vim.b[buf].ide_test_status
      return status and status ~= "TEST"
    end), "Pytest did not report a result")
    assert(vim.b[buf].ide_test_status == expected, vim.inspect(vim.b[buf].ide_test_status))
  end
  vim.cmd("Task concurrent")
  check(function()
    test.run.run()
    assert(vim.wait(3000, function()
      if vim.b[buf].ide_build_status ~= "BUILD" or vim.b[buf].ide_test_status ~= "TEST" then return false end
      require("lualine").refresh({ force = true, place = { "statusline" } })
      local status = vim.api.nvim_eval_statusline(vim.o.statusline, { maxwidth = 160 }).str
      return status:find("BUILD", 1, true) and status:find("TEST", 1, true)
    end), "Statusline did not show concurrent task and pytest states")
    dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/statusline-sample.lua")("concurrent task and pytest")
  end, "TEST OK")
  vim.cmd.BuildStop()
  check(function() test.run.run_last() end, "TEST OK")
  check(function() test.run.run(file) end, "TEST FAILED")
  assert(vim.wait(5000, function()
    return vim.iter(vim.fn.getqflist()):any(function(item) return item.bufnr == buf end)
  end), "Pytest failure missing from quickfix")
  local dap = require("dap")
  dap.toggle_breakpoint()
  test.run.run({ strategy = "dap" })
  assert(vim.wait(12000, function()
    local session = dap.session()
    return session and session.current_frame and session.current_frame.line == 2
  end), "Nearest pytest test did not hit its breakpoint")
  dap.continue()
  assert(vim.wait(5000, function() return not dap.session() end), "Pytest DAP did not terminate")
  print("Pytest nearest, rerun, failing-file, quickfix and debug workflows passed through Neotest")
end

local function cmake()
  local buf = vim.api.nvim_get_current_buf()
  for _, command in ipairs({"Build configure debug", "Build preset debug", "Task test"}) do
    vim.cmd(command)
    assert(vim.wait(12000, function() return vim.b[buf].ide_build_status ~= "BUILD" end))
    assert(vim.b[buf].ide_build_status == "BUILD OK", vim.inspect(vim.fn.getqflist({title=1,items=1})))
  end
  assert(vim.fn.executable("out/debug/sample") == 1)
  print("CMake configure and build presets plus CTest task passed")
end

local function gtest()
  local test = require("neotest")
  local buf = vim.api.nvim_get_current_buf()
  local source_win = vim.api.nvim_get_current_win()
  local file = vim.api.nvim_buf_get_name(buf)
  vim.cmd.Build()
  assert(vim.wait(25000, function() return vim.b[buf].ide_build_status ~= "BUILD" end))
  assert(vim.b[buf].ide_build_status == "BUILD OK", vim.inspect(vim.fn.getqflist({ title = 1, items = 1 })))
  test.summary.open()
  assert(vim.wait(5000, function()
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "neotest-summary" then
        vim.api.nvim_set_current_win(win)
        return true
      end
    end
  end))
  assert(vim.wait(5000, function()
    return vim.bo.filetype == "neotest-summary" and vim.fn.exists(":ConfigureGtest") == 2
      and table.concat(vim.api.nvim_buf_get_lines(0,0,-1,false), "\n"):find("sample_test.cpp", 1, true)
  end), "GoogleTest summary missing source")
  vim.cmd.ConfigureGtestAll()
  local registry = require("neotest-gtest.executables.global_registry"):for_dir(vim.fn.getcwd())
  assert(vim.wait(5000, function()
    return registry:configured_executable_for(file)
  end), "CTest executable assignment did not finish")
  vim.api.nvim_set_current_win(source_win)
  test.run.run(file)
  assert(vim.wait(12000, function() return vim.b[buf].ide_test_status and vim.b[buf].ide_test_status ~= "TEST" end))
  assert(vim.b[buf].ide_test_status == "TEST OK", vim.inspect(vim.b[buf].ide_test_status))
  local dap = require("dap")
  vim.api.nvim_win_set_cursor(source_win, { 5, 0 })
  dap.toggle_breakpoint()
  test.run.run({ strategy = "dap" })
  assert(vim.wait(15000, function()
    local session = dap.session()
    return session and session.current_frame and session.current_frame.line == 5
  end), "Nearest GoogleTest test did not hit its breakpoint")
  local session = dap.session()
  local value, eval_err
  session:evaluate({ expression = "value", frameId = session.current_frame.id, context = "watch" }, function(err, result)
    value, eval_err = result and result.result, err
  end)
  assert(vim.wait(3000, function() return value or eval_err end), "C++ variable evaluation timed out")
  assert(not eval_err and value == "41", vim.inspect({ value, eval_err }))
  dap.terminate()
  assert(vim.wait(5000, function() return not dap.session() end), "GoogleTest DAP did not terminate")
  print("C++ build, GoogleTest run and live test debugging passed")
end

local checks = { pytest = pytest, cmake = cmake, gtest = gtest }
local ok, err = xpcall(assert(checks[vim.env.NVIM_SMOKE_ACTION]), debug.traceback)
if not ok then
  io.stderr:write(err .. "\n")
  vim.cmd("cquit 1")
end
vim.cmd("qa!")
