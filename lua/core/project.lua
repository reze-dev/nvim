local M = {}

local markers = {
  "Cargo.toml", "go.mod", "go.work", "pyproject.toml", "uv.lock", "build.zig",
  "CMakeLists.txt", "Makefile", "makefile", "GNUmakefile", "build.ninja",
}
local preferred = {
  rust = "Cargo.toml", go = "go.mod", gomod = "go.mod", gowork = "go.work",
  zig = "build.zig", c = "CMakeLists.txt", cpp = "CMakeLists.txt", cmake = "CMakeLists.txt",
}

local ignored_exts = {
  o = true, a = true, so = true, dylib = true, dll = true,
  d = true, rlib = true, rmeta = true, pdb = true,
  txt = true, log = true, cmake = true, json = true,
  ninja = true, lock = true, c = true, cpp = true, cc = true,
  h = true, hpp = true, rs = true, go = true, zig = true,
  sh = true, bash = true, zsh = true, lua = true, py = true,
  pl = true, rb = true, js = true, ts = true, md = true,
}

function M.git_root(path)
  local root = vim.fs.root(path, ".git")
  while root do
    local marker = vim.fs.joinpath(root, ".git")
    local stat = vim.uv.fs_stat(marker)
    if stat and (stat.type == "file" or vim.uv.fs_stat(vim.fs.joinpath(marker, "HEAD"))) then
      return root
    end
    local parent = vim.fs.dirname(root)
    if not parent or parent == root then
      break
    end
    root = vim.fs.root(parent, ".git")
  end
end

-- Prefer the nearest manifest. Filetype breaks ties in mixed-language projects.
function M.resolve()
  local file = vim.api.nvim_buf_get_name(0)
  local oil = vim.bo.filetype == "oil" and package.loaded.oil
  local directory = oil and oil.get_current_dir()
  local dir = directory or (vim.bo.buftype == "" and file ~= "" and vim.fs.dirname(file)) or vim.fn.getcwd()
  if vim.bo.filetype == "python" and file ~= "" then
    return require("languages.python").root(file), "python"
  end
  local git_root = M.git_root(dir)
  local best = preferred[vim.bo.filetype]
  local current = dir
  while current do
    if best and vim.uv.fs_stat(vim.fs.joinpath(current, best)) then
      return current, best
    end
    for _, name in ipairs(markers) do
      if vim.uv.fs_stat(vim.fs.joinpath(current, name)) then
        return current, name
      end
    end
    local parent = vim.fs.dirname(current)
    if current == git_root or parent == current then break end
    current = parent
  end

  local workspace
  local clients = package.loaded["vim.lsp"] and vim.lsp.get_clients({ bufnr = 0 }) or {}
  for _, client in ipairs(clients) do
    local root = client.config.root_dir
    if type(root) == "string" and vim.fs.relpath(root, dir) and (not workspace or #root > #workspace) then
      workspace = root
    end
  end
  return workspace or git_root or dir
end

function M.root()
  local root, manifest = M.resolve()
  if manifest == "Cargo.toml" and package.loaded["vim.lsp"] then
    for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0, name = "rust-analyzer" })) do
      if client.root_dir and vim.fs.relpath(client.root_dir, root) then
        return client.root_dir
      end
    end
  end
  return root
end

function M.cmake_dir(root)
  if vim.b.cmake_build_dir then
    local path = vim.b.cmake_build_dir
    return vim.fn.isabsolutepath(path) == 1 and path or vim.fs.joinpath(root, path)
  end
  local boundary = M.git_root(root)
  local source = root
  while source do
    if vim.uv.fs_stat(source .. "/CMakeLists.txt") then
      for _, name in ipairs({ "build", "build/debug", "build/release", "out/debug", "out/release", "cmake-build-debug", "cmake-build-release", "." }) do
        local path = vim.fs.joinpath(source, name)
        if vim.uv.fs_stat(path .. "/CMakeCache.txt") then
          return path
        end
      end
    end
    if source == boundary or source == vim.fs.dirname(source) then break end
    source = vim.fs.dirname(source)
  end
end

function M.cmake_presets(root)
  local path = vim.fs.joinpath(root, "CMakePresets.json")
  if vim.fn.filereadable(path) ~= 1 then
    return {}, {}
  end
  local ok, data = pcall(vim.json.decode, table.concat(vim.fn.readfile(path), "\n"))
  if not ok or type(data) ~= "table" then
    return {}, {}
  end
  local configure, build = {}, {}
  for _, p in ipairs(data.configurePresets or {}) do
    if type(p) == "table" and type(p.name) == "string" and not p.hidden then
      configure[#configure + 1] = p.name
    end
  end
  for _, p in ipairs(data.buildPresets or {}) do
    if type(p) == "table" and type(p.name) == "string" and not p.hidden then
      build[#build + 1] = p.name
    end
  end
  return configure, build
end

function M.find_executables(root)
  root = root or M.root()
  local candidates = {}
  local seen = {}

  local search_dirs = {
    "target/debug",
    "target/release",
    "zig-out/bin",
    "build",
    "build/bin",
    "build/debug",
    "build/release",
    "out",
    "out/debug",
    "out/release",
    "bin",
    "cmake-build-debug",
    "cmake-build-release",
  }

  local cmake_build = M.cmake_dir(root)
  if cmake_build then
    table.insert(search_dirs, 1, cmake_build)
  end
  if vim.b.cmake_build_dir then
    table.insert(search_dirs, 1, vim.b.cmake_build_dir)
  end
  local cargo_target = vim.env.CARGO_TARGET_DIR
  if cargo_target and cargo_target ~= "" then
    table.insert(search_dirs, vim.fs.joinpath(cargo_target, "debug"))
    table.insert(search_dirs, vim.fs.joinpath(cargo_target, "release"))
  end

  local function scan(dir)
    local handle = vim.uv.fs_scandir(dir)
    if not handle then return end
    while true do
      local name, ftype = vim.uv.fs_scandir_next(handle)
      if not name then break end
      if not vim.startswith(name, ".") and ftype ~= "directory" then
        local file = vim.fs.joinpath(dir, name)
        if vim.fn.isdirectory(file) == 0 and vim.fn.executable(file) == 1 then
          local ext = vim.fn.fnamemodify(file, ":e"):lower()
          if not ignored_exts[ext] and not seen[file] then
            seen[file] = true
            candidates[#candidates + 1] = file
          end
        end
      end
    end
  end

  for _, dir in ipairs(search_dirs) do
    local full_dir = vim.fn.isabsolutepath(dir) == 1 and dir or vim.fs.joinpath(root, dir)
    scan(full_dir)
  end
  scan(root)

  table.sort(candidates)
  return candidates
end

return M
