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

  local group = vim.api.nvim_create_augroup("dotfiles.lsp", { clear = true })
  vim.api.nvim_create_autocmd("LspAttach", {
    group = group,
    desc = "Configure LSP completion and buffer keymaps",
    callback = function(args)
      local client = vim.lsp.get_client_by_id(args.data.client_id)
      completion.attach(client, args.buf)
      keymaps.attach(client, args.buf)
    end,
  })
  vim.api.nvim_create_autocmd("LspDetach", {
    group = group,
    desc = "Sync LSP completion and keymaps when clients detach",
    callback = function(args)
      -- The detaching client is still in get_clients() during LspDetach; defer to the next tick.
      vim.schedule(function()
        if not vim.api.nvim_buf_is_valid(args.buf) then
          completion.detach(args.buf)
          keymaps.detach(args.buf)
          return
        end
        if #vim.lsp.get_clients({ bufnr = args.buf, method = "textDocument/completion" }) == 0 then
          completion.detach(args.buf)
        end
        keymaps.sync(args.buf)
      end)
    end,
  })

  -- Server configs are loaded automatically from lsp/<server>.lua.
  vim.lsp.enable({
    "ruff", -- Python linting and formatting
    "ty", -- Python type checking and completion
    "rust_analyzer", -- Rust
    "clangd", -- C, C++, ObjC/ObjC++ and CUDA
  })
end

return M
