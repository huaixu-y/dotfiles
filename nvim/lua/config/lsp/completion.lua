local M = {}

local augroup = vim.api.nvim_create_augroup("dotfiles.lsp_completion", { clear = true })

-- Nerd Font icons for the completion menu's kind column (requires a Nerd Font)
local kind_icons = {
  Text = "󰉿", Method = "󰆧", Function = "󰊕", Constructor = "",
  Field = "󰜢", Variable = "󰀫", Class = "󰠱", Interface = "",
  Module = "", Property = "󰜢", Unit = "󰑭", Value = "󰎠",
  Enum = "", Keyword = "󰌋", Snippet = "", Color = "󰏘",
  File = "󰈙", Reference = "󰈇", Folder = "󰉋", EnumMember = "",
  Constant = "󰏿", Struct = "󰙅", Event = "", Operator = "󰆕",
  TypeParameter = "󰊄",
}

local function completion_convert(item)
  local kind = vim.lsp.protocol.CompletionItemKind[item.kind]
  local icon = kind and kind_icons[kind]
  return { kind = (icon ~= nil and icon ~= "") and (icon .. " " .. kind) or kind }
end

function M.setup()
  vim.opt.completeopt = { "menuone", "noselect", "popup", "fuzzy" }
  vim.opt.pumheight = 10
  vim.opt.pumblend = 10

  -- Snippet tabstops need select-mode maps too; fall back to Tab/S-Tab only when neither menu nor snippet is active.
  vim.keymap.set({ "i", "s" }, "<Tab>", function()
    if vim.fn.pumvisible() == 1 then
      return "<C-n>"
    elseif vim.snippet.active({ direction = 1 }) then
      return "<Cmd>lua vim.snippet.jump(1)<CR>"
    end
    return "<Tab>"
  end, { expr = true, silent = true })
  vim.keymap.set({ "i", "s" }, "<S-Tab>", function()
    if vim.fn.pumvisible() == 1 then
      return "<C-p>"
    elseif vim.snippet.active({ direction = -1 }) then
      return "<Cmd>lua vim.snippet.jump(-1)<CR>"
    end
    return "<S-Tab>"
  end, { expr = true, silent = true })
  -- With "noselect", an open menu with nothing selected must not swallow Enter.
  vim.keymap.set("i", "<CR>", function()
    if vim.fn.pumvisible() == 1 and vim.fn.complete_info({ "selected" }).selected ~= -1 then
      return "<C-y>"
    end
    return "<CR>"
  end, { expr = true, silent = true })
end

function M.attach(client, buf)
  if not (client and client:supports_method("textDocument/completion", buf)) then
    return
  end

  vim.lsp.completion.enable(true, client.id, buf, {
    autotrigger = true,
    convert = completion_convert,
  })

  vim.keymap.set("i", "<C-Space>", vim.lsp.completion.get, { buf = buf, desc = "LSP completion" })

  -- Also trigger from the 2nd ASCII keyword character; register once per buffer.
  -- InsertCharPre fires before the char is inserted, so completeopt's fuzzy matching filters by it afterwards.
  if #vim.api.nvim_get_autocmds({ group = augroup, buf = buf }) == 0 then
    vim.api.nvim_create_autocmd("InsertCharPre", {
      group = augroup,
      buf = buf,
      callback = function()
        if vim.fn.pumvisible() ~= 0 then
          return
        end
        if not vim.v.char:match("[%w_]") then
          return
        end
        local col = vim.fn.col(".")
        -- charcol/strcharpart use char (not byte) indexing, so multibyte text before the cursor works
        local prev = col >= 2 and vim.fn.strcharpart(vim.api.nvim_get_current_line(), vim.fn.charcol(".") - 2, 1)
          or ""
        if prev:match("[%w_]") then
          vim.lsp.completion.get()
        end
      end,
    })
  end
end

return M
