-- Floating UI components: single-line prompt and filtered file picker.
local util = require("util")

local M = {}

local ns = vim.api.nvim_create_namespace("dotfiles.picker")

local PICKER_HEIGHT = 25
local DEBOUNCE_MS = 25

-- Packed negative keys let table.sort use its C comparator; 2^53 keeps doubles exact.
local INDEX_BASE = 10000000
local SCORE_OFFSET = 100000000

local BOUNDARY = { [47] = true, [95] = true, [45] = true, [46] = true } -- / _ - .

local function edit(path)
  vim.cmd.edit(vim.fn.fnameescape(path))
end

local truncate_tail = util.truncate_tail
local truncate_head = util.truncate_head
local display_path = util.display_path

local function chunks_width(chunks)
  local width = 0
  for _, chunk in ipairs(chunks) do
    width = width + vim.fn.strdisplaywidth(chunk[1])
  end
  return width
end

local function adaptive_title(label, width)
  local title = " " .. label .. " "
  return vim.fn.strdisplaywidth(title) <= width and title or ""
end

local function key_footer(width, full, compact)
  local chunks = width >= chunks_width(full) and full or compact
  if width >= chunks_width(chunks) then
    return chunks
  end
  if width >= 5 then
    return { { "Enter", "DotfilesDashboardKey" } }
  end
  return {}
end

local FLOAT_WINHIGHLIGHT = table.concat({
  "Normal:DotfilesDashboardPickerNormal",
  "NormalFloat:DotfilesDashboardPickerNormal",
  "FloatBorder:DotfilesDashboardPickerBorder",
  "FloatTitle:DotfilesDashboardPickerTitle",
  "FloatFooter:DotfilesDashboardPickerFooter",
}, ",")
local PICKER_WINHIGHLIGHT = FLOAT_WINHIGHLIGHT .. ",CursorLine:DotfilesDashboardPickerSelection"

local function decorate_input(input_win, input_buf)
  vim.wo[input_win].wrap = false
  vim.wo[input_win].list = true
  vim.wo[input_win].listchars = "precedes:…,extends:…"
  vim.wo[input_win].sidescrolloff = 0
  vim.api.nvim_buf_set_extmark(input_buf, ns, 0, 0, {
    virt_text = { { " ❯ ", "DotfilesDashboardKey" } },
    virt_text_pos = "inline",
    right_gravity = false, -- keep the prompt before text inserted at column zero
  })
end

local active_handle = nil

local function close_active()
  if active_handle then
    active_handle.close()
  end
end

-- Shared centered floating input window with lifecycle cleanup and common close keys.
-- opts: layout() -> win config, on_resize(win), on_close()
local function open_input(opts)
  close_active()
  local parent = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_create_buf(false, true)
  local group = vim.api.nvim_create_augroup("dotfiles.dashboard.prompt." .. buf, { clear = true })
  local handle = { buf = buf, win = nil, parent = parent, group = group, closed = false, extra_win = nil }

  function handle.close_extra() end

  function handle.close()
    if handle.closed then
      return
    end
    handle.closed = true
    if active_handle == handle then
      active_handle = nil
    end
    -- Only steal focus back when focus is still inside one of our own floats.
    local cur = vim.api.nvim_get_current_win()
    local restore = cur == handle.win or (handle.extra_win and cur == handle.extra_win)
    vim.cmd.stopinsert()
    vim.api.nvim_del_augroup_by_id(group)
    handle.close_extra()
    if handle.win and vim.api.nvim_win_is_valid(handle.win) then
      vim.api.nvim_win_close(handle.win, true)
    end
    if restore and vim.api.nvim_win_is_valid(parent) then
      vim.api.nvim_set_current_win(parent)
    end
    if opts.on_close then
      opts.on_close()
    end
  end

  local config = opts.layout()
  config.style = "minimal"
  if config.border == nil then
    config.border = "rounded"
  end
  config.zindex = 61
  handle.win = vim.api.nvim_open_win(buf, true, config)
  vim.wo[handle.win].winhighlight = FLOAT_WINHIGHLIGHT
  vim.bo[buf].bufhidden = "wipe"
  decorate_input(handle.win, buf)

  local key_opts = { buf = buf, nowait = true, silent = true }
  for _, mode in ipairs({ "i", "n" }) do
    vim.keymap.set(mode, "<Esc>", handle.close, key_opts)
    vim.keymap.set(mode, "<C-c>", handle.close, key_opts)
  end

  vim.api.nvim_create_autocmd("VimResized", {
    group = group,
    callback = function()
      if not handle.closed and vim.api.nvim_win_is_valid(handle.win) then
        opts.on_resize(handle.win)
      end
    end,
  })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = group,
    pattern = tostring(handle.win),
    once = true,
    callback = handle.close,
  })

  active_handle = handle
  return handle
