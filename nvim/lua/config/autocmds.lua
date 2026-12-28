local M = {}

function M.setup()
  vim.api.nvim_create_autocmd("TextYankPost", {
    group = vim.api.nvim_create_augroup("dotfiles.yank_highlight", { clear = true }),
    desc = "Highlight yanked text",
    callback = function() vim.hl.hl_op() end,
  })

  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("dotfiles.close_with_q", { clear = true }),
    pattern = { "help", "qf", "man" },
    desc = "Close special buffers with q",
    callback = function(args)
      vim.keymap.set("n", "q", "<Cmd>quit<CR>", { buf = args.buf, nowait = true, silent = true, desc = "Close window" })
    end,
  })
end

return M
