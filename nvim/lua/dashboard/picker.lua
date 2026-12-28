-- Floating UI components for the start page: single-line prompt and filtered file picker.
local M = {}

local ns = vim.api.nvim_create_namespace("dotfiles.dashboard.picker")

local PICKER_HEIGHT = 15

local function edit(path)
  vim.cmd.edit(vim.fn.fnameescape(path))
end

-- Keep the informative tail when a label does not fit.
local function truncate_tail(text, width)
  if vim.fn.strdisplaywidth(text) <= width then
    return text
  end
  if width <= 1 then
    return "…"
  end
  local max_width = width - 1
  local chars = vim.fn.strchars(text)
  local lo, hi = 0, chars
  while lo < hi do
    local mid = math.floor((lo + hi) / 2)
    if vim.fn.strdisplaywidth(vim.fn.strcharpart(text, mid)) <= max_width then
      hi = mid
    else
      lo = mid + 1
    end
  end
  return "…" .. vim.fn.strcharpart(text, lo)
end

local function truncate_head(text, width)
  if width <= 0 then
    return ""
  end
  if vim.fn.strdisplaywidth(text) <= width then
    return text
  end
  local count = math.max(0, vim.fn.strchars(text) - 1)
  while count > 0 and vim.fn.strdisplaywidth(vim.fn.strcharpart(text, 0, count)) > width - 1 do
    count = count - 1
  end
  return vim.fn.strcharpart(text, 0, count) .. "…"
end

local function display_path(path)
  local text = vim.fn.fnamemodify(path, ":~")
  return text:gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t"):gsub("%c", "?")
end

M.truncate_tail = truncate_tail
M.truncate_head = truncate_head
M.display_path = display_path

local function chunks_width(chunks)
  local width = 0
  for _, chunk in ipairs(chunks) do
    width = width + vim.fn.strdisplaywidth(chunk[1])
  end
  return width
end

local function adaptive_title(icon, label, width)
  local title = " " .. icon .. " " .. label .. " "
  if vim.fn.strdisplaywidth(title) <= width then
    return title
  end
  title = " " .. label .. " "
  return vim.fn.strdisplaywidth(title) <= width and title or ""
end

local function key_footer(width, full, compact)
  local chunks = width >= chunks_width(full) and full or compact
  if width >= chunks_width(chunks) then
    return chunks
  end
  if width >= 5 then
    return {
      { "⏎", "DotfilesDashboardKey" },
      { " ", "DotfilesDashboardPickerFooter" },
      { "Esc", "DotfilesDashboardKey" },
    }
  end
  return { { "⏎", "DotfilesDashboardKey" } }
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
    virt_text = { { "❯ ", "DotfilesDashboardKey" } },
    virt_text_pos = "inline",
    right_gravity = false, -- keep the prompt before text inserted at column zero
  })
end

-- Shared centered floating input window with lifecycle cleanup and common close keys.
-- opts: layout() -> win config, on_resize(win)
local function open_input(opts)
  local parent = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_create_buf(false, true)
  local group = vim.api.nvim_create_augroup("dotfiles.dashboard.prompt." .. buf, { clear = true })
  local handle = { buf = buf, win = nil, group = group, closed = false }

  function handle.close_extra() end

  function handle.close()
    if handle.closed then
      return
    end
    handle.closed = true
    vim.cmd.stopinsert()
    vim.api.nvim_del_augroup_by_id(group)
    handle.close_extra()
    if handle.win and vim.api.nvim_win_is_valid(handle.win) then
      vim.api.nvim_win_close(handle.win, true)
    end
    if vim.api.nvim_win_is_valid(parent) then
      vim.api.nvim_set_current_win(parent)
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
    local title = adaptive_title("󰈅", "New file", width)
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
end

local FILE_ICONS = {
  c = "", cpp = "", css = "", fish = "", go = "", h = "",
  html = "", js = "", json = "", jsonc = "", lua = "", md = "󰂺",
  nu = "", py = "", rs = "", sh = "", toml = "", ts = "",
  tsx = "", xml = "󰗀", yaml = "", yml = "",
}

local CODE_EXTENSIONS = {
  c = true, cpp = true, fish = true, go = true, h = true, js = true,
  lua = true, nu = true, py = true, rs = true, sh = true, ts = true, tsx = true,
}
local MARKUP_EXTENSIONS = { css = true, html = true, md = true, xml = true }
local CONFIG_EXTENSIONS = { json = true, jsonc = true, toml = true, yaml = true, yml = true }

local function file_icon(path)
  local extension = path:match("%.([^.]+)$")
  extension = extension and extension:lower() or ""
  local icon = FILE_ICONS[extension] or "󰈔"
  local highlight = CODE_EXTENSIONS[extension] and "DotfilesDashboardPickerIconCode"
    or (MARKUP_EXTENSIONS[extension] and "DotfilesDashboardPickerIconMarkup")
    or (CONFIG_EXTENSIONS[extension] and "DotfilesDashboardPickerIconConfig")
    or "DotfilesDashboardPickerIcon"
  return icon, highlight
end

local function matches_filter(lower_path, tokens)
  for _, token in ipairs(tokens) do
    if not lower_path:find(token, 1, true) then
      return false
    end
  end
  return true
end

