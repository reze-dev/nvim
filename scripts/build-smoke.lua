local function check()
  local mode = vim.env.NVIM_SMOKE_ACTION
  if mode == "build" then
    vim.cmd.Build()
    assert(vim.wait(20000, function() return vim.b.ide_build_status ~= "BUILD" end, 25), "Build timed out")
    assert(vim.b.ide_build_status == "BUILD OK", vim.inspect(vim.fn.getqflist({ title = 1, items = 1 })))
    print("Build passed for " .. vim.bo.filetype)
  elseif mode == "test" then
    if vim.bo.filetype == "rust" then
      local buf = vim.api.nvim_get_current_buf()
      local params = { textDocument = { uri = vim.uri_from_bufnr(buf) } }
      assert(vim.wait(15000, function()
        local client = vim.lsp.get_clients({ bufnr = buf, name = "rust-analyzer" })[1]
        if not client then return false end
        local result = client:request_sync("experimental/runnables", params, 1000, buf)
        return result and type(result.result) == "table" and vim.iter(result.result):any(function(runnable)
          return runnable.label:find("square_works", 1, true) ~= nil
        end)
      end, 200), "rust-analyzer has not indexed the test fixture")
    end
    require("neotest").run.run(vim.api.nvim_buf_get_name(0))
    assert(vim.wait(20000, function()
      local status = vim.b.ide_test_status
      return status and status ~= "TEST"
    end, 25), "Test did not report a result")
    assert(vim.b.ide_test_status == "TEST OK", vim.b.ide_test_status)
    print("Neotest passed for " .. vim.bo.filetype)
  elseif mode == "python-run" then
    local root = vim.fn.getcwd()
    vim.cmd.Run()
    local buf = vim.api.nvim_get_current_buf()
    assert(vim.bo[buf].buftype == "terminal", "Run did not open a terminal")
    local function output()
      return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
    end
    assert(vim.wait(10000, function()
      return output():find(root .. "/.venv/bin/python", 1, true) ~= nil
    end), output())
    local job = vim.b[buf].terminal_job_id
    assert(vim.wait(3000, function() return vim.fn.jobwait({ job }, 0)[1] ~= -1 end), "Python did not exit")
    for _, terminal in ipairs(Snacks.terminal.list()) do
      if terminal.buf == buf then
        terminal:close()
        break
      end
    end
    print("Python run selected the project interpreter")
  else
    error("Missing smoke action")
  end
end

local ok, err = xpcall(check, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n")
  vim.cmd("cquit 1")
end
vim.cmd("qa!")
