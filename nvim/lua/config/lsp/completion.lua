local M = {}

local augroup = vim.api.nvim_create_augroup("dotfiles.lsp_completion", { clear = true })
local KEYWORD_DEBOUNCE_MS = 60
local keyword_trigger_seq = 0
local keyword_autocmds = {}

function M.setup()
  vim.opt.completeopt = { "menuone", "noselect", "popup", "fuzzy" }
  vim.opt.pumheight = 10
  vim.opt.pumblend = 10
  keyword_autocmds = {}
end

function M.attach(client, buf)
  if not (client and client:supports_method("textDocument/completion", buf)) then
    return
  end

  vim.lsp.completion.enable(true, client.id, buf, {
    autotrigger = true,
  })

  vim.keymap.set("i", "<C-Space>", vim.lsp.completion.get, { buf = buf, desc = "LSP completion" })

  -- Also trigger from the 2nd ASCII keyword character; register once per buffer.
  if not keyword_autocmds[buf] then
    keyword_autocmds[buf] = vim.api.nvim_create_autocmd("InsertCharPre", {
      group = augroup,
      buf = buf,
      desc = "Trigger LSP completion on second keyword character",
      callback = function()
        if vim.fn.pumvisible() ~= 0 or not vim.v.char:match("[%w_]") then
          return
        end
        local col = vim.fn.col(".")
        -- charcol/strcharpart use char (not byte) indexing, so multibyte text before the cursor works
        local prev = col >= 2 and vim.fn.strcharpart(vim.api.nvim_get_current_line(), vim.fn.charcol(".") - 2, 1)
          or ""
        if not prev:match("[%w_]") then
          return
        end

        -- Debounce rapid keystrokes: vim.lsp.completion.get() cancels in-flight requests on each call.
        keyword_trigger_seq = keyword_trigger_seq + 1
        local seq = keyword_trigger_seq
        local win = vim.api.nvim_get_current_win()
        local line_num = vim.fn.line(".")
        local expected_col = col - 1 + #vim.v.char
        vim.defer_fn(function()
          if seq ~= keyword_trigger_seq
            or not vim.api.nvim_buf_is_valid(buf)
            or vim.api.nvim_get_current_buf() ~= buf
            or vim.api.nvim_get_current_win() ~= win
            or vim.api.nvim_get_mode().mode:sub(1, 1) ~= "i"
            or vim.fn.pumvisible() ~= 0
          then
            return
          end
          local pos = vim.api.nvim_win_get_cursor(win)
          local byte_col = pos[2]
          -- Confirm the cursor stayed right after the inserted character.
          if pos[1] ~= line_num or byte_col ~= expected_col then
            return
          end
          -- InsertCharPre fired before the char was inserted; confirm it still precedes the cursor.
          if vim.api.nvim_get_current_line():sub(1, byte_col):match("[%w_][%w_]$") then
            vim.lsp.completion.get()
          end
        end, KEYWORD_DEBOUNCE_MS)
      end,
    })
  end
end

function M.detach(buf)
  if keyword_autocmds[buf] then
    pcall(vim.api.nvim_del_autocmd, keyword_autocmds[buf])
    keyword_autocmds[buf] = nil
  end
  if vim.api.nvim_buf_is_valid(buf) then
    pcall(vim.keymap.del, "i", "<C-Space>", { buf = buf })
  end
end

return M
