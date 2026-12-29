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

local root_markers = { "ty.toml", "pyproject.toml", "setup.py", "setup.cfg", "requirements.txt", ".git" }

return {
  cmd = { "ty", "server" },
  filetypes = { "python" },
  root_markers = root_markers,
  root_dir = function(bufnr, on_dir)
    -- Without a root_dir, ty uses its cwd as workspace root and ignores files outside it.
    local fallback = vim.fn.getcwd()
    local name = vim.api.nvim_buf_get_name(bufnr)
    if name ~= "" then
      fallback = vim.fs.dirname(name)
    end
    on_dir(vim.fs.root(bufnr, root_markers) or fallback)
  end,
  handlers = handlers,
}
