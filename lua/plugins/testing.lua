-- ─── Neotest — Unified Test Runner ────────────────────────────
local function rust_analyzer_state(file_path)
  local ok_nio, nio = pcall(require, "nio")
  if ok_nio and nio.scheduler then
    nio.scheduler()
  end
  local buf = vim.fn.bufnr(file_path)
  local client = vim.lsp.get_clients({
    bufnr = buf > 0 and buf or nil,
    name = "rust-analyzer",
  })[1]
  if not client then
    return false, false
  end
  local pending = client.progress and client.progress.pending or {}
  for token in pairs(pending) do
    if type(token) ~= "string" or not vim.startswith(token, "rust-analyzer/flycheck") then
      return true, true
    end
  end
  return true, false
end

--- Guard rustaceanvim's Neotest adapter against transient empty runnables
--- while rust-analyzer reloads sysroot/workspace metadata on startup.
local function wrap_rustaceanvim_adapter(adapter)
  local orig_discover = adapter.discover_positions
  if type(orig_discover) ~= "function" then
    return adapter
  end
  local mt = getmetatable(adapter)
  local wrapped = setmetatable(vim.tbl_extend("force", {}, adapter), {
    __index = adapter,
    __call = mt and mt.__call or nil,
  })
  wrapped.discover_positions = function(file_path)
    local ok_nio, nio = pcall(require, "nio")
    local idle_misses = 0
    local last_tree
    for attempt = 1, 40 do
      local ok, tree = pcall(orig_discover, file_path)
      if ok and tree then
        last_tree = tree
        if #tree:children() > 0 then
          return tree
        end
      end
      if not ok_nio or not nio.sleep or attempt == 40 then
        break
      end
      local attached, indexing = rust_analyzer_state(file_path)
      if not attached then
        break
      end
      if not indexing then
        idle_misses = idle_misses + 1
        if (ok and idle_misses >= 2) or (not ok and idle_misses >= 6) then
          break
        end
      else
        idle_misses = 0
      end
      nio.sleep(150)
    end
    return last_tree
  end
  return wrapped
end

return {
  {
    "nvim-neotest/neotest",
    dependencies = {
      "nvim-lua/plenary.nvim",
      "nvim-neotest/nvim-nio",
      "nvim-treesitter/nvim-treesitter",
      "mrcjkb/rustaceanvim",
      { "fredrikaverpil/neotest-golang" },
      { "alfaix/neotest-gtest" },
      { "nvim-neotest/neotest-python" },
    },
    cmd = { "Neotest" },
    keys = {
      { "<leader>tt", function() require("neotest").run.run() end, desc = "Test: run nearest" },
      { "<leader>tf", function() require("neotest").run.run(vim.api.nvim_buf_get_name(0)) end, desc = "Test: run current file" },
      { "<leader>ta", function() require("neotest").run.run(require("core.project").root()) end, desc = "Test: run all (project)" },
      { "<leader>tw", function() require("neotest").watch.toggle() end, desc = "Test: toggle watch mode" },
      { "<leader>td", function() require("neotest").run.run({ strategy = "dap" }) end, desc = "Test: debug nearest (DAP)" },
      { "<leader>ts", function() require("neotest").summary.toggle() end, desc = "Test: toggle summary" },
      { "<leader>tl", function() require("neotest").run.run_last() end, desc = "Test: rerun last" },
      { "<leader>to", function() require("neotest").output.open({ enter = true }) end, desc = "Test: open output window" },
      { "<leader>tO", function() require("neotest").output_panel.toggle() end, desc = "Test: toggle output panel" },
      { "<leader>tS", function() require("neotest").run.stop() end, desc = "Test: stop running test" },
      { "]T", function() require("neotest").jump.next({ status = "failed" }) end, desc = "Test: jump next failed" },
      { "[T", function() require("neotest").jump.prev({ status = "failed" }) end, desc = "Test: jump previous failed" },
    },
    opts = function()
      return {
        consumers = { ide_status = require("core.test-status") },
        adapters = {
          wrap_rustaceanvim_adapter(require("rustaceanvim.neotest")),
          require("neotest-golang")({
            runner = "go",
            go_test_args = { "-v" },
            dap_mode = "manual",
            dap_manual_config = function()
              return {
                type = "delve",
                name = "Debug Go test",
                request = "launch",
                mode = "test",
                cwd = "${fileDirname}",
                outputMode = "remote",
              }
            end,
          }),
          require("neotest-gtest").setup({}),
          require("neotest-python")({
            runner = "pytest",
            python = function(root)
              return require("languages.python").command(root, {})
            end,
          }),
        },
        status = { virtual_text = true, signs = true },
        output = { open_on_run = true },
        output_panel = { open_on_run = false },
        quickfix = { open = false },
      }
    end,
  },
}
