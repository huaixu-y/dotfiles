local keymaps = require("config.lsp.keymaps")
local lsp_diagnostic = require("vim.lsp.diagnostic")

local function filter_items(items)
  return vim.tbl_filter(function(d)
    -- Ruff owns lint hints: drop ty's code-less Unnecessary hints (e.g. "`x` is unused").
    return not (d.code == nil and vim.tbl_contains(d.tags or {}, 1))
  end, items or {})
end

local handlers = vim.tbl_extend("force", {}, keymaps.handlers, {
  ["textDocument/diagnostic"] = function(err, result, ctx)
    if result and result.kind == "full" then
      result.items = filter_items(result.items)
      for _, related in pairs(result.relatedDocuments or {}) do
        if related.kind == "full" then
          related.items = filter_items(related.items)
        end
      end
    end
    return lsp_diagnostic.on_diagnostic(err, result, ctx)
  end,
})

return {
  cmd = { "ty", "server" },
  filetypes = { "python" },
  root_markers = { "ty.toml", "pyproject.toml", "setup.py", "setup.cfg", "requirements.txt", ".git" },
  handlers = handlers,
}
