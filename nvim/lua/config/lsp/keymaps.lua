local M = {}

local installed_maps = {}

local function format_buffer(buf)
  vim.lsp.buf.format({ bufnr = buf, timeout_ms = 3000 })
end

local function format_selection(buf)
  local range
  local mode = vim.api.nvim_get_mode().mode
  if mode == "V" or mode == "\22" then
    -- LSP ranges are contiguous, so block selections format the covered line span.
    local start_row, end_row = vim.fn.line("v"), vim.fn.line(".")
    if start_row > end_row then
      start_row, end_row = end_row, start_row
    end
    range = { start = { start_row, 0 }, ["end"] = { end_row, -1 } }
  elseif mode == "v" then
    local start_row, end_row = vim.fn.line("v"), vim.fn.line(".")
    local start_col, end_col = vim.fn.col("v"), vim.fn.col(".")
    if start_row > end_row or (start_row == end_row and start_col > end_col) then
      start_row, end_row = end_row, start_row
      start_col, end_col = end_col, start_col
    end
    local end_line = vim.api.nvim_buf_get_lines(buf, end_row - 1, end_row, false)[1] or ""
    local line_len = #end_line
    local c = math.min(end_col, line_len)
    local b = c > 0 and end_line:byte(c) or nil
    local u8_len = (not b or b < 0x80) and 1 or (b < 0xE0 and 2 or (b < 0xF0 and 3 or 4))
    -- 0-based exclusive byte end so the character under the cursor is included.
    local end_excl = c == 0 and 0 or math.min(line_len, c - 1 + u8_len)
    range = { start = { start_row, math.max(0, start_col - 1) }, ["end"] = { end_row, end_excl } }
  end
  vim.lsp.buf.format({ bufnr = buf, timeout_ms = 3000, range = range })
end

local function sync_maps(buf)
  local clients = vim.api.nvim_buf_is_valid(buf) and vim.lsp.get_clients({ bufnr = buf }) or {}
  local installed = installed_maps[buf] or {}

  local function supports_any(method)
    for _, client in ipairs(clients) do
      if client:supports_method(method, buf) then
        return true
      end
    end
    return false
  end

  local specs = {
    {
      mode = "n",
      lhs = "gd",
      rhs = vim.lsp.buf.definition,
      method = "textDocument/definition",
      desc = "LSP definition",
    },
    {
      mode = "n",
      lhs = "gD",
      rhs = vim.lsp.buf.declaration,
      method = "textDocument/declaration",
      desc = "LSP declaration",
    },
    {
      mode = "n",
      lhs = "<leader>lf",
      rhs = function() format_buffer(buf) end,
      method = "textDocument/formatting",
      desc = "LSP format buffer",
    },
    {
      mode = "x",
      lhs = "<leader>lf",
      rhs = function() format_selection(buf) end,
      method = "textDocument/rangeFormatting",
      desc = "LSP format selection",
    },
    { mode = "n", lhs = "<leader>ld", rhs = vim.diagnostic.open_float, desc = "Open diagnostic float" },
    {
      mode = "n",
      lhs = "<leader>lq",
      rhs = function()
        vim.diagnostic.setloclist({ open = true })
      end,
      desc = "Buffer diagnostics list",
    },
    {
      mode = "n",
      lhs = "<leader>lQ",
      rhs = function()
        vim.diagnostic.setqflist({ open = true })
      end,
      desc = "Project diagnostics list",
    },
  }

  local desired = {}
  if #clients > 0 then
    for _, spec in ipairs(specs) do
      if not spec.method or supports_any(spec.method) then
        desired[spec.mode .. " " .. spec.lhs] = spec
      end
    end
  end

  for key, map in pairs(installed) do
    if not desired[key] and vim.api.nvim_buf_is_valid(buf) then
      pcall(vim.keymap.del, map.mode, map.lhs, { buf = buf })
    end
  end

  local next_installed = {}
  for key, spec in pairs(desired) do
    if not installed[key] and vim.api.nvim_buf_is_valid(buf) then
      vim.keymap.set(spec.mode, spec.lhs, spec.rhs, { buf = buf, desc = spec.desc })
    end
    next_installed[key] = { mode = spec.mode, lhs = spec.lhs }
  end
  if next(next_installed) then
    installed_maps[buf] = next_installed
  else
    installed_maps[buf] = nil
  end
end

function M.attach(client, buf)
  if client then
    sync_maps(buf)
  end
end

function M.sync(buf)
  sync_maps(buf)
end

-- Servers like ruff register formatting dynamically after LspAttach, which fires no
-- autocmd; re-sync buffer maps once registration/unregistration has been applied.
local function resync_client_buffers(client_id)
  local client = vim.lsp.get_client_by_id(client_id)
  if not client then
    return
  end
  for bufnr in pairs(client.attached_buffers) do
    M.sync(bufnr)
  end
end

M.handlers = {
  ["client/registerCapability"] = function(err, params, ctx)
    local result = vim.lsp.handlers["client/registerCapability"](err, params, ctx)
    resync_client_buffers(ctx.client_id)
    return result
  end,
  ["client/unregisterCapability"] = function(err, params, ctx)
    local result = vim.lsp.handlers["client/unregisterCapability"](err, params, ctx)
    resync_client_buffers(ctx.client_id)
    return result
  end,
}

function M.detach(buf)
  local maps = installed_maps[buf]
  installed_maps[buf] = nil
  if maps and vim.api.nvim_buf_is_valid(buf) then
    for _, map in pairs(maps) do
      pcall(vim.keymap.del, map.mode, map.lhs, { buf = buf })
    end
  end
end

return M
