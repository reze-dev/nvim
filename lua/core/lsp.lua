local M = {}

local cached_capabilities = nil
local progress_by_client = {}
local refresh_scheduled = false

local function refresh_statusline()
  if refresh_scheduled or not package.loaded.lualine then
    return
  end
  refresh_scheduled = true
  vim.defer_fn(function()
    refresh_scheduled = false
    if package.loaded.lualine then
      require("lualine").refresh({ place = { "statusline" } })
    end
  end, 80)
end

function M.capabilities()
  if cached_capabilities then
    return vim.deepcopy(cached_capabilities)
  end
  local capabilities = require("blink.cmp").get_lsp_capabilities(nil, true)
  -- Oil dispatches file-operation requests for servers with matching filters.
  capabilities.workspace = capabilities.workspace or {}
  capabilities.workspace.fileOperations = {
    willCreate = true,
    didCreate = true,
    willRename = true,
    didRename = true,
    willDelete = true,
    didDelete = true,
    dynamicRegistration = false,
  }
  cached_capabilities = capabilities
  return vim.deepcopy(cached_capabilities)
end

function M.progress_text(bufnr)
  if not package.loaded["vim.lsp"] then
    return nil
  end
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr or 0 })) do
    local p = progress_by_client[client.id]
    if p then
      return p
    end
  end
end