end

function M.new_file()
  local input
  local cwd = display_path(vim.fn.getcwd())
  if cwd:sub(-1) ~= "/" then
    cwd = cwd .. "/"
  end

  local function footer(width)
    local full = {
      { "Enter", "DotfilesDashboardKey" },
      { " create  ", "DotfilesDashboardPickerFooter" },
      { "Esc", "DotfilesDashboardKey" },
      { " cancel", "DotfilesDashboardPickerFooter" },
    }
    local compact = {
      { "Enter", "DotfilesDashboardKey" },
      { "  ", "DotfilesDashboardPickerFooter" },
      { "Esc", "DotfilesDashboardKey" },
    }
    local chunks = key_footer(width, full, compact)
    if chunks == full then
      local cwd_width = width - chunks_width(full) - 3
      if cwd_width >= 8 then
        table.insert(chunks, 1, { truncate_tail(cwd, cwd_width) .. " · ", "DotfilesDashboardPickerFooter" })
      end
    end
    return chunks
  end

  local function layout()
    local width = math.max(1, math.min(60, math.floor(vim.o.columns * 0.65), vim.o.columns - 4))
    local title = adaptive_title("New file", width)
    return {
      relative = "editor",
      row = math.max(0, math.floor((vim.o.lines - 5) / 2)),
      col = math.max(0, math.floor((vim.o.columns - width) / 2)),
      width = width,
      height = 1,
      title = title,
      title_pos = "center",
      footer = footer(width),
      footer_pos = "center",
    }
  end

  input = open_input({
    layout = layout,
    on_resize = function(win)
      vim.api.nvim_win_set_config(win, layout())
    end,
  })

  local function confirm()
    if input.closed then
      return
    end
    local name = vim.api.nvim_buf_get_lines(input.buf, 0, 1, false)[1] or ""
    input.close()
    if name ~= "" then
      edit(name)
    end
  end

  vim.keymap.set({ "i", "n" }, "<CR>", confirm, { buf = input.buf, nowait = true, silent = true })
  vim.cmd("startinsert!")
  return input
end

