local M = {}

function M.setup()
  local path = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
  if not vim.uv.fs_stat(path .. "/lua/lazy/init.lua") then
    if vim.env.NVIM_BOOTSTRAP ~= "1" then
      vim.notify("Plugins are unavailable. Run scripts/bootstrap.sh from the Neovim configuration.", vim.log.levels.WARN)
      return false
    end
    local lockfile = vim.fn.stdpath("config") .. "/lazy-lock.json"
    local lock = vim.json.decode(table.concat(vim.fn.readfile(lockfile), "\n"))["lazy.nvim"]
    local destination = path .. ".bootstrap-" .. vim.fn.getpid()
    local out = vim.fn.system({
      "git", "clone", "--filter=blob:none", "--branch", lock.branch,
      "https://github.com/folke/lazy.nvim.git", destination,
    })
    if vim.v.shell_error == 0 then
      out = vim.fn.system({ "git", "-C", destination, "checkout", "--detach", lock.commit })
    end
    if vim.v.shell_error ~= 0 then
      vim.notify("Could not install lazy.nvim: " .. vim.trim(out), vim.log.levels.ERROR)
      vim.fn.delete(destination, "rf")
      return false
    end
    local renamed, err = vim.uv.fs_rename(destination, path)
    if not renamed then
      vim.fn.delete(destination, "rf")
      if not vim.uv.fs_stat(path .. "/lua/lazy/init.lua") then
        vim.notify("Could not place lazy.nvim: " .. err, vim.log.levels.ERROR)
        return false
      end
    end
  end
  vim.opt.rtp:prepend(path)
  return true
end

return M
