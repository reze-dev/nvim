local function check()
  local pack = require("core.pack")
  local lock = vim.json.decode(table.concat(vim.fn.readfile(vim.go.packlockfile), "\n")).plugins or {}
  local specs = pack.list()
  local changed = {}
  for name, spec in pairs(specs) do
    local entry = lock[name]
    local result = spec.path and vim.system({ "git", "-C", spec.path, "rev-parse", "HEAD" }, { text = true }):wait()
    if not entry or not result or result.code ~= 0 or vim.trim(result.stdout) ~= entry.rev then
      changed[#changed + 1] = name
    end
    lock[name] = nil
  end
  for name in pairs(lock) do
    changed[#changed + 1] = name .. " (unused pin)"
  end
  table.sort(changed)
  assert(#changed == 0, "Plugin checkout differs from lockfile: " .. table.concat(changed, ", "))
  print(("Verified %d pinned plugin checkouts"):format(vim.tbl_count(specs)))
end

local ok, err = xpcall(check, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n")
  vim.cmd("cquit 1")
end
