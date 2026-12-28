local completion = require("config.lsp.completion")
local keymaps = require("config.lsp.keymaps")

local M = {}

function M.setup()
  vim.diagnostic.config({
    severity_sort = true,
    -- only errors are shown inline; other severities via signs/underline and <leader>ld
    virtual_text = { severity = vim.diagnostic.severity.ERROR },
  })

  completion.setup()

  vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("dotfiles.lsp", { clear = true }),
    desc = "Configure LSP completion and buffer keymaps",
    callback = function(args)
      local client = vim.lsp.get_client_by_id(args.data.client_id)
      completion.attach(client, args.buf)
      keymaps.attach(client, args.buf)
    end,
  })

  -- Server configs are loaded automatically from lsp/<server>.lua.
  vim.lsp.enable({ "pyright", "rust_analyzer", "clangd" })
end

return M
