return {
  cmd = { "ruff", "server" },
  filetypes = { "python" },
  root_markers = { "ruff.toml", ".ruff.toml", "pyproject.toml", "setup.py", "requirements.txt", ".git" },
  handlers = require("config.lsp.keymaps").handlers,
  init_options = {
    settings = {
      -- ty owns undefined-name diagnostics (unresolved-reference).
      lint = { ignore = { "F821" } },
    },
  },
}
