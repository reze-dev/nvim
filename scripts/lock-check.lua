local function check()
  local config = require("lazy.core.config")
  local lock = vim.json.decode(table.concat(vim.fn.readfile(config.options.lockfile), "\n"))
  local changed = {}
  for name, spec in pairs(config.plugins) do
    local entry = lock[name]
    local result = vim.system({ "git", "-C", spec.dir, "rev-parse", "HEAD" }, { text = true }):wait()
    if not entry or result.code ~= 0 or vim.trim(result.stdout) ~= entry.commit then
      changed[#changed + 1] = name
    end
    lock[name] = nil
  end
  for name in pairs(lock) do
    changed[#changed + 1] = name .. " (unused pin)"
  end
  table.sort(changed)
  assert(#changed == 0, "Plugin checkout differs from lockfile: " .. table.concat(changed, ", "))
  print(("Verified %d pinned plugin checkouts"):format(vim.tbl_count(config.plugins)))
end

local ok, err = xpcall(check, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n")
  vim.cmd("cquit 1")
end
