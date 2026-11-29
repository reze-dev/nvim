local function measure()
  local feature = vim.env.NVIM_BENCH_FEATURE
  local start = vim.uv.hrtime()
  local count = 1
  local finished

  if feature == "oil" then
    vim.cmd.Oil()
    assert(vim.wait(10000, function()
      return vim.bo.filetype == "oil" and require("oil").get_entry_on_line(0, 1) ~= nil
    end, 1), "Oil did not display an entry")
  elseif feature == "picker" then
    local picker = Snacks.picker.files({ cwd = vim.fn.getcwd() })
    assert(vim.wait(10000, function() return picker:count() > 0 end, 1), "Picker found no files")
    finished = vim.uv.hrtime()
    assert(vim.wait(10000, function() return not picker:is_active() end, 1), "Picker did not finish")
    picker:close()
  elseif feature == "lsp" then
    assert(vim.wait(10000, function()
      return #vim.lsp.get_clients({ bufnr = 0, name = "gopls" }) == 1
    end, 1), "gopls did not attach")
  elseif feature == "debug-ui" then
    vim.cmd.DapViewOpen()
    assert(vim.wait(10000, function()
      return vim.iter(vim.api.nvim_list_wins()):any(function(win)
        return vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "dap-view"
      end)
    end, 1), "DAP View did not open")
  elseif feature == "statusline" then
    require("lazy").load({ plugins = { "lualine.nvim" } })
    local opts = { winid = vim.api.nvim_get_current_win() }
    local statusline
    local filename = vim.fn.expand("%:t")
    assert(vim.wait(2500, function()
      statusline = vim.o.statusline
      if not statusline:find("lualine", 1, true) then return false end
      local rendered = vim.api.nvim_eval_statusline(statusline, opts)
      return rendered.str:find(filename, 1, true) ~= nil
    end, 10), "Statusline did not render the filename")
    count = 500
    start = vim.uv.hrtime()
    for i = 1, count do
      vim.api.nvim_win_set_cursor(0, { 1 + i % math.min(5, vim.api.nvim_buf_line_count(0)), 0 })
      vim.api.nvim_eval_statusline(statusline, opts)
    end
  else
    error("Unrecognized benchmark feature: " .. tostring(feature))
  end

  io.stdout:write(("IDE_FEATURE_MS=%.4f\n"):format(((finished or vim.uv.hrtime()) - start) / 1e6 / count))
end

local ok, err = xpcall(measure, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n")
  vim.cmd("cquit 1")
end
