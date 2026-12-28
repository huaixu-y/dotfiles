local M = {}

function M.attach(client, buf)
  if not client then
    return
  end

  -- gd/gD are not built-in defaults (those are the gr* maps); e.g. pyright has no formatting capability
  if client:supports_method("textDocument/definition", buf) then
    vim.keymap.set("n", "gd", vim.lsp.buf.definition, { buf = buf, desc = "LSP definition" })
  end
  if client:supports_method("textDocument/declaration", buf) then
    vim.keymap.set("n", "gD", vim.lsp.buf.declaration, { buf = buf, desc = "LSP declaration" })
  end
  if client:supports_method("textDocument/formatting", buf) then
    vim.keymap.set("n", "<leader>lf", vim.lsp.buf.format, { buf = buf, desc = "LSP format buffer" })
  end
  if client:supports_method("textDocument/rangeFormatting", buf) then
    vim.keymap.set("x", "<leader>lf", vim.lsp.buf.format, { buf = buf, desc = "LSP format selection" })
  end
  vim.keymap.set("n", "<leader>ld", vim.diagnostic.open_float, { buf = buf, desc = "Open diagnostic float" })
end

return M