function M.setup()
  local lsp = vim.lsp
  local severity = vim.diagnostic.severity
  local plain = vim.env.NVIM_PLAIN_ICONS == "1"
  vim.diagnostic.config({
    underline = true,
    update_in_insert = false,
    virtual_text = { spacing = 2, source = "if_many", prefix = "●" },
    severity_sort = true,
    float = { style = "minimal", border = "rounded", source = true, header = "", prefix = "" },
    signs = {
      text = {
        [severity.ERROR] = plain and "E" or "",
        [severity.WARN] = plain and "W" or "",
        [severity.HINT] = plain and "H" or "󰌵",
        [severity.INFO] = plain and "I" or "",
      },
    },
  })

  local actions = {
    { "gd", "textDocument/definition", lsp.buf.definition, "Go to definition" },
    { "gD", "textDocument/declaration", lsp.buf.declaration, "Go to declaration" },
    { "grr", "textDocument/references", lsp.buf.references, "Find references" },
    { "gri", "textDocument/implementation", lsp.buf.implementation, "Go to implementation" },
    { "<leader>D", "textDocument/typeDefinition", lsp.buf.type_definition, "Go to type definition" },
    { "<leader>li", "textDocument/prepareCallHierarchy", lsp.buf.incoming_calls, "Incoming calls" },
    { "<leader>lo", "textDocument/prepareCallHierarchy", lsp.buf.outgoing_calls, "Outgoing calls" },
    { "<leader>lt", "textDocument/prepareTypeHierarchy", function() lsp.buf.typehierarchy("subtypes") end, "Subtypes" },
    { "<leader>lT", "textDocument/prepareTypeHierarchy", function() lsp.buf.typehierarchy("supertypes") end, "Supertypes" },
    { "K", "textDocument/hover", lsp.buf.hover, "Hover documentation" },
    { "<leader>lk", "textDocument/signatureHelp", lsp.buf.signature_help, "Signature help" },
    { "<leader>ca", "textDocument/codeAction", lsp.buf.code_action, "Code action", { "n", "x" } },
    { "<leader>cr", "textDocument/rename", lsp.buf.rename, "Rename symbol" },
    { "<leader>rn", "textDocument/rename", lsp.buf.rename, "Rename symbol" },
    { "<F2>", "textDocument/rename", lsp.buf.rename, "Rename symbol" },
    { "<leader>ll", "textDocument/codeLens", lsp.codelens.run, "Run codelens" },
  }

  local attach = vim.api.nvim_create_augroup("UserLspConfig", { clear = true })
  local highlight = vim.api.nvim_create_augroup("LspDocumentHighlight", { clear = true })
  vim.api.nvim_create_autocmd("LspAttach", {
    group = attach,
    callback = function(ev)
      local client = lsp.get_client_by_id(ev.data.client_id)
      if not client then return end
      local buf = ev.buf
      for _, action in ipairs(actions) do
        local lhs, method, fn, desc, modes = unpack(action)
        if client:supports_method(method, buf) then
          vim.keymap.set(modes or "n", lhs, function()
            if #lsp.get_clients({ bufnr = buf, method = method }) > 0 then
              fn()
            else
              vim.notify("No attached server supports " .. desc:lower(), vim.log.levels.INFO)
            end
          end, { buffer = buf, desc = "LSP: " .. desc })
        end
      end

      if client.workspace_folders then
        vim.keymap.set("n", "<leader>lwa", lsp.buf.add_workspace_folder, { buffer = buf, desc = "Add workspace folder" })
        vim.keymap.set("n", "<leader>lwr", lsp.buf.remove_workspace_folder, { buffer = buf, desc = "Remove workspace folder" })
        vim.keymap.set("n", "<leader>lwl", function()
          vim.print(lsp.buf.list_workspace_folders())
        end, { buffer = buf, desc = "List workspace folders" })
      end

      if client:supports_method("textDocument/inlayHint", buf) then
        lsp.inlay_hint.enable(true, { bufnr = buf })
        local toggle_inlay = function()
          lsp.inlay_hint.enable(not lsp.inlay_hint.is_enabled({ bufnr = buf }), { bufnr = buf })
        end
        vim.keymap.set("n", "<leader>lh", toggle_inlay, { buffer = buf, desc = "Toggle inlay hints" })
        vim.keymap.set("n", "<leader>ui", toggle_inlay, { buffer = buf, desc = "Toggle inlay hints" })
      end

      -- Use LSP folding as a fallback when no Tree-sitter parser is active for the buffer.
      if client:supports_method("textDocument/foldingRange", buf)
          and not vim.b[buf].bigfile
          and not vim.treesitter.highlighter.active[buf] then
        for _, win in ipairs(vim.fn.win_findbuf(buf)) do
          if vim.wo[win].foldmethod == "manual" then
            vim.wo[win].foldmethod = "expr"
            vim.wo[win].foldexpr = lsp.foldexpr
          end
        end
      end

      if client:supports_method("textDocument/documentHighlight", buf) then
        vim.api.nvim_clear_autocmds({ group = highlight, buffer = buf })
        vim.api.nvim_create_autocmd("CursorHold", {
          group = highlight,
          buffer = buf,
          callback = lsp.buf.document_highlight,
        })
        vim.api.nvim_create_autocmd({ "CursorMoved", "InsertEnter", "BufLeave" }, {
          group = highlight,
          buffer = buf,
          callback = lsp.buf.clear_references,
        })
      end
    end,
  })

  vim.api.nvim_create_autocmd("LspDetach", {
    group = attach,
    callback = function(ev)
      local buf, id = ev.buf, ev.data.client_id
      if #lsp.get_clients({ id = id }) == 0 then
        progress_by_client[id] = nil
      end
      for _, client in ipairs(lsp.get_clients({ bufnr = buf, method = "textDocument/documentHighlight" })) do
        if client.id ~= id then return end
      end
      vim.api.nvim_clear_autocmds({ group = highlight, buffer = buf })
    end,
  })

  vim.api.nvim_create_autocmd("LspProgress", {
    group = attach,
    callback = function(ev)
      local value = ev.data and ev.data.params and ev.data.params.value
      local id = ev.data and ev.data.client_id
      if not id or type(value) ~= "table" then return end
      if value.kind == "end" then
        progress_by_client[id] = nil
      else
        local title = value.title or "indexing"
        if value.percentage then
          progress_by_client[id] = string.format("%s %d%%", title, value.percentage)
        else
          progress_by_client[id] = title
        end
      end
      refresh_statusline()
    end,
  })

  vim.keymap.set("n", "<leader>ld", vim.diagnostic.open_float, { desc = "Line diagnostics" })
  vim.keymap.set("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line diagnostics" })
  for key, offset in pairs({ ["["] = -1, ["]"] = 1 }) do
    vim.keymap.set("n", key .. "d", function()
      vim.diagnostic.jump({ count = offset, float = true })
    end, { desc = offset == -1 and "Previous diagnostic" or "Next diagnostic" })
    vim.keymap.set("n", key .. "e", function()
      vim.diagnostic.jump({ count = offset, float = true, severity = severity.ERROR })
    end, { desc = offset == -1 and "Previous error" or "Next error" })
  end
end

local wrapped_servers = {}

function M.enable(servers)
  local lsp = vim.lsp
  for _, name in ipairs(servers) do
    if not wrapped_servers[name] then
      wrapped_servers[name] = true
      local config = lsp.config[name]
      local root = config and config.root_dir
      local markers = config and config.root_markers
      lsp.config(name, {
        root_dir = function(buf, ready)
          if vim.b[buf].bigfile or vim.bo[buf].buftype ~= "" then
            return
          end
          if type(root) == "function" then
            root(buf, ready)
          else
            ready(root or (markers and vim.fs.root(buf, markers)))
          end
        end,
      })
    end
  end
  lsp.enable(servers)
end

return M
