local M = {}

local force_scope
local last_scope
local active_scope

local function scope()
  if force_scope then
    return force_scope
  end

  local cwd = vim.fn.getcwd()
  local file = vim.api.nvim_buf_get_name(0)
  if vim.bo.buftype ~= "" or file:match("^%w[%w+.-]*://") then
    return last_scope or cwd
  end
  if file == "" then
    return cwd
  end

  local cached = vim.b.harpoon_scope
  if not cached or cached.file ~= file or cached.cwd ~= cwd then
    cached = {
      file = file,
      cwd = cwd,
      root = require("core.project").git_root(file)
        or vim.fs.root(file, { "go.work", "go.mod", "Cargo.toml", "pyproject.toml", "CMakeLists.txt" })
        or cwd,
    }
    vim.b.harpoon_scope = cached
  end
  last_scope = cached.root
  return cached.root
end

local function resolve(root, path)
  if vim.fn.isabsolutepath(path) == 1 then
    return vim.fs.normalize(path)
  end
  return vim.fs.normalize(vim.fs.joinpath(root, path))
end

local function refresh_buffer_index(harpoon, bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].buftype ~= "" then
    return
  end
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == "" then
    vim.b[bufnr].ide_harpoon_index = nil
    return
  end
  local normalized = vim.fs.normalize(name)
  local root = scope()
  local list = harpoon:list()
  for index = 1, list:length() do
    local item = list:get(index)
    if item and resolve(root, item.value) == normalized then
      vim.b[bufnr].ide_harpoon_index = index
      return
    end
  end
  vim.b[bufnr].ide_harpoon_index = nil
end

local function refresh_all_indices(harpoon)
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(bufnr) and vim.bo[bufnr].buftype == "" then
      refresh_buffer_index(harpoon, bufnr)
    end
  end
  local lualine = package.loaded.lualine
  if lualine then
    lualine.refresh({ place = { "statusline" } })
  end
end

local function activate(harpoon, root)
  if active_scope ~= root then
    local previous = force_scope
    force_scope = root
    -- Harpoon 2 loads the on-disk data for the current key in setup().
    harpoon:setup()
    active_scope = root
    force_scope = previous
  end
end

function M.list()
  local harpoon = require("harpoon")
  activate(harpoon, scope())
  return harpoon:list()
end

function M.index(bufnr)
  return vim.b[bufnr or vim.api.nvim_get_current_buf()].ide_harpoon_index
end

local function reconcile(harpoon, actions)
  local changes = {}
  local roots = {}
  for _, action in ipairs(actions) do
    local src = action.src_url or action.url
    local dest = action.dest_url
    if (action.type == "move" or action.type == "delete") and src and vim.startswith(src, "oil://") then
      src = vim.fs.normalize(src:sub(7))
      changes[#changes + 1] = {
        src = src,
        dest = dest and vim.startswith(dest, "oil://") and vim.fs.normalize(dest:sub(7)) or nil,
        directory = action.entry_type == "directory",
      }
      roots[require("core.project").git_root(src) or vim.fn.getcwd()] = true
    end
  end
  if #changes == 0 then
    return
  end
  local original_root = scope()
  roots[original_root] = true
  for root in pairs(roots) do
    force_scope = root
    activate(harpoon, root)
    local list = harpoon:list()
    local updated = false
    for _, change in ipairs(changes) do
      for index = 1, list:length() do
        local item = list:get(index)
        local path = item and resolve(root, item.value)
        local suffix = path and change.directory and vim.fs.relpath(change.src, path)
        if path and (path == change.src or suffix) then
          if change.dest then
            local target = suffix and suffix ~= "." and vim.fs.joinpath(change.dest, suffix) or change.dest
            local value = vim.fs.relpath(root, target) or target
            list:replace_at(index, { value = value, context = item.context })
          else
            list:remove_at(index)
          end
          updated = true
        end
      end
    end
    if updated then
      harpoon:sync()
    end
    force_scope = nil
  end
  activate(harpoon, original_root)
  refresh_all_indices(harpoon)
end

function M.setup()
  local harpoon = require("harpoon")
  local select_file = require("harpoon.config").get_default_config().default.select
  harpoon:setup({
    settings = { key = scope, sync_on_ui_close = true },
    default = {
      get_root_dir = scope,
      select = function(item, list, opts)
        local file = resolve(scope(), item.value)
        if vim.uv.fs_stat(file) or vim.fn.bufnr(file) > 0 then
          select_file({ value = file, context = item.context }, list, opts)
        else
          vim.notify("Harpoon file is missing: " .. file, vim.log.levels.WARN)
        end
      end,
    },
  })

  active_scope = scope()
  local function on_list_change()
    vim.schedule(function()
      refresh_all_indices(harpoon)
    end)
  end
  harpoon:extend({
    ADD = on_list_change,
    REMOVE = on_list_change,
    REORDER = on_list_change,
    LIST_CHANGE = on_list_change,
    UI_CREATE = function(cx)
      vim.keymap.set("n", "<C-v>", function()
        harpoon.ui:select_menu_item({ vsplit = true })
      end, { buffer = cx.bufnr, desc = "Harpoon: open in vsplit" })
      vim.keymap.set("n", "<C-s>", function()
        harpoon.ui:select_menu_item({ split = true })
      end, { buffer = cx.bufnr, desc = "Harpoon: open in hsplit" })
      vim.keymap.set("n", "<C-t>", function()
        harpoon.ui:select_menu_item({ tabedit = true })
      end, { buffer = cx.bufnr, desc = "Harpoon: open in tab" })
    end,
  })

  local group = vim.api.nvim_create_augroup("HarpoonProjects", { clear = true })
  vim.api.nvim_create_autocmd("DirChanged", {
    group = group,
    callback = function()
      last_scope = nil
      activate(harpoon, scope())
      refresh_all_indices(harpoon)
    end,
  })
  vim.api.nvim_create_autocmd("BufEnter", {
    group = group,
    callback = function(ev)
      activate(harpoon, scope())
      refresh_buffer_index(harpoon, ev.buf)
    end,
  })
  vim.api.nvim_create_autocmd("User", {
    group = group,
    pattern = "OilActionsPost",
    callback = function(ev)
      if not ev.data.err then
        reconcile(harpoon, ev.data.actions)
      end
    end,
  })
  refresh_all_indices(harpoon)
end

function M.pick()
  local list = M.list()
  local root = scope()
  local items = {}
  for index = 1, list:length() do
    local item = list:get(index)
    if item then
      local pos = item.context and item.context.row and { item.context.row, item.context.col or 0 } or nil
      items[#items + 1] = {
        text = string.format("[%d] %s", index, item.value),
        file = resolve(root, item.value),
        pos = pos,
      }
    end
  end
  Snacks.picker({ source = "harpoon", title = "Harpoon", items = items })
end

return M
