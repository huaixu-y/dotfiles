local M = {}

function M.setup()
  vim.keymap.set("x", "<", "<gv", { desc = "Indent left and keep selection" })
  vim.keymap.set("x", ">", ">gv", { desc = "Indent right and keep selection" })

  vim.keymap.set("n", "<Esc>", "<Cmd>nohlsearch<CR>", { desc = "Clear search highlight", silent = true })

  -- Neovim 0.13 already maps [b/]b to :bprevious/:bnext.
  vim.keymap.set("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })

  vim.keymap.set("n", "<leader>ff", function()
    require("picker").find_files()
  end, { desc = "Find files" })
  vim.keymap.set("n", "<leader>fr", function()
    require("picker").recent_files()
  end, { desc = "Recent files" })
  vim.keymap.set("n", "<leader>fb", function()
    require("picker").buffers()
  end, { desc = "Find buffers" })
  vim.keymap.set("n", "<leader>fg", function()
    require("picker").grep()
  end, { desc = "Live grep" })
end

return M
