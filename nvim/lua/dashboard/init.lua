-- Dependency-free start page: rendered into the untouched empty buffer on a bare `nvim` launch.
local file_picker = require("picker")
local util = require("util")

local M = {}

local ns = vim.api.nvim_create_namespace("dotfiles.dashboard")

local BLOCK_WIDTH = 36 -- banner width; the rule and menu are laid out to match

local banner = {
  "███╗   ██╗ ██╗   ██╗ ██╗ ███╗   ███╗",
  "████╗  ██║ ██║   ██║ ██║ ████╗ ████║",
  "██╔██╗ ██║ ██║   ██║ ██║ ██╔████╔██║",
  "██║╚██╗██║ ╚██╗ ██╔╝ ██║ ██║╚██╔╝██║",
  "██║ ╚████║  ╚████╔╝  ██║ ██║ ╚═╝ ██║",
  "╚═╝  ╚═══╝   ╚═══╝   ╚═╝ ╚═╝     ╚═╝",
}

local buf, win

local truncate_tail = util.truncate_tail
local truncate_head = util.truncate_head
local display_path = util.display_path

local function hex_to_rgb(hex)
  return tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
end

local function lerp_hex(from, to, t)
  local r1, g1, b1 = hex_to_rgb(from)
  local r2, g2, b2 = hex_to_rgb(to)
  local function mix(a, b)
    return math.floor(a + (b - a) * t + 0.5)
  end
  return string.format("#%02x%02x%02x", mix(r1, r2), mix(g1, g2), mix(b1, b2))
end

local function palette()
  local ok, palettes = pcall(require, "catppuccin.palettes")
  if ok then
    local ok_pal, pal = pcall(palettes.get_palette)
    if ok_pal and pal then
      return pal
    end
  end
  return {
    base = "#1e1e2e",
    mauve = "#cba6f7",
    blue = "#89b4fa",
    text = "#cdd6f4",
    overlay1 = "#7f849c",
    surface0 = "#313244",
    surface1 = "#45475a",
    peach = "#fab387",
    teal = "#94e2d5",
    lavender = "#b4befe",
    yellow = "#f9e2af",
  }
end

local function setup_highlights()
  local pal = palette()
  for i = 1, #banner do
    vim.api.nvim_set_hl(0, "DotfilesDashboardBanner" .. i, {
      fg = lerp_hex(pal.mauve, pal.blue, (i - 1) / (#banner - 1)),
      bold = true,
    })
  end
  vim.api.nvim_set_hl(0, "DotfilesDashboardSubtitle", { fg = pal.overlay1 })
  vim.api.nvim_set_hl(0, "DotfilesDashboardVersion", { fg = pal.lavender })
  vim.api.nvim_set_hl(0, "DotfilesDashboardRule", { fg = pal.surface1 })
  vim.api.nvim_set_hl(0, "DotfilesDashboardIcon", { fg = pal.peach })
  vim.api.nvim_set_hl(0, "DotfilesDashboardFindIcon", { fg = pal.blue })
  vim.api.nvim_set_hl(0, "DotfilesDashboardRecentIcon", { fg = pal.lavender })
  vim.api.nvim_set_hl(0, "DotfilesDashboardConfigIcon", { fg = pal.teal })
  vim.api.nvim_set_hl(0, "DotfilesDashboardMutedIcon", { fg = pal.overlay1 })
  vim.api.nvim_set_hl(0, "DotfilesDashboardLabel", { fg = pal.text })
  vim.api.nvim_set_hl(0, "DotfilesDashboardKey", { fg = pal.teal, bold = true })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerNormal", { bg = pal.base })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerBorder", { fg = pal.surface1, bg = pal.base })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerTitle", { fg = pal.mauve, bg = pal.base, bold = true })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerFooter", { fg = pal.overlay1, bg = pal.base })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerSelection", { bg = pal.surface0, bold = true })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerIcon", { fg = pal.lavender })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerIconCode", { fg = pal.blue })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerIconMarkup", { fg = pal.peach })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerIconConfig", { fg = pal.yellow })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerDirectory", { fg = pal.overlay1 })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerPath", { fg = pal.text, bold = true })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerCount", { fg = pal.teal, bg = pal.base, bold = true })
