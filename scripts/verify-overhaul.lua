-- Comprehensive verification of overhauled IDE architecture, integrations, and edge cases.
local function check_startup_and_cache()
  assert(package.loaded.base46 == nil, "base46 should not be eagerly loaded on warm cached startup")
  assert(package.loaded.rustaceanvim == nil, "rustaceanvim should be lazy-loaded on rust filetype")
  assert(package.loaded["core.toolchain"] == nil, "core.toolchain should not load eagerly on warm startup")
  assert(not require("core.pack").is_loaded("mason.nvim"), "mason.nvim must remain lazy on warm startup")
  assert(vim.g.colors_name == "base46-rosepine", "Expected rosepine default theme, got " .. tostring(vim.g.colors_name))
  local b30, b16, bg = require("core.theme").palette()
  assert(type(b30) == "table" and b30.blue and type(b16) == "table" and bg == "dark", "Cached palette missing")
  assert(vim.api.nvim_get_hl(0, { name = "BufferLineIndicatorSelected", link = false }).fg ~= b30.black,
    "BufferLineIndicatorSelected must be visible")
  assert(vim.api.nvim_get_hl(0, { name = "WhichKeyBorder" }).link == "FloatBorder", "WhichKeyBorder link missing")
  assert(vim.api.nvim_get_hl(0, { name = "OilCreate" }).link == "DiffAdd", "OilCreate link missing")
  print("[PASS] Base46 cache, palette, highlight links, and lazy boundaries")
end

