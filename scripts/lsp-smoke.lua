-- The fixture has a declaration of square(), then a use of it.
local function check()
  local server = assert(vim.env.NVIM_SMOKE_SERVER, "Set NVIM_SMOKE_SERVER")
  local started = vim.uv.hrtime()
  local clients
  assert(vim.wait(15000, function()
    clients = vim.lsp.get_clients({ bufnr = 0, name = server })
    return #clients == 1
  end), "Expected one attached " .. server)
  local attach_ms = (vim.uv.hrtime() - started) / 1e6
  local client = clients[1]
  local buf = vim.api.nvim_get_current_buf()
  assert(#vim.lsp.get_clients({ bufnr = buf }) == 1, "Multiple language servers attached")

  local function request(method, params)
    assert(client:supports_method(method, buf), "Missing method: " .. method)
    local response
    assert(vim.wait(10000, function()
      response = client:request_sync(method, params, 1000, buf)
      return response and (not response.err or response.err.code ~= -32801)
    end, 200), "Timed out waiting for " .. method)
    assert(not response.err, vim.inspect(response.err))
    return response.result
  end

  vim.cmd.normal({ "G$", bang = true })
  assert(vim.fn.search("\\<square\\>", "bW") > 0)
  local params = vim.lsp.util.make_position_params(0, client.offset_encoding)
  local definition
  assert(vim.wait(15000, function()
    definition = request("textDocument/definition", params)
    return type(definition) == "table" and (definition.uri or #definition > 0)
  end, 200), "Definition did not resolve after indexing")
  local hover
  assert(vim.wait(15000, function()
    hover = request("textDocument/hover", params)
    return hover and hover.contents ~= nil
  end, 200), "Hover did not resolve")
  local completion_params = vim.deepcopy(params)
  completion_params.position.character = completion_params.position.character + 3
  local started_completion = vim.uv.hrtime()
  local completion = request("textDocument/completion", completion_params)
  local completion_ms = (vim.uv.hrtime() - started_completion) / 1e6
  assert(type(completion) == "table" and vim.iter(completion.items or completion):any(function(item)
    return item.label:find("square", 1, true) ~= nil
  end), "LSP completion did not include square")
  params.newName = "square_renamed"
  local rename = request("textDocument/rename", params)
  assert(rename and (rename.changes or rename.documentChanges), "Rename did not return edits")
  vim.lsp.util.apply_workspace_edit(rename, client.offset_encoding)
  local text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
  assert(select(2, text:gsub("square_renamed", "")) >= 2, "Rename did not affect declaration and call")
  local formatter = require("conform")
  local finished, failure
  formatter.format({ bufnr = buf, async = true, lsp_format = "fallback" }, function(err)
    failure, finished = err, true
  end)
  assert(vim.wait(5000, function() return finished end), "Formatting did not finish")
  assert(not failure, failure)
  if server == "gopls" then
    vim.api.nvim_buf_set_lines(buf, 1, 1, false, { 'import "os"' })
    assert(vim.wait(5000, function()
      return vim.iter(vim.diagnostic.get(buf)):any(function(diagnostic)
        return diagnostic.message:find("imported and not used", 1, true)
      end)
    end), "Go did not diagnose the unused import")
    vim.lsp.buf.code_action({ apply = true, context = { only = { "source.organizeImports" } } })
    assert(vim.wait(5000, function()
      return not table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n"):find('import "os"', 1, true)
    end), "Go organize-imports action did not remove the unused import")
    print("Go organize-imports action applied")
  end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local changed = false
  for i, line in ipairs(lines) do
    local replacement, count = line:gsub("square_renamed%(%s*2%s*%)", 'square_renamed("wrong type")')
    if count > 0 then
      lines[i], changed = replacement, true
    end
  end
  assert(changed, "Could not introduce a type error")
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  assert(vim.wait(15000, function()
    return #vim.diagnostic.get(buf, { severity = vim.diagnostic.severity.ERROR }) > 0
  end, 100), "The server did not report a type error")
  print(("%s attach %.1f ms, LSP completion reply %.1f ms. Definition, hover, rename, format and diagnostics passed.")
    :format(server, attach_ms, completion_ms))
end

local ok, err = xpcall(check, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n")
  vim.cmd("cquit 1")
end
vim.cmd("qa!")
