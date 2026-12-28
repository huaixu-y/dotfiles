local M = {}

function M.setup()
  -- Indentation
  vim.opt.tabstop = 4
  vim.opt.shiftwidth = 4
  vim.opt.expandtab = true

  -- Neovim's Lua ftplugin does not set width; default to 2 spaces (EditorConfig runs after FileType and overrides it).
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("dotfiles.lua_indent", { clear = true }),
    pattern = "lua",
    desc = "Default Lua indentation to 2 spaces",
    callback = function(args)
      vim.bo[args.buf].tabstop = 2
      vim.bo[args.buf].shiftwidth = 2
      vim.bo[args.buf].softtabstop = -1
    end,
  })

  -- Hybrid relative line numbers
  vim.opt.number = true
  vim.opt.relativenumber = true

  -- General editing
  vim.opt.undofile = true
  vim.opt.swapfile = false
  vim.opt.ignorecase = true
  vim.opt.smartcase = true
  vim.opt.hlsearch = true
  vim.opt.splitright = true
  vim.opt.splitbelow = true
  vim.opt.scrolloff = 8
  vim.opt.sidescrolloff = 8
  vim.opt.cursorline = true
  vim.opt.splitkeep = "screen"
  vim.opt.updatetime = 250
  vim.opt.signcolumn = "yes"
  vim.opt.termguicolors = true -- required by Catppuccin
  vim.opt.winborder = "rounded"
  vim.opt.clipboard = "unnamedplus"
end

return M
