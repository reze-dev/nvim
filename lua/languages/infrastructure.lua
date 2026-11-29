local M = {}

function M.filetypes()
  local function yaml(path)
    local directory = vim.fs.dirname(path)
    local chart = vim.fs.root(directory, "Chart.yaml")
    if chart then
      local relative = vim.fs.relpath(chart, path)
      if relative and vim.startswith(relative, "templates/") then
        return "helm"
      end
      if vim.fs.basename(path):match("^values.*%.ya?ml$") then
        return "yaml.helm-values"
      end
    end
    if vim.fs.root(directory, { "ansible.cfg", ".ansible-lint", "roles", "group_vars", "host_vars" }) then
      return "yaml.ansible"
    end
    return "yaml"
  end

  vim.filetype.add({
    extension = {
      service = "systemd",
      socket = "systemd",
      timer = "systemd",
      target = "systemd",
      mount = "systemd",
      automount = "systemd",
      swap = "systemd",
      path = "systemd",
      slice = "systemd",
      scope = "systemd",
      container = "systemd",
      tfvars = "terraform-vars",
    },
    filename = {
      Containerfile = "dockerfile",
      Jenkinsfile = "groovy",
      ["docker-bake.hcl"] = "hcl",
      [".gitconfig"] = "gitconfig",
    },
    pattern = {
      [".*/Containerfile[^/]*"] = "dockerfile",
      [".*/Dockerfile[^/]*"] = "dockerfile",
      [".*/git/config"] = "gitconfig",
      [".*/systemd/.*%.conf"] = "systemd",
      [".*/docker%-compose[^/]*%.ya?ml"] = { "yaml.docker-compose", { priority = 20 } },
      [".*/compose[^/]*%.ya?ml"] = { "yaml.docker-compose", { priority = 20 } },
      [".*/[^/]+%.ya?ml"] = { yaml, { priority = 10 } },
      [".*/templates/.*%.tpl"] = function(path)
        if vim.fs.root(vim.fs.dirname(path), "Chart.yaml") then
          return "helm"
        end
      end,
    },
  })
end

function M.yaml_settings()
  return {
    redhat = { telemetry = { enabled = false } },
    yaml = {
      schemaStore = {
        enable = true,
        url = "https://www.schemastore.org/api/json/catalog.json",
      },
      schemas = {
        kubernetes = {
          "**/k8s/**/*.yaml",
          "**/k8s/**/*.yml",
          "**/kubernetes/**/*.yaml",
          "**/kubernetes/**/*.yml",
          "**/*.k8s.yaml",
          "**/*.k8s.yml",
        },
        ["https://json.schemastore.org/github-workflow.json"] = "**/.github/workflows/*",
        ["https://gitlab.com/gitlab-org/gitlab/-/raw/master/app/assets/javascripts/editor/schema/ci.json"] = "**/.gitlab-ci.yml",
      },
      validate = true,
      format = { enable = true },
    },
  }
end

return M
