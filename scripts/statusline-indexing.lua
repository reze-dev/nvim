vim.defer_fn(function()
  local ok, err = xpcall(function()
    local sample = dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/statusline-sample.lua")
    local indexed = false
    vim.api.nvim_create_autocmd("LspProgress", {
      callback = function(event)
        local progress = event.data.params.value
        local client = vim.lsp.get_client_by_id(event.data.client_id)
        if client and client.name == "rust-analyzer" and type(progress) == "table"
          and progress.kind ~= "end" and progress.title == "Roots Scanned"
          and vim.o.statusline:find("lualine", 1, true) then
          sample("rust-analyzer workspace indexing")
          indexed = true
          return true
        end
      end,
    })
    vim.cmd.edit("src/main.rs")
    require("lualine").refresh({ force = true, place = { "statusline" } })
    assert(vim.wait(12000, function() return indexed end), "No rust-analyzer indexing event with an active statusline")
  end, debug.traceback)
  if not ok then
    io.stderr:write(err .. "\n")
    vim.cmd("cquit 1")
  end
  vim.cmd("qa!")
end, 120)