local function check_keymaps()
  local seen = {}
  local collisions = {}
  for _, mode in ipairs({ "n", "x", "o" }) do
    for _, km in ipairs(vim.api.nvim_get_keymap(mode)) do
      local lhs = km.lhs
      if lhs:find("^ ") then
        local key = mode .. ":" .. lhs
        if seen[key] then
          collisions[#collisions + 1] = key
        end
        seen[key] = true
      end
    end
  end
  assert(#collisions == 0, "Leader keymap collisions: " .. table.concat(collisions, ", "))
  -- Verify visual <leader>p (paste without yank) and normal <leader>pp (project switch) coexist cleanly.
  assert(vim.fn.maparg("<leader>p", "x") ~= "", "Missing visual <leader>p")
  assert(vim.fn.maparg("<leader>pp", "n") ~= "", "Missing normal <leader>pp")
  assert(vim.fn.maparg("<leader>uu", "n") ~= "", "Missing <leader>uu Undotree binding")
  assert(vim.fn.exists(":Undotree") == 2 and vim.fn.exists(":DiffTool") == 2 and vim.fn.exists(":Cfilter") == 2,
    "Missing Neovim 0.13 lazy built-in commands")
  print("[PASS] Keymap collision audit")
end

local function check_infrastructure_filetypes()
  local root = assert(vim.env.NVIM_SMOKE_ROOT, "Set NVIM_SMOKE_ROOT")
  local cases = {
    { root .. "/infra/Containerfile", "dockerfile" },
    { root .. "/infra/docker-compose.yml", "yaml.docker-compose" },
    { root .. "/infra/app.service", "systemd" },
    { root .. "/infra/.env.prod", "env" },
    { root .. "/infra/plain.yaml", "yaml" },
    { root .. "/infra/helm/values.yaml", "yaml.helm-values" },
    { root .. "/infra/helm/templates/deploy.yaml", "helm" },
    { root .. "/infra/ansible/site.yml", "yaml.ansible" },
  }
  for _, item in ipairs(cases) do
    vim.cmd.edit(vim.fn.fnameescape(item[1]))
    assert(vim.bo.filetype == item[2], ("Filetype mismatch for %s: expected %s, got %s"):format(item[1], item[2], vim.bo.filetype))
  end
  -- Verify yaml server filetypes remain strictly disjoint.
  require("core.pack").load({ "nvim-lspconfig" })
  local yamlls_fts = vim.lsp.config.yamlls.filetypes
  assert(#yamlls_fts == 1 and yamlls_fts[1] == "yaml", "yamlls must only attach to plain yaml")
  print("[PASS] Infrastructure filetype routing and disjoint LSP config")
end

local function check_harpoon_oil_lualine()
  local root = vim.env.NVIM_SMOKE_ROOT .. "/navproj"
  vim.cmd.edit(vim.fn.fnameescape(root .. "/alpha.txt"))
  require("core.pack").load({ "harpoon", "lualine.nvim" })
  local harpoon = require("core.harpoon")
  local list = harpoon.list()
  list:add()
  assert(vim.wait(1000, function() return vim.b.ide_harpoon_index == 1 end), "Harpoon buffer index missing")
  require("lualine").refresh({ force = true, place = { "statusline" } })
  local stl = vim.api.nvim_eval_statusline(vim.o.statusline, { maxwidth = 180 }).str
  assert(stl:find("H:1", 1, true) ~= nil, "Evil-lualine did not show Harpoon index: " .. stl)

  -- Check Oil context statusline
  vim.cmd.Oil()
  assert(vim.wait(2000, function() return vim.bo.filetype == "oil" end), "Oil did not open")
  require("lualine").refresh({ force = true, place = { "statusline" } })
  local oil_stl = vim.api.nvim_eval_statusline(vim.o.statusline, { maxwidth = 180 }).str
  assert(oil_stl:find("OIL ", 1, true) ~= nil and not oil_stl:find("oil://", 1, true),
    "Oil statusline should show clean OIL context: " .. oil_stl)

  -- Check light Base46 theme switch updates palette & lualine
  vim.cmd.colorscheme("base46-ayu_light")
  assert(vim.o.background == "light", "Light Base46 theme did not switch background")
  local light_b30 = require("core.theme").palette()
  assert(light_b30.black == "#fafafa", "Active theme palette did not update")
  vim.cmd.colorscheme("base46-rosepine")
  assert(vim.o.background == "dark", "Dark Base46 theme did not restore background")
  print("[PASS] Harpoon statusline index, Oil context statusline, and light/dark Base46 switch")
end

local function check_gdb_dap_and_run()
  local cdir = vim.env.NVIM_SMOKE_ROOT .. "/c_gdb"
  vim.cmd.edit(vim.fn.fnameescape(cdir .. "/main.c"))
  local project = require("core.project")
  local exes = project.find_executables(cdir)
  assert(#exes == 1 and vim.endswith(exes[1], "/prog"), "Expected single executable discovery: " .. vim.inspect(exes))

  -- Test :Run automatic executable discovery in C
  vim.cmd.Run()
  local run_buf = vim.api.nvim_get_current_buf()
  assert(vim.bo[run_buf].buftype == "terminal", ":Run did not launch terminal")
  assert(vim.wait(5000, function()
    return table.concat(vim.api.nvim_buf_get_lines(run_buf, 0, -1, false), "\n"):find("42", 1, true) ~= nil
  end), "C :Run did not output 42")
  for _, term in ipairs(Snacks.terminal.list()) do
    if term.buf == run_buf then term:close() end
  end

  -- Test native GDB DAP session
  vim.cmd.edit(vim.fn.fnameescape(cdir .. "/main.c"))
  require("core.pack").load({ "nvim-dap", "lualine.nvim" })
  local dap = require("dap")
  vim.api.nvim_win_set_cursor(0, { 4, 0 })
  dap.toggle_breakpoint()
  dap.run({
    type = "gdb",
    name = "gdb smoke",
    request = "launch",
    program = exes[1],
    cwd = cdir,
  })
  assert(vim.wait(10000, function()
    local s = dap.session()
    return s and s.current_frame and s.current_frame.line == 4
  end), "GDB DAP did not hit breakpoint")
  local session = dap.session()
  local val, eval_err
  session:evaluate({ expression = "value", frameId = session.current_frame.id, context = "watch" }, function(e, r)
    val, eval_err = r and r.result, e
  end)
  assert(vim.wait(3000, function() return val or eval_err end), "GDB evaluate timed out")
  assert(not eval_err and tostring(val):find("41", 1, true), "Expected 41, got " .. vim.inspect({ val, eval_err }))
  dap.step_over()
  assert(vim.wait(5000, function() return session.current_frame and session.current_frame.line > 4 end), "GDB step over failed")
  dap.terminate()
  assert(vim.wait(5000, function() return not dap.session() and not vim.g.ide_debug_active end), "GDB terminate failed")
  print("[PASS] C auto-run discovery and native GDB DAP debugging")
end

local function check_python_module_run_and_tasks()
  local pydir = vim.env.NVIM_SMOKE_ROOT .. "/pymod"
  vim.cmd.edit(vim.fn.fnameescape(pydir .. "/mypkg/__init__.py"))
  local tasks = require("core.build").complete_tasks("")
  assert(vim.tbl_contains(tasks, "hello"), "Task completion missing 'hello': " .. vim.inspect(tasks))
  vim.cmd("Task hello")
  assert(vim.wait(5000, function() return vim.b.ide_build_status == "BUILD OK" end), "Task hello did not complete")
  vim.cmd("Run -m mypkg")
  local buf = vim.api.nvim_get_current_buf()
  assert(vim.wait(5000, function()
    return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n"):find("PKG_OK", 1, true) ~= nil
  end), "Python :Run -m did not run module")
  for _, term in ipairs(Snacks.terminal.list()) do
    if term.buf == buf then term:close() end
  end
  print("[PASS] Python :Run -m module execution and .nvim-tasks.json completion")
end

local function check_missing_tools_graceful()
  local orig_path = vim.env.PATH
  vim.env.PATH = "/nonexistent"
  local ok_build = pcall(vim.cmd, "Build")
  assert(ok_build, ":Build errored when tool missing")
  local ok_lint = pcall(vim.cmd, "Lint")
  assert(ok_lint, ":Lint errored when tool missing")
  vim.env.PATH = orig_path
  print("[PASS] Missing-tool graceful degradation")
end

local function run()
  local mode = vim.env.NVIM_OVERHAUL_MODE or "all"
  if mode == "startup" then
    check_startup_and_cache()
    check_keymaps()
  elseif mode == "all" then
    check_infrastructure_filetypes()
    check_harpoon_oil_lualine()
    check_gdb_dap_and_run()
    check_python_module_run_and_tasks()
    check_missing_tools_graceful()
  end
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  io.stderr:write(tostring(err) .. "\n")
  vim.cmd("cquit 1")
end
vim.cmd("qa!")
