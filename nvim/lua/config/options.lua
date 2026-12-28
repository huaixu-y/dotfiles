local M = {}

function M.setup()
  -- Indentation
  vim.opt.tabstop = 4
  vim.opt.shiftwidth = 4
  vim.opt.expandtab = true
  vim.opt.smartindent = true

  -- Hybrid relative line numbers
  vim.opt.number = true
  vim.opt.relativenumber = true

  -- General editing
  vim.opt.undofile = true
  vim.opt.swapfile = false
  vim.opt.ignorecase = true
  vim.opt.smartcase = true
  vim.opt.hlsearch = false
  vim.opt.splitright = true
  vim.opt.splitbelow = true
  vim.opt.scrolloff = 8
  vim.opt.signcolumn = "yes"
  vim.opt.termguicolors = true -- required by Catppuccin
  vim.opt.winborder = "rounded"
  vim.opt.clipboard = "unnamedplus"
end

return M
