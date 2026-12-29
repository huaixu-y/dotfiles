local ui = require("picker.ui")
local search = require("picker.search")
local display_path = require("util").display_path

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

function M.buffers()
  local infos = vim.fn.getbufinfo({ buflisted = 1 })
  table.sort(infos, function(a, b)
    return a.lastused > b.lastused
  end)
  local items, target_bufs, seen = {}, {}, {}
  for _, info in ipairs(infos) do
    local name = info.name ~= "" and vim.fn.fnamemodify(info.name, ":~:.") or "[No Name]"
    local base = display_path(name) .. (info.changed == 1 and " [+]" or "")
    local label, n = base, 2
    while seen[label] do
      label = base .. " (" .. n .. ")"
      n = n + 1
    end
    seen[label] = true
    target_bufs[label] = info.bufnr
    items[#items + 1] = label
  end
  return ui.pick(items, "Buffers", function(label)
    local buf = target_bufs[label]
    if buf and vim.api.nvim_buf_is_valid(buf) then
      vim.cmd.buffer(buf)
    end
  end)
end

function M.grep()
  if vim.fn.executable("rg") ~= 1 then
    vim.notify("ripgrep (rg) is required for grep", vim.log.levels.WARN)
    return nil
  end
  local cwd = vim.fn.getcwd()
  local targets = {}
  local grep_job = nil

  local function cancel_job()
    if grep_job then
      grep_job.cancel()
      grep_job = nil
    end
  end

  local handle
  handle = ui.pick({}, "Grep", function(label)
    local item = targets[label]
    if not item then
      return
    end
    edit(vim.fs.joinpath(cwd, item.path))
    local target_win = vim.api.nvim_get_current_win()
    local target_buf = vim.api.nvim_get_current_buf()
    -- Defer cursor placement until insert-mode mappings finish their cursor fixup.
    vim.schedule(function()
      if not vim.api.nvim_win_is_valid(target_win) or vim.api.nvim_win_get_buf(target_win) ~= target_buf then
        return
      end
      local line_count = vim.api.nvim_buf_line_count(target_buf)
      pcall(vim.api.nvim_win_set_cursor, target_win, { math.min(item.lnum, line_count), math.max(0, item.col - 1) })
      vim.api.nvim_win_call(target_win, function()
        vim.cmd("normal! zz")
      end)
    end)
  end, {
    truncate = "head",
    empty_label = "No matching lines",
    idle_label = "Type a pattern to search (regex)",
    on_query = function(query)
      if handle.closed then
        return
      end
      cancel_job()
      targets = {}
      if query:match("^%s*$") then
        handle.set_files({}, true)
        return
      end
      grep_job = search.grep(query, function(items, done, code)
        if handle.closed then
          return
        end
        local new_labels = {}
        for i, item in ipairs(items) do
          local text = item.text:gsub("^%s+", ""):gsub("%s+$", "")
          local label = string.format("%s:%d: %s", item.path, item.lnum, text)
          targets[label] = item
          new_labels[i] = label
        end
        handle.set_files(new_labels, done, code == 2 and "Invalid pattern" or nil)
      end)
    end,
    on_close = cancel_job,
  })
  return handle
end

function M.new_file()
  return ui.new_file()
end

function M.cancel_search()
  search.cancel()
end

return M