end

local function edit(path)
  vim.cmd.edit(vim.fn.fnameescape(path))
end

local menu = {
  { icon = "󰈅", label = "New file", key = "n", action = file_picker.new_file, hl = "DotfilesDashboardIcon" },
  { icon = "󰍉", label = "Find file", key = "f", action = file_picker.find_files, hl = "DotfilesDashboardFindIcon" },
  { icon = "󰋚", label = "Recent files", key = "r", action = file_picker.recent_files, hl = "DotfilesDashboardRecentIcon" },
  { icon = "󰒓", label = "Open config", key = "c", action = function() edit(vim.fn.stdpath("config") .. "/init.lua") end, hl = "DotfilesDashboardConfigIcon" },
  { icon = "󰐥", label = "Quit", key = "q", action = function() vim.cmd.quit() end, hl = "DotfilesDashboardMutedIcon" },
}

local function subtitle(width)
  local version = "v" .. tostring(vim.version())
  local text = version .. " · " .. display_path(vim.fn.getcwd())
  if vim.fn.strdisplaywidth(text) > width then
    return { { truncate_tail(text, width), "DotfilesDashboardSubtitle" } }
  end
  return {
    { version, "DotfilesDashboardVersion" },
    { text:sub(#version + 1), "DotfilesDashboardSubtitle" },
  }
end

local function compact_menu_row(width)
  local spans = {}
  local used = 0
  for i, item in ipairs(menu) do
    local separator = i > 1 and " " or ""
    if used + #separator + vim.fn.strdisplaywidth(item.key) > width then
      break
    end
    spans[#spans + 1] = { separator, "DotfilesDashboardLabel" }
    spans[#spans + 1] = { item.key, "DotfilesDashboardKey" }
    used = used + #separator + vim.fn.strdisplaywidth(item.key)
  end
  return spans
end

local function menu_rows(block_width)
  local rows = {}
  for _, item in ipairs(menu) do
    if block_width >= 10 then
      local indent = block_width >= BLOCK_WIDTH and 4 or (block_width >= 20 and 2 or 0)
      local icon_width = vim.fn.strdisplaywidth(item.icon)
      local label = truncate_head(item.label, block_width - indent - icon_width - 5)
      local used = indent + icon_width + 1 + vim.fn.strdisplaywidth(label)
      local gap = math.max(1, block_width - used - 3)
      rows[#rows + 1] = {
        { string.rep(" ", indent), "DotfilesDashboardLabel" },
        { item.icon, item.hl },
        { " " .. label, "DotfilesDashboardLabel" },
        { string.rep(" ", gap), "DotfilesDashboardLabel" },
        { "[", "DotfilesDashboardRule" },
        { item.key, "DotfilesDashboardKey" },
        { "]", "DotfilesDashboardRule" },
      }
    elseif block_width >= 3 then
      rows[#rows + 1] = {
        { item.icon, item.hl },
        { " ", "DotfilesDashboardLabel" },
        { item.key, "DotfilesDashboardKey" },
      }
    else
      rows[#rows + 1] = { { item.key, "DotfilesDashboardKey" } }
    end
  end
  return rows
end

local function render()
  if not (buf and vim.api.nvim_buf_is_valid(buf)) then
    return
  end
  if not win or not vim.api.nvim_win_is_valid(win) or vim.api.nvim_win_get_buf(win) ~= buf then
    win = nil
    for _, w in ipairs(vim.fn.win_findbuf(buf)) do
      if vim.api.nvim_win_get_config(w).relative == "" then
        win = w
        break
      end
    end
    if not win then
      return
    end
  end

  local width = vim.api.nvim_win_get_width(win)
  local height = vim.api.nvim_win_get_height(win)
  local block_width = math.min(BLOCK_WIDTH, width)
  local rows = {}
  if width >= BLOCK_WIDTH and height >= 15 then
    for i, line in ipairs(banner) do
      rows[#rows + 1] = { { line, "DotfilesDashboardBanner" .. i } }
    end
    rows[#rows + 1] = {}
    rows[#rows + 1] = subtitle(block_width)
    rows[#rows + 1] = { { string.rep("─", BLOCK_WIDTH), "DotfilesDashboardRule" } }
    rows[#rows + 1] = {}
    vim.list_extend(rows, menu_rows(block_width))
  else
    local logo = {
      { "N", "DotfilesDashboardBanner2" },
      { "V", "DotfilesDashboardBanner3" },
      { "I", "DotfilesDashboardBanner4" },
      { "M", "DotfilesDashboardBanner5" },
    }
    rows[#rows + 1] = vim.list_slice(logo, 1, math.min(#logo, block_width))
    if height <= 5 then
      if height == 2 then
        rows[#rows + 1] = compact_menu_row(block_width)
      elseif height == 3 then
        rows[#rows + 1] = subtitle(block_width)
        rows[#rows + 1] = compact_menu_row(block_width)
      elseif height >= 4 then
        rows[#rows + 1] = subtitle(block_width)
        rows[#rows + 1] = { { string.rep("─", block_width), "DotfilesDashboardRule" } }
        if height == 5 then
          rows[#rows + 1] = {}
        end
        rows[#rows + 1] = compact_menu_row(block_width)
      end
    else
      if height >= 7 then
        rows[#rows + 1] = subtitle(block_width)
      end
      if height >= 9 then
        rows[#rows + 1] = { { string.rep("─", block_width), "DotfilesDashboardRule" } }
      end
      if height >= 10 then
        rows[#rows + 1] = {}
      end
      vim.list_extend(rows, menu_rows(block_width))
    end
  end

  local top = math.max(0, math.floor((height - #rows) / 2))

  local lines, marks = {}, {}
  for _ = 1, top do
    lines[#lines + 1] = ""
  end
  for i, spans in ipairs(rows) do
    local row_width = 0
    for _, span in ipairs(spans) do
      row_width = row_width + vim.fn.strdisplaywidth(span[1])
    end
    local line, col = "", 0
    if row_width > 0 then
      local indent = math.max(0, math.floor((width - row_width) / 2))
      line, col = string.rep(" ", indent), indent
      for _, span in ipairs(spans) do
        local text, hl = span[1], span[2]
        if hl and text ~= "" then
          marks[#marks + 1] = { row = top + i - 1, start = col, stop = col + #text, hl = hl }
        end
        line = line .. text
        col = col + #text
      end
    end
    lines[#lines + 1] = line
  end
  for _ = #lines + 1, height do
    lines[#lines + 1] = ""
  end

  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, mark in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(buf, ns, mark.row, mark.start, {
      end_col = mark.stop,
      hl_group = mark.hl,
      priority = 200,
    })
  end

  pcall(vim.api.nvim_win_set_cursor, win, { math.min(top + 1, #lines), 0 })
end

local WINDOW_OPTS = { "number", "relativenumber", "signcolumn", "foldcolumn", "wrap", "list", "spell", "cursorline", "fillchars" }
local DASH_WO = {
  number = false,
  relativenumber = false,
  signcolumn = "no",
  foldcolumn = "0",
  wrap = false,
  list = false,
  spell = false,
  cursorline = false,
  fillchars = "eob: ",
}
local dash_wins, normal_wo = {}, nil

local function read_wo(target_win)
  local snapshot = {}
  for _, name in ipairs(WINDOW_OPTS) do
    snapshot[name] = vim.wo[target_win][name]
  end
  return snapshot
end

local function apply_wo(target_win, snapshot)
  if not target_win or not vim.api.nvim_win_is_valid(target_win) then
    return
  end
  if vim.api.nvim_win_get_config(target_win).relative ~= "" then
    return
  end
  for name, value in pairs(snapshot) do
    vim.wo[target_win][name] = value
  end
end

local function set_dash_wo(target_win)
  dash_wins[target_win] = true
  apply_wo(target_win, DASH_WO)
end

local function restore_window_opts(target_win)
  local wins = target_win and { target_win } or vim.tbl_keys(dash_wins)
  for _, w in ipairs(wins) do
    apply_wo(w, normal_wo)
    dash_wins[w] = nil
  end
end

local function setup_keymaps()
  for _, item in ipairs(menu) do
    vim.keymap.set("n", item.key, item.action, { buf = buf, nowait = true, desc = item.label })
  end
end

local function is_startup_page()
  if vim.g.dotfiles_dashboard_skip == 1 then
    return false
  end
  if vim.fn.argc() > 0 or vim.v.this_session ~= "" then
    return false
  end
  for _, arg in ipairs(vim.v.argv) do
    if arg == "-" or arg == "-c" or arg == "--cmd" or arg:sub(1, 1) == "+" then
      return false
    end
  end
  local current = vim.api.nvim_get_current_buf()
  return vim.api.nvim_buf_get_name(current) == ""
    and vim.bo[current].buftype == ""
    and not vim.bo[current].modified
    and vim.fn.line2byte("$") == -1
end

local function attach()
  buf = vim.api.nvim_get_current_buf()
  win = vim.api.nvim_get_current_win()

  vim.bo[buf].swapfile = false
  vim.bo[buf].undolevels = -1
  vim.bo[buf].buflisted = false
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"

  dash_wins = {}
  set_dash_wo(win)

  setup_keymaps()
  render()

  local group = vim.api.nvim_create_augroup("dotfiles.dashboard", { clear = true })
  -- Apply global window defaults to normal buffers and fixed dashboard options to the start page.
  vim.api.nvim_create_autocmd("WinNew", {
    group = group,
    callback = function(args)
      if args.buf == buf then
        set_dash_wo(args.win)
      elseif vim.wo[args.win].fillchars == "eob: " then
        -- Splits from a dashboard window inherit its local window options.
        restore_window_opts(args.win)
      end
    end,
  })
  vim.api.nvim_create_autocmd("BufWinEnter", {
    group = group,
    callback = function(args)
      if args.buf == buf then
        set_dash_wo(args.win)
      elseif dash_wins[args.win] then
        restore_window_opts(args.win)
      end
    end,
  })
  vim.api.nvim_create_autocmd({ "BufLeave", "BufWipeout" }, {
    group = group,
    buf = buf,
    callback = file_picker.cancel_search,
  })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = group,
    callback = function(args)
      dash_wins[tonumber(args.match)] = nil
    end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    buf = buf,
    callback = function()
      -- Keep BufWinEnter alive until the replacement buffer has restored window options.
      vim.schedule(function()
        for w in pairs(dash_wins) do
          if vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_buf(w) == buf then
            restore_window_opts(w)
          else
            dash_wins[w] = nil
          end
        end
        pcall(vim.api.nvim_del_augroup_by_id, group)
      end)
    end,
  })
  vim.api.nvim_create_autocmd({ "VimResized", "WinResized" }, { group = group, callback = render })
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = function()
      setup_highlights()
      render()
    end,
  })
end

function M.setup()
  normal_wo = read_wo(vim.api.nvim_get_current_win())
  setup_highlights()
  vim.api.nvim_create_autocmd("VimEnter", {
    group = vim.api.nvim_create_augroup("dotfiles.dashboard.enter", { clear = true }),
    callback = function()
      if is_startup_page() then
        attach()
      end
    end,
  })
end

return M