function M.pick(files, title, on_choice)
  if #files == 0 then
    vim.notify("No files found", vim.log.levels.INFO)
    return
  end

  local list_buf = vim.api.nvim_create_buf(false, true)
  vim.bo[list_buf].bufhidden = "wipe"
  local filtered = {}
  local lower_files = {}
  for i, path in ipairs(files) do
    lower_files[i] = path:lower()
  end
  local list_win, prompt = nil, nil
  local displayed_count = #files
  local first_row, last_query = 1, nil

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
    local text = (" %d/%d "):format(displayed_count, #files)
    if vim.fn.strdisplaywidth(text) > width then
      return ""
    end
    return { { text, "DotfilesDashboardPickerCount" } }
  end

  local function layout()
    local width = math.max(1, math.min(100, math.floor(vim.o.columns * 0.65), vim.o.columns - 4))
    local bordered = vim.o.lines >= 6
    local height = bordered and math.min(PICKER_HEIGHT, math.max(1, vim.o.lines - 10))
      or math.min(PICKER_HEIGHT, math.max(1, vim.o.lines - 2))
    local total_height = height + (bordered and 5 or 1)
    local top = math.max(0, math.floor((vim.o.lines - total_height) / 2))
    local left = math.max(0, math.floor((vim.o.columns - width) / 2))
    local border = bordered and "rounded" or "none"
    return {
      relative = "editor",
      row = top,
      col = left,
      width = width,
      height = 1,
      border = border,
      title = bordered and adaptive_title("󰍉", title, width) or "",
      title_pos = "center",
      zindex = 61,
    }, {
      relative = "editor",
      row = top + (bordered and 3 or 1),
      col = left,
      width = width,
      height = height,
      border = border,
      title = bordered and count_title(width) or "",
      title_pos = "center",
      footer = bordered and footer(width) or "",
      footer_pos = "center",
      zindex = 60,
    }
  end

  local function render(reset_query, target_index)
    if prompt.closed or not vim.api.nvim_win_is_valid(list_win) then
      return
    end
    local query = table.concat(vim.api.nvim_buf_get_lines(prompt.buf, 0, -1, false), " ")
    local query_changed = query ~= last_query
    if query_changed then
      local tokens = {}
      for token in query:lower():gmatch("%S+") do
        tokens[#tokens + 1] = token
      end
      filtered = {}
      for i, lower_path in ipairs(lower_files) do
        if matches_filter(lower_path, tokens) then
          filtered[#filtered + 1] = files[i]
        end
      end
      last_query = query
    end
    displayed_count = #filtered

    local height = math.max(1, vim.api.nvim_win_get_height(list_win))
    local selected
    if reset_query or query_changed then
      selected = 1
      first_row = 1
    elseif target_index then
      selected = target_index
    else
      selected = first_row + vim.api.nvim_win_get_cursor(list_win)[1] - 1
    end
    if #filtered == 0 then
      first_row = 1
    else
      selected = math.max(1, math.min(selected, #filtered))
      first_row = math.max(1, math.min(first_row, selected))
      first_row = math.max(first_row, selected - height + 1)
      first_row = math.min(first_row, math.max(1, #filtered - height + 1))
    end

    local width = vim.api.nvim_win_get_config(list_win).width
    local lines, marks = {}, {}
    local last_visible = math.min(#filtered, first_row + height - 1)
    for idx = first_row, last_visible do
      local path = filtered[idx]
      local row = #lines
      local icon, icon_highlight = file_icon(path)
      local path_width = math.max(1, width - vim.fn.strdisplaywidth(icon) - 3)
      local display = truncate_tail(display_path(path), path_width)
      lines[#lines + 1] = " " .. icon .. " " .. display .. " "
      local path_col = #icon + 2
      marks[#marks + 1] = { row = row, col = 1, stop = #icon + 1, hl = icon_highlight }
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
    end
    if #filtered == 0 then
      local message = truncate_head("No matching files", math.max(1, width - 2))
      lines = { " " .. message .. " " }
      marks = { { row = 0, col = 1, stop = 1 + #message, hl = "DotfilesDashboardSubtitle" } }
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

    vim.api.nvim_win_set_config(list_win, {
      title = count_title(width),
      title_pos = "center",
    })
    vim.wo[list_win].cursorline = #filtered > 0
    local row = #filtered > 0 and (selected - first_row + 1) or 1
    vim.api.nvim_win_set_cursor(list_win, { row, 0 })
  end

  local function current_index()
    return first_row + vim.api.nvim_win_get_cursor(list_win)[1] - 1
  end
  local function choose()
    if prompt.closed or not vim.api.nvim_win_is_valid(list_win) then
      return
    end
    local choice = filtered[current_index()]
    if not choice then
      return
    end
    prompt.close()
    on_choice(choice)
  end
  local function move(delta)
    if #filtered == 0 then
      return
    end
    local idx = (current_index() - 1 + delta) % #filtered + 1
    render(false, idx)
  end
  local function focus_input()
    vim.api.nvim_set_current_win(prompt.win)
    vim.cmd("startinsert!")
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
      render(false)
    end,
  })

  local _, list_config = layout()
  list_config.style = "minimal"
  list_win = vim.api.nvim_open_win(list_buf, false, list_config)
  vim.wo[list_win].winhighlight = PICKER_WINHIGHLIGHT
  vim.wo[list_win].cursorline = true
  vim.wo[list_win].fillchars = "eob: "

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

  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = prompt.group,
    buf = prompt.buf,
    callback = function() render(true) end,
  })
  render(true)
  vim.cmd("startinsert!")
end

return M
