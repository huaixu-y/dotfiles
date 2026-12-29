local ui = require("picker.ui")
local search = require("picker.search")

local M = {}

local function edit(path)
  vim.cmd.edit(vim.fn.fnameescape(path))
end

function M.find_files()
  local cwd = vim.fn.getcwd()
  -- Open first so closing any previous picker cancels its own search, not the new one.
  -- ui.pick tracks the underlying origin window (not the old prompt float) in handle.parent.
  local handle = ui.pick({}, "Find file", function(choice)
    edit(vim.fs.joinpath(cwd, choice))
  end, {
    loading = true,
    on_close = function()
      search.cancel()
    end,
  })
  local origin_win = handle.parent
  local origin_buf = vim.api.nvim_win_is_valid(origin_win) and vim.api.nvim_win_get_buf(origin_win) or nil
  search.find_files(function(_search_cwd, files, done)
    if handle and not handle.closed then
      handle.set_files(files, done)
    end
  end, { origin_win = origin_win, origin_buf = origin_buf })
  return handle
end

function M.recent_files()
  local seen, files = {}, {}
  for _, path in ipairs(vim.v.oldfiles) do
    if vim.fn.filereadable(path) == 1 and not seen[path] then
      seen[path] = true
      files[#files + 1] = path
      if #files >= 200 then
        break
      end
    end
  end
  return ui.pick(files, "Recent files", edit)
end

function M.new_file()
  return ui.new_file()
end

function M.cancel_search()
  search.cancel()
end

return M
