local M = {}

function M.setup()
  -- Optional theme: fall back to the default colorscheme if install or load fails.
  local ok_add = pcall(vim.pack.add, { { src = "https://github.com/catppuccin/nvim", name = "catppuccin" } })
  local ok_mod, catppuccin = pcall(require, "catppuccin")
  if ok_add and ok_mod then
    catppuccin.setup({
      flavour = "mocha",
      -- Let terminal opacity/blur show through; float transparency applies when winblend is 0.
      transparent_background = true,
      float = { transparent = true },
    })
    pcall(vim.cmd.colorscheme, "catppuccin")
  end
end

return M
