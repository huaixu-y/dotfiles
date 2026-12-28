local ui = require("picker.ui")
local search = require("picker.search")

local M = {}

local function edit(path)
  vim.cmd.edit(vim.fn.fnameescape(path))
end

function M.find_files()
  search.find_files(function(cwd, files)
    ui.pick(files, "Find file", function(choice)
      edit(vim.fs.joinpath(cwd, choice))
    end)
  end)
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
  ui.pick(files, "Recent files", edit)
end

function M.new_file()
  ui.new_file()
end

function M.cancel_search()
  search.cancel()
end

return M
