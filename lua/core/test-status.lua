return function(client)
  local active = {}
  client.listeners.run = function(adapter, _, positions)
    local files = {}
    for _, id in ipairs(positions) do
      local node = client:get_position(id, { adapter = adapter })
      local position = node and node:data()
      if position and position.type ~= "dir" then
        files[position.path] = true
      end
    end
    active[adapter] = files
    vim.schedule(function()
      for path in pairs(files) do
        local buf = vim.fn.bufnr(path)
        if buf > 0 then
          vim.b[buf].ide_test_status = "TEST"
          vim.b[buf].ide_test_counts = nil
        end
      end
      if package.loaded.lualine then
        require("lualine").refresh({ place = { "statusline" } })
      end
    end)
  end

  client.listeners.results = function(adapter, results, partial)
    if partial or not active[adapter] then
      return
    end
    local files = active[adapter]
    active[adapter] = nil
    local passed, failed, skipped = 0, 0, 0
    for _, result in pairs(results) do
      if result.status == "failed" then
        failed = failed + 1
      elseif result.status == "passed" then
        passed = passed + 1
      elseif result.status == "skipped" then
        skipped = skipped + 1
      end
    end
    local status = failed > 0 and "TEST FAILED" or passed > 0 and "TEST OK" or "TEST SKIPPED"
    local counts = { passed = passed, failed = failed, skipped = skipped }
    vim.schedule(function()
      for path in pairs(files) do
        local buf = vim.fn.bufnr(path)
        if buf > 0 then
          vim.b[buf].ide_test_status = status
          vim.b[buf].ide_test_counts = counts
        end
      end
      if package.loaded.lualine then
        require("lualine").refresh({ place = { "statusline" } })
      end
    end)
  end

  return {}
end
