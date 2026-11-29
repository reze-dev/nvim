local M = {}

function M.command(root, action, args)
  local command = { "go", action }
  -- The Go toolchain may attempt VCS stamping for a main package even in a
  -- standalone module. Preserve normal stamping in Git worktrees.
  if not require("core.project").git_root(root) then
    command[#command + 1] = "-buildvcs=false"
  end
  local tags = vim.g.go_build_tags
  if type(tags) == "string" and tags ~= "" then
    command[#command + 1] = "-tags=" .. tags
  end
  return vim.list_extend(command, args)
end

function M.setup()
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("GoToolchain", { clear = true }),
    pattern = { "go", "gomod", "gowork" },
    callback = function(event)
      vim.api.nvim_buf_create_user_command(event.buf, "GoBuildTags", function(opts)
        local tags = vim.trim(opts.args or "")
        vim.g.go_build_tags = tags ~= "" and tags or nil
        local flag = vim.g.go_build_tags and ("-tags=" .. vim.g.go_build_tags) or nil
        for _, client in ipairs(vim.lsp.get_clients({ bufnr = event.buf, name = "gopls" })) do
          client.settings.gopls = client.settings.gopls or {}
          client.settings.gopls.buildFlags = flag and { flag } or {}
          client:notify("workspace/didChangeConfiguration", { settings = client.settings })
        end
        vim.notify(
          vim.g.go_build_tags and ("Go build tags: " .. vim.g.go_build_tags) or "Go build tags cleared",
          vim.log.levels.INFO
        )
      end, { nargs = "?", desc = "Set or clear Go build tags (updates :Build, :Run, and gopls)" })
    end,
  })
end

return M
