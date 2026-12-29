-- gettext binds the message catalog before init.lua runs, so vim.env cannot switch it here
vim.cmd("language messages C")

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

require("config.options").setup()
require("config.autocmds").setup()
require("config.keymaps").setup()
require("config.plugins").setup()
require("config.highlights").setup()

-- Start page (after the theme and shared highlights so it can read the palette)
require("dashboard").setup()

require("config.lsp").setup()