local function tokenize(query)
  local tokens = {}
  for s in query:lower():gmatch("%S+") do
    local bytes = {}
    for i = 1, #s do
      bytes[i] = s:byte(i)
    end
    tokens[#tokens + 1] = { text = s, bytes = bytes }
  end
  return tokens
end

local function fuzzy_score(text, tbytes, want_pos)
  local tlen = #tbytes
  local len = #text
  if tlen == 0 then
    return 0, nil
  end
  if tlen > len then
    return nil
  end
  local score, prev, ti = 0, 0, 1
  local positions = want_pos and {} or nil
  for pi = 1, len do
    if text:byte(pi) == tbytes[ti] then
      if prev > 0 then
        local gap = pi - prev - 1
        if gap == 0 then
          score = score + 8
        else
          score = score - (gap > 20 and 20 or gap)
        end
      end
      if pi == 1 or BOUNDARY[text:byte(pi - 1)] then
        score = score + 6
      end
      score = score + 1
      prev = pi
      if positions then
        positions[#positions + 1] = pi
      end
      ti = ti + 1
      if ti > tlen then
        return score, positions
      end
    end
  end
  return nil
end

-- Score for a known contiguous run starting at byte index `start`.
local function run_score(text, start, len)
  local score = 0
  for i = 0, len - 1 do
    local pi = start + i
    if i > 0 then
      score = score + 8
    end
    if pi == 1 or BOUNDARY[text:byte(pi - 1)] then
      score = score + 6
    end
    score = score + 1
  end
  return score
end

local function token_score(lower_path, lower_name, name_off, tok, want_pos)
  local token, tbytes = tok.text, tok.bytes
  local tlen = #tbytes

  local p_start = lower_path:find(token, 1, true)
  local p_score, p_pos
  if p_start then
    p_score = run_score(lower_path, p_start, tlen)
    if want_pos then
      p_pos = {}
      for i = 0, tlen - 1 do
        p_pos[#p_pos + 1] = p_start + i
      end
    end
  else
    p_score, p_pos = fuzzy_score(lower_path, tbytes, want_pos)
  end

  local n_start = lower_name:find(token, 1, true)
  local n_score, n_pos
  if n_start then
    n_score = run_score(lower_name, n_start, tlen)
    if want_pos then
      n_pos = {}
      local base = name_off + n_start - 1
      for i = 0, tlen - 1 do
        n_pos[#n_pos + 1] = base + i
      end
    end
  else
    n_score, n_pos = fuzzy_score(lower_name, tbytes, want_pos)
    if n_pos then
      local shift = name_off - 1
      for i = 1, #n_pos do
        n_pos[i] = n_pos[i] + shift
      end
    end
  end

  if not p_score and not n_score then
    return nil
  end
  local score = p_score or 0
  local positions = p_pos
  if n_score and n_score + 30 > score then
    score = n_score + 30
    positions = n_pos
  end
  if p_start then
    score = score + 20
    if n_start then
      score = score + 30
    end
  end
  return score, positions
end

local function score_match(lower_path, lower_name, name_off, tokens)
  if #tokens == 0 then
    return 0
  end
  local total = 0
  for i = 1, #tokens do
    local score = token_score(lower_path, lower_name, name_off, tokens[i], false)
    if not score then
      return nil
    end
    total = total + score
  end
  return total - #lower_name * 0.2 - #lower_path * 0.01
end

-- Positions in `lower_path` for highlighting; skips tokens truncated out of view.
local function collect_positions(lower_path, lower_name, name_off, tokens)
  local out = {}
  for i = 1, #tokens do
    local _, pos = token_score(lower_path, lower_name, name_off, tokens[i], true)
    if pos then
      for j = 1, #pos do
        out[#out + 1] = pos[j]
      end
    end
  end
  return out
end

function M.pick(files, title, on_choice, opts)
  opts = opts or {}
  close_active()
  local external = type(opts.on_query) == "function"
  local truncate_item = opts.truncate == "head" and truncate_head or truncate_tail
  local empty_label_override = nil
  if #files == 0 and not opts.loading and not external then
    vim.notify("No files found", vim.log.levels.INFO)
    return nil
  end

  local list_buf = vim.api.nvim_create_buf(false, true)
  vim.bo[list_buf].bufhidden = "wipe"
  vim.bo[list_buf].modifiable = false

  local all_files = files
  local last_files_ref = nil
  local lower_files, lower_names, name_offsets = {}, {}, {}
  local cached_count = 0

  local filtered, filtered_indices, filtered_packed = {}, {}, {}
  local scored_count = 0 -- leading prefix of all_files already incorporated into filtered
  local last_query = nil
  local last_token_texts = {}
  local tokens = {}
  local filtered_file_count = 0

  local first_row = 1
  local rendered_first_row = nil
  local loading = opts.loading and true or false
  local debounce_gen, filter_pending = 0, false
  local last_count_text = nil

  local active_query = ""
  local list_win, prompt = nil, nil

  local function sync_caches(list)
    if external then
      all_files = list
      last_files_ref = list
      cached_count = #list
      return true
    end
    local reset = list ~= last_files_ref or #list < cached_count
    if reset then
      lower_files, lower_names, name_offsets = {}, {}, {}
      cached_count = 0
      last_files_ref = list
    end
    all_files = list
    for i = cached_count + 1, #all_files do
      local path = all_files[i]
      local slash = path:match("^.*()/")
      local name = slash and path:sub(slash + 1) or path
      lower_files[i] = path:lower()
      lower_names[i] = name:lower()
      name_offsets[i] = slash and slash + 1 or 1
    end
    cached_count = #all_files
    return reset
  end

  sync_caches(all_files)

  local function current_index()
    if #filtered == 0 or not list_win or not vim.api.nvim_win_is_valid(list_win) then
      return nil
    end
    local row = vim.api.nvim_win_get_cursor(list_win)[1]
    local idx = first_row + row - 1
    if idx < 1 or idx > #filtered then
      return nil
    end
    return idx
  end

  local function footer(width)
    return key_footer(width, {
      { "C-n/p", "DotfilesDashboardKey" },
      { " move  ", "DotfilesDashboardPickerFooter" },
      { "Enter", "DotfilesDashboardKey" },
      { " open  ", "DotfilesDashboardPickerFooter" },
      { "Esc", "DotfilesDashboardKey" },
      { " close", "DotfilesDashboardPickerFooter" },
    }, {
      { "C-n/p", "DotfilesDashboardKey" },
      { "  ", "DotfilesDashboardPickerFooter" },
      { "Enter", "DotfilesDashboardKey" },
      { "  ", "DotfilesDashboardPickerFooter" },
      { "Esc", "DotfilesDashboardKey" },
    })
  end

  local function count_title(width)
    if vim.o.lines < 6 then
      return ""
    end
    local text = external
      and (" %d%s "):format(#filtered, loading and "…" or "")
      or (" %d/%d%s "):format(#filtered, #all_files, loading and "…" or "")
    if vim.fn.strdisplaywidth(text) > width then
      return ""
    end
    return { { text, "DotfilesDashboardPickerCount" } }
  end

  -- Divider border shared with the list window; prompt zindex covers the list's top border.
  local PROMPT_DIVIDER_BORDER = { "╭", "─", "╮", "│", "┤", "─", "├", "│" }

  local function layout()
    local width = math.max(1, math.min(100, math.floor(vim.o.columns * 0.65), vim.o.columns - 4))
    local bordered = vim.o.lines >= 6
    local height = bordered and math.min(PICKER_HEIGHT, math.max(1, vim.o.lines - 10))
      or math.min(PICKER_HEIGHT, math.max(1, vim.o.lines - 2))
    local total_height = height + (bordered and 4 or 1)
    local top = math.max(0, math.floor((vim.o.lines - total_height) / 2))
    local left = math.max(0, math.floor((vim.o.columns - width) / 2))
    return {
      relative = "editor",
      row = top,
      col = left,
      width = width,
      height = 1,
      border = bordered and PROMPT_DIVIDER_BORDER or "none",
      title = bordered and adaptive_title(title, width) or "",
      title_pos = "center",
      footer = bordered and count_title(width) or "",
      footer_pos = "center",
      zindex = 61,
    }, {
      relative = "editor",
      row = top + (bordered and 2 or 1),
      col = left,
      width = width,
      height = height,
      border = bordered and "rounded" or "none",
      footer = bordered and footer(width) or "",
      footer_pos = "center",
      zindex = 60,
    }
  end

  local function refresh_lines()
    if not list_win or not vim.api.nvim_win_is_valid(list_win) then
      return
    end
    local width = vim.api.nvim_win_get_width(list_win)
    local height = math.max(1, vim.api.nvim_win_get_height(list_win))
    local path_col = 3 -- aligns with the 3-cell " ❯ " prompt marker
    local path_width = math.max(1, width - path_col - 1)
    local lines, marks = {}, {}
    local last_visible = math.min(#filtered, first_row + height - 1)

    for idx = first_row, last_visible do
      local item = filtered[idx]
      local row = #lines
      if opts.render_item then
        local rendered = opts.render_item(item, math.max(1, width - 1))
        lines[#lines + 1] = rendered.line
        for _, m in ipairs(rendered.marks or {}) do
          marks[#marks + 1] = { row = row, col = m.col, stop = m.stop, hl = m.hl }
        end
      else
        local display = truncate_item(display_path(item), path_width)
        lines[#lines + 1] = string.rep(" ", path_col) .. display .. " "
        local slash = display:match("^.*()/")
        if slash then
          marks[#marks + 1] = {
            row = row,
            col = path_col,
            stop = path_col + slash,
            hl = "DotfilesDashboardPickerDirectory",
          }
          if slash < #display then
            marks[#marks + 1] = {
              row = row,
              col = path_col + slash,
              stop = path_col + #display,
              hl = "DotfilesDashboardPickerPath",
            }
          end
        else
          marks[#marks + 1] = {
            row = row,
            col = path_col,
            stop = path_col + #display,
            hl = "DotfilesDashboardPickerPath",
          }
        end

        if #tokens > 0 then
          local disp_lower = display:lower()
          local disp_slash = disp_lower:match("^.*()/")
          local disp_name = disp_slash and disp_lower:sub(disp_slash + 1) or disp_lower
          local disp_off = disp_slash and disp_slash + 1 or 1
          local positions = collect_positions(disp_lower, disp_name, disp_off, tokens)
          if #positions > 0 then
            table.sort(positions)
            local first, last = nil, nil
            for i = 1, #positions + 1 do
              local pos = positions[i]
              if pos and (last == nil or pos <= last + 1) then
                if first == nil then
                  first = pos
                end
                last = pos
              else
                -- Keep UTF-8 codepoint boundaries intact.
                while display:byte(first) and display:byte(first) >= 0x80 and display:byte(first) < 0xC0 do
                  first = first - 1
                end
                while true do
                  local next_b = display:byte(last + 1)
                  if next_b and next_b >= 0x80 and next_b < 0xC0 then
                    last = last + 1
                  else
                    break
                  end
                end
                marks[#marks + 1] = {
                  row = row,
                  col = path_col + first - 1,
                  stop = path_col + last,
                  hl = "DotfilesDashboardPickerMatch",
                }
                first, last = pos, pos
              end
            end
          end
        end
      end
    end

    if #filtered == 0 then
      local label = empty_label_override
      if not label then
        if loading and #all_files == 0 then
          label = external and "Searching…" or "Searching files…"
        elseif #all_files == 0 and (last_query or ""):match("^%s*$") and opts.idle_label then
          label = opts.idle_label
        else
          label = opts.empty_label or "No matching files"
        end
      end
      local message = truncate_head(label, math.max(1, width - path_col - 1))
      lines = { string.rep(" ", path_col) .. message .. " " }
      marks = { { row = 0, col = path_col, stop = path_col + #message, hl = "DotfilesDashboardSubtitle" } }
    end

    vim.bo[list_buf].modifiable = true
    vim.api.nvim_buf_set_lines(list_buf, 0, -1, false, lines)
    vim.bo[list_buf].modifiable = false
    vim.api.nvim_buf_clear_namespace(list_buf, ns, 0, -1)
    for _, mark in ipairs(marks) do
      vim.api.nvim_buf_set_extmark(list_buf, ns, mark.row, mark.col, {
        end_col = mark.stop,
        hl_group = mark.hl,
      })
    end
    rendered_first_row = first_row
  end

  local function update_title()
    if not prompt or not prompt.win or not vim.api.nvim_win_is_valid(prompt.win) then
      return
    end
    local width = vim.api.nvim_win_get_width(prompt.win)
    local title_cfg = count_title(width)
    local key = type(title_cfg) == "table" and title_cfg[1] and title_cfg[1][1] or ""
    if key ~= last_count_text then
      vim.api.nvim_win_set_config(prompt.win, { footer = title_cfg, footer_pos = "center" })
      last_count_text = key
    end
  end

  local function set_selection(selected, force_lines)
    if not list_win or not vim.api.nvim_win_is_valid(list_win) then
      return
    end
    local height = math.max(1, vim.api.nvim_win_get_height(list_win))
    if #filtered == 0 then
      first_row = 1
      selected = 1
    else
      selected = math.max(1, math.min(selected, #filtered))
      first_row = math.max(1, math.min(first_row, selected))
      first_row = math.max(first_row, selected - height + 1)
      first_row = math.min(first_row, math.max(1, #filtered - height + 1))
    end
    if force_lines or first_row ~= rendered_first_row then
      refresh_lines()
    end
    vim.wo[list_win].cursorline = #filtered > 0
    vim.api.nvim_win_set_cursor(list_win, { #filtered > 0 and (selected - first_row + 1) or 1, 0 })
    update_title()
  end

  local apply_internal_filter

  local function apply_filter(reset_selection, can_append)
    if prompt.closed or not list_win or not vim.api.nvim_win_is_valid(list_win) then
      return
    end
    local query = table.concat(vim.api.nvim_buf_get_lines(prompt.buf, 0, -1, false), " ")
    local query_changed = query ~= last_query
    local prev_idx = current_index() or 1
    local prev_path = filtered[prev_idx]
    local prev_orig = not external and filtered_indices[prev_idx] or nil

    if external then
      local new_filtered = {}
      for i = 1, #all_files do
        new_filtered[i] = all_files[i]
      end
      filtered, tokens = new_filtered, {}
      last_query = query
    else
      apply_internal_filter(query, can_append and not query_changed)
    end

    local selected = 1
    if not reset_selection and not query_changed and #filtered > 0 then
      selected = math.min(prev_idx, #filtered)
      if not external and prev_orig then
        for i = 1, #filtered_indices do
          if filtered_indices[i] == prev_orig then
            selected = i
            break
          end
        end
      elseif prev_path then
        for i = 1, #filtered do
          if filtered[i] == prev_path then
            selected = i
            break
          end
        end
      end
    end
    if reset_selection or query_changed then
      first_row = 1
    end
    set_selection(selected, true)
  end

  apply_internal_filter = function(query, allow_append)
    if allow_append and last_query ~= nil and scored_count <= cached_count then
      -- Same query and append-only input: score only the new tail and merge sorted lists.
      local tail_packed = {}
      local m = 0
      for i = scored_count + 1, cached_count do
        local score = score_match(lower_files[i], lower_names[i], name_offsets[i], tokens)
        if score then
          m = m + 1
          local centi = math.floor(score * 100 + 0.5) + SCORE_OFFSET
          tail_packed[m] = -(centi * INDEX_BASE + (INDEX_BASE - i))
        end
      end
      table.sort(tail_packed)

      local merged_packed, new_filtered, new_indices = {}, {}, {}
      local i1, i2, out = 1, 1, 0
      local n1, n2 = #filtered_packed, #tail_packed
      while i1 <= n1 and i2 <= n2 do
        out = out + 1
        local kp, kt = filtered_packed[i1], tail_packed[i2]
        if kp <= kt then
          merged_packed[out], new_filtered[out], new_indices[out] = kp, filtered[i1], filtered_indices[i1]
          i1 = i1 + 1
        else
          local idx = INDEX_BASE - ((-kt) % INDEX_BASE)
          merged_packed[out], new_filtered[out], new_indices[out] = kt, all_files[idx], idx
          i2 = i2 + 1
        end
      end
      while i1 <= n1 do
        out = out + 1
        merged_packed[out], new_filtered[out], new_indices[out] =
          filtered_packed[i1], filtered[i1], filtered_indices[i1]
        i1 = i1 + 1
      end
      while i2 <= n2 do
        out = out + 1
        local kt = tail_packed[i2]
        local idx = INDEX_BASE - ((-kt) % INDEX_BASE)
        merged_packed[out], new_filtered[out], new_indices[out] = kt, all_files[idx], idx
        i2 = i2 + 1
      end

      filtered, filtered_indices, filtered_packed = new_filtered, new_indices, merged_packed
      scored_count = cached_count
      filtered_file_count = cached_count
      return
    end

    local new_tokens = tokenize(query)
    local can_narrow = cached_count == filtered_file_count
    if can_narrow then
      for i = 1, #last_token_texts do
        local nt = new_tokens[i]
        local ot = last_token_texts[i]
        if not nt or nt.text:sub(1, #ot) ~= ot then
          can_narrow = false
          break
        end
      end
    end

    local packed = {}
    local n = 0
    local function consider(i)
      local score = score_match(lower_files[i], lower_names[i], name_offsets[i], new_tokens)
      if score then
        n = n + 1
        local centi = math.floor(score * 100 + 0.5) + SCORE_OFFSET
        packed[n] = -(centi * INDEX_BASE + (INDEX_BASE - i))
      end
    end

    if can_narrow and #filtered_indices > 0 and #filtered_indices < cached_count then
      for k = 1, #filtered_indices do
        consider(filtered_indices[k])
      end
    else
      for i = 1, #all_files do
        consider(i)
      end
    end

    table.sort(packed)
    local new_filtered, new_indices = {}, {}
    for i = 1, #packed do
      local key = -packed[i]
      local idx = INDEX_BASE - (key % INDEX_BASE)
      new_filtered[i] = all_files[idx]
      new_indices[i] = idx
    end

    filtered, filtered_indices, filtered_packed = new_filtered, new_indices, packed
    scored_count = cached_count
    tokens = new_tokens
    last_query = query
    last_token_texts = {}
    for i = 1, #tokens do
      last_token_texts[i] = tokens[i].text
    end
    filtered_file_count = cached_count
  end

  local function cancel_debounce()
    debounce_gen = debounce_gen + 1
    filter_pending = false
  end

  local function prompt_query()
    return table.concat(vim.api.nvim_buf_get_lines(prompt.buf, 0, -1, false), " ")
  end

  local function dispatch_external_query(query)
    cancel_debounce()
    active_query = query
    -- Clear superseded results before starting the new external search.
    loading = true
    empty_label_override = nil
    sync_caches({})
    apply_filter(true)
    opts.on_query(query)
  end

  local function flush_filter()
    if external then
      local query = prompt_query()
      if filter_pending or query ~= active_query then
        dispatch_external_query(query)
      end
    elseif filter_pending then
      cancel_debounce()
      apply_filter(true)
    end
  end

  local function schedule_filter()
    filter_pending = true
    debounce_gen = debounce_gen + 1
    local gen = debounce_gen
    vim.defer_fn(function()
      if gen ~= debounce_gen then
        return
      end
      if prompt.closed then
        return
      end
      if external then
        dispatch_external_query(prompt_query())
      else
        filter_pending = false
        apply_filter(true)
      end
    end, external and 50 or DEBOUNCE_MS)
  end

  local function choose()
    -- In external mode a pending query is flushed (clearing stale rows) rather than
    -- cancelling it; confirmation only proceeds if fresh results are already present.
    flush_filter()
    if prompt.closed or not vim.api.nvim_win_is_valid(list_win) then
      return
    end
    local idx = current_index()
    local choice = idx and filtered[idx] or nil
    if not choice then
      return
    end
    prompt.close()
    on_choice(choice)
  end

  local function move(delta)
    flush_filter()
    if #filtered == 0 then
      return
    end
    local cur = current_index() or 1
    local target = (cur - 1 + delta) % #filtered + 1
    set_selection(target)
  end

  local function select_first_or_last(target)
    flush_filter()
    set_selection(target)
  end

  local function focus_input()
    if prompt.win and vim.api.nvim_win_is_valid(prompt.win) then
      vim.api.nvim_set_current_win(prompt.win)
      vim.cmd("startinsert!")
    end
  end

  prompt = open_input({
    layout = function() return (layout()) end,
    on_resize = function(win)
      if not list_win or not vim.api.nvim_win_is_valid(list_win) then
        return
      end
      local input_config, list_config = layout()
      vim.api.nvim_win_set_config(win, input_config)
      vim.api.nvim_win_set_config(list_win, list_config)
      local cur = current_index() or 1
      last_count_text = nil
      set_selection(cur, true)
    end,
    on_close = opts.on_close,
  })

  local _, list_config = layout()
  list_config.style = "minimal"
  list_win = vim.api.nvim_open_win(list_buf, false, list_config)
  prompt.extra_win = list_win
  vim.wo[list_win].winhighlight = PICKER_WINHIGHLIGHT
  vim.wo[list_win].cursorline = true
  vim.wo[list_win].fillchars = "eob: "
  vim.wo[list_win].wrap = false

  function prompt.close_extra()
    if list_win and vim.api.nvim_win_is_valid(list_win) then
      vim.api.nvim_win_close(list_win, true)
    end
  end

  vim.api.nvim_create_autocmd("WinClosed", {
    group = prompt.group,
    pattern = tostring(list_win),
    once = true,
    callback = prompt.close,
  })

  local input_opts = { buf = prompt.buf, nowait = true, silent = true }
  for _, mode in ipairs({ "i", "n" }) do
    vim.keymap.set(mode, "<CR>", choose, input_opts)
    vim.keymap.set(mode, "<C-n>", function() move(1) end, input_opts)
    vim.keymap.set(mode, "<C-p>", function() move(-1) end, input_opts)
    vim.keymap.set(mode, "<Down>", function() move(1) end, input_opts)
    vim.keymap.set(mode, "<Up>", function() move(-1) end, input_opts)
  end
  local list_opts = { buf = list_buf, nowait = true, silent = true }
  vim.keymap.set("n", "<CR>", choose, list_opts)
  vim.keymap.set("n", "<Esc>", prompt.close, list_opts)
  vim.keymap.set("n", "<C-c>", prompt.close, list_opts)
  vim.keymap.set("n", "q", prompt.close, list_opts)
  vim.keymap.set("n", "/", focus_input, list_opts)
  vim.keymap.set("n", "i", focus_input, list_opts)
  vim.keymap.set("n", "<C-n>", function() move(1) end, list_opts)
  vim.keymap.set("n", "<C-p>", function() move(-1) end, list_opts)
  vim.keymap.set("n", "<Down>", function() move(1) end, list_opts)
  vim.keymap.set("n", "<Up>", function() move(-1) end, list_opts)
  vim.keymap.set("n", "j", function() move(1) end, list_opts)
  vim.keymap.set("n", "k", function() move(-1) end, list_opts)
  vim.keymap.set("n", "gg", function() select_first_or_last(1) end, list_opts)
  vim.keymap.set("n", "G", function() select_first_or_last(#filtered) end, list_opts)
  vim.keymap.set("n", "<ScrollWheelUp>", function() move(-3) end, list_opts)
  vim.keymap.set("n", "<ScrollWheelDown>", function() move(3) end, list_opts)

  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = prompt.group,
    buf = prompt.buf,
    callback = schedule_filter,
  })

  prompt.set_files = function(new_files, done, empty_override)
    if prompt.closed then
      return
    end
    if external then
      -- Superseded in-flight batches must not cancel or overwrite a pending input query.
      if filter_pending then
        return
      end
    else
      cancel_debounce()
    end
    loading = not done
    empty_label_override = empty_override
    local reset = sync_caches(new_files)
    apply_filter(false, not reset)
  end

  apply_filter(true)
  vim.cmd("startinsert!")
  return prompt
end

return M
