local ui = require("picker.ui")
local search = require("picker.search")
local util = require("util")
local display_path = util.display_path
local truncate_tail = util.truncate_tail
local truncate_head = util.truncate_head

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
  end, {
    origin_win = origin_win,
    origin_buf = origin_buf,
    on_abort = function()
      if handle and not handle.closed then
        handle.close()
      end
    end,
  })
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

local function is_cont_byte(b)
  return b and b >= 0x80 and b < 0xC0
end

-- Byte spans { start, stop_inclusive } (1-based) of pattern matches for grep highlighting.
local function find_grep_spans(text, pat, limit)
  local spans = {}
  limit = limit or 32
  if not pat or pat == "" or text == "" then
    return spans
  end
  local from = 0
  for _ = 1, limit do
    local ok, m = pcall(vim.fn.matchstrpos, text, pat, from)
    if not ok then
      break
    end
    if type(m) ~= "table" or (m[2] or -1) < 0 then
      break
    end
    local s0, e0 = m[2], m[3]
    if e0 <= s0 then
      from = s0 + 1
    else
      spans[#spans + 1] = { s0 + 1, e0 }
      from = e0
    end
    if from >= #text then
      break
    end
  end
  if #spans > 0 then
    return spans
  end
  -- Literal fallback when Vim's regex dialect differs from ripgrep's.
  local hay, needle = text:lower(), pat:lower()
  local pos = 1
  for _ = 1, limit do
    local s, e = hay:find(needle, pos, true)
    if not s then
      break
    end
    spans[#spans + 1] = { s, e }
    pos = e + 1
  end
  return spans
end

function M.grep()
  if vim.fn.executable("rg") ~= 1 then
    vim.notify("ripgrep (rg) is required for grep", vim.log.levels.WARN)
    return nil
  end
  local cwd = vim.fn.getcwd()
  local targets = {}
  local grep_job = nil
  local render_pattern = ""

  local function render_item(label, max_width)
    local it = targets[label]
    if not it then
      return { line = "   " .. label, marks = {} }
    end

    local path_disp = display_path(it.path)
    local lnum_hl = ":" .. it.lnum .. ":"
    local lnum_part = lnum_hl .. " "
    -- Reserve up to ~40% of the line for the path so code content keeps most of the width.
    local rem = math.max(2, max_width - 3 - #lnum_part)
    local path_budget = math.max(1, math.min(vim.fn.strdisplaywidth(path_disp), math.max(8, math.floor(rem * 0.4))))
    if path_budget > rem - 1 then
      path_budget = math.max(1, rem - 1)
    end
    local disp_p = truncate_tail(path_disp, path_budget)

    -- Replace control chars with 1-byte equivalents so rg byte columns stay exact.
    local clean = it.text:gsub("\t", " "):gsub("[%z\1-\31\127]", "?")
    local content_base = 3 + #disp_p + #lnum_part
    local budget_c = math.max(1, max_width - content_base)
    local disp_c
    if vim.fn.strdisplaywidth(clean) <= budget_c then
      disp_c = clean
    else
      local first = find_grep_spans(clean, render_pattern, 1)[1]
      local pre_w = first and vim.fn.strdisplaywidth(clean:sub(1, first[1] - 1)) or 0
      if first and pre_w > math.floor(budget_c * 0.45) then
        -- Match sits far right: keep brief context and give most of the width to the match.
        local ctx = math.min(12, math.max(2, math.floor(budget_c * 0.25)))
        local slice_start = math.max(1, first[1] - ctx)
        while slice_start > 1 and is_cont_byte(clean:byte(slice_start)) do
          slice_start = slice_start - 1
        end
        disp_c = truncate_head("…" .. clean:sub(slice_start), budget_c)
      else
        disp_c = truncate_head(clean, budget_c)
      end
    end

    local line = "   " .. disp_p .. lnum_part .. disp_c
    local marks = {}
    local slash = disp_p:match("^.*()/")
    if slash then
      marks[#marks + 1] = { col = 3, stop = 3 + slash, hl = "DotfilesDashboardPickerDirectory" }
      if slash < #disp_p then
        marks[#marks + 1] = { col = 3 + slash, stop = 3 + #disp_p, hl = "DotfilesDashboardPickerPath" }
      end
    else
      marks[#marks + 1] = { col = 3, stop = 3 + #disp_p, hl = "DotfilesDashboardPickerPath" }
    end
    marks[#marks + 1] = { col = 3 + #disp_p, stop = 3 + #disp_p + #lnum_hl, hl = "DotfilesDashboardPickerCount" }

    for _, span in ipairs(find_grep_spans(disp_c, render_pattern)) do
      local s1, e1 = span[1], span[2]
      while s1 > 1 and is_cont_byte(disp_c:byte(s1)) do
        s1 = s1 - 1
      end
      while e1 < #disp_c and is_cont_byte(disp_c:byte(e1 + 1)) do
        e1 = e1 + 1
      end
      local col, stop = content_base + s1 - 1, content_base + e1
      if stop > col and stop <= #line then
        marks[#marks + 1] = { col = col, stop = stop, hl = "DotfilesDashboardPickerMatch" }
      end
    end
    return { line = line, marks = marks }
  end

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
    render_item = render_item,
    empty_label = "No matching lines",
    idle_label = "Type a pattern to search (regex)",
    on_query = function(query)
      if handle.closed then
        return
      end
      cancel_job()
      targets = {}
      render_pattern = query:match("^%s*$") and "" or query
      if render_pattern == "" then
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
