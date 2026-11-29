local function check()
  local base = vim.env.NVIM_SMOKE_ROOT
  local root = base .. "/project"
  local other = base .. "/other"
  local function edit(path)
    vim.cmd.edit(vim.fn.fnameescape(path))
  end

  edit(root .. "/sub/one.txt")
  require("lazy").load({ plugins = { "harpoon", "lualine.nvim" } })
  local harpoon = require("core.harpoon")
  if vim.env.NVIM_SMOKE_RESTART == "1" then
    assert(harpoon.list():get(1).value == "sub/renamed.txt", "Project marks did not persist")
    edit(other .. "/other.txt")
    local list = harpoon.list()
    assert(list:length() == 1 and list:get(1).value == "other.txt", "Second project's marks did not persist")
    return
  end

  local picker = Snacks.picker.files({ cwd = root })
  assert(vim.wait(5000, function() return not picker:is_active() and picker:count() >= 2 end), "Picker did not discover project files")
  picker:close()
  local sample = dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/statusline-sample.lua")
  local list = harpoon.list()
  local first = vim.api.nvim_get_current_buf()
  list:add()
  assert(list:get(1).value == "sub/one.txt", vim.inspect(list:get(1)))
  edit(root .. "/sub/two.txt")
  local second = vim.api.nvim_get_current_buf()
  list:add()
  list:select(1)
  assert(vim.api.nvim_buf_get_name(0) == root .. "/sub/one.txt")

  assert(vim.wait(5000, function()
    return vim.b.gitsigns_head and vim.b.gitsigns_head ~= ""
  end), "Gitsigns did not attach to the fixture")
  vim.api.nvim_buf_set_lines(0, 0, 1, false, { "changed fixture" })
  vim.cmd.write()
  assert(vim.wait(5000, function()
    local status = vim.b.gitsigns_status_dict
    return status and status.changed == 1
  end), "Git hunk did not update")

  sample("Git hunk update")
  sample("loaded buffer switching", function(index)
    vim.api.nvim_set_current_buf(index % 2 == 0 and first or second)
  end)

  vim.cmd.Oil()
  assert(vim.wait(5000, function() return vim.api.nvim_buf_line_count(0) >= 2 end), "Oil did not render")
  local row
  for i, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
    if line:find("one.txt", 1, true) then
      row = i
      vim.api.nvim_buf_set_lines(0, i - 1, i, false, { (line:gsub("one%.txt", "renamed.txt")) })
      break
    end
  end
  assert(row, "Oil did not list one.txt")
  vim.cmd.write()
  assert(vim.wait(5000, function()
    return vim.uv.fs_stat(root .. "/sub/renamed.txt") ~= nil and list:get(1).value == "sub/renamed.txt"
  end), "Oil rename did not reconcile Harpoon")
  local changes = vim.system({ "git", "status", "--porcelain" }, { cwd = root, text = true }):wait()
  assert(changes.code == 0 and changes.stdout:find("sub/one.txt", 1, true)
    and changes.stdout:find("sub/renamed.txt", 1, true), changes.stdout)
  list:select(1)
  assert(vim.api.nvim_buf_get_name(0) == root .. "/sub/renamed.txt")

  edit(other .. "/other.txt")
  local second_list = harpoon.list()
  assert(second_list:length() == 0)
  second_list:add()
  edit(root .. "/sub/two.txt")
  assert(harpoon.list() == list and list:length() == 2)

  local original_theme = require("base46").current_theme
  local switch_to = original_theme == "onedark" and "rosepine" or "onedark"
  local original = vim.api.nvim_get_hl(0, { name = "lualine_c_normal", link = false })
  vim.cmd.colorscheme("base46-" .. switch_to)
  local new = vim.api.nvim_get_hl(0, { name = "lualine_c_normal", link = false })
  assert(original.bg and new.bg and original.bg ~= new.bg, vim.inspect({ original, new }))

  local terminal = Snacks.terminal.open({ "pwd" }, { cwd = root, interactive = false })
  assert(vim.wait(3000, function()
    return table.concat(vim.api.nvim_buf_get_lines(terminal.buf, 0, -1, false), "\n"):find(root, 1, true) ~= nil
  end), "Terminal did not report its project directory")
  terminal:close()
  local messages = vim.fn.execute("messages")
  assert(not messages:find("Error in command line", 1, true), messages)
end

local ok, err = xpcall(check, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n")
  vim.cmd("cquit 1")
end
print(vim.env.NVIM_SMOKE_RESTART == "1"
  and "Harpoon persisted across projects and restart"
  or "Picker, Oil rename, Harpoon navigation, Git changes, Base46 refresh and project terminal passed")
vim.cmd("qa!")
