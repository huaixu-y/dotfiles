-- Dependency-free start page: rendered into the untouched empty buffer on a bare `nvim` launch.
local picker = require("dashboard.picker")
local search = require("dashboard.search")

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

local truncate_tail = picker.truncate_tail
local truncate_head = picker.truncate_head
local display_path = picker.display_path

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

local function find_file()
  search.find_files(function(cwd, files)
    picker.pick(files, "Find file", function(choice)
      edit(vim.fs.joinpath(cwd, choice))
    end)
  end)
end

local function recent_files()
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
  picker.pick(files, "Recent files", edit)
end

local menu = {
  { icon = "󰈅", label = "New file", key = "n", action = picker.new_file, hl = "DotfilesDashboardIcon" },
  { icon = "󰍉", label = "Find file", key = "f", action = find_file, hl = "DotfilesDashboardFindIcon" },
  { icon = "󰋚", label = "Recent files", key = "r", action = recent_files, hl = "DotfilesDashboardRecentIcon" },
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
local dash_wins, saved_wo, live_wo = {}, {}, {}
local origin_wo, pending_split_wo

local function read_wo(target_win)
  local snapshot = {}
  for _, name in ipairs(WINDOW_OPTS) do
    snapshot[name] = vim.wo[target_win][name]
  end
  return snapshot
end

local function apply_wo(target_win, snapshot)
  for _, name in ipairs(WINDOW_OPTS) do
    vim.wo[target_win][name] = snapshot[name]
  end
end

local function normal_wo_of(target_win)
  if dash_wins[target_win] and saved_wo[target_win] then
    return vim.deepcopy(saved_wo[target_win])
  end
  return read_wo(target_win)
end

local function set_dash_wo(target_win, snapshot)
  if not vim.api.nvim_win_is_valid(target_win) or vim.api.nvim_win_get_config(target_win).relative ~= "" then
    return
  end
  if not dash_wins[target_win] then
    saved_wo[target_win] = snapshot or read_wo(target_win)
  end
  dash_wins[target_win] = true
  vim.wo[target_win].number = false
  vim.wo[target_win].relativenumber = false
  vim.wo[target_win].signcolumn = "no"
  vim.wo[target_win].foldcolumn = "0"
  vim.wo[target_win].wrap = false
  vim.wo[target_win].list = false
  vim.wo[target_win].spell = false
  vim.wo[target_win].cursorline = false
  vim.wo[target_win].fillchars = "eob: "
end

local function restore_window_opts(target_win)
  local wins = target_win and { target_win } or vim.tbl_keys(dash_wins)
  for _, w in ipairs(wins) do
    local snapshot = saved_wo[w]
    if dash_wins[w] and snapshot and vim.api.nvim_win_is_valid(w) then
      apply_wo(w, snapshot)
    end
    dash_wins[w] = nil
    saved_wo[w] = nil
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

  saved_wo = {}
  dash_wins = {}
  origin_wo = read_wo(win)
  pending_split_wo = nil
  set_dash_wo(win, vim.deepcopy(origin_wo))

  setup_keymaps()
  render()

  local group = vim.api.nvim_create_augroup("dotfiles.dashboard", { clear = true })
  -- Splits inherit window-local options from the dashboard window; restore them outside it.
  vim.api.nvim_create_autocmd("WinNewPre", {
    group = group,
    callback = function()
      pending_split_wo = normal_wo_of(vim.api.nvim_get_current_win())
      vim.schedule(function() pending_split_wo = nil end)
    end,
  })
  vim.api.nvim_create_autocmd("WinNew", {
    group = group,
    callback = function(args)
      if not origin_wo or not vim.api.nvim_win_is_valid(args.win) then
        return
      end
      local snapshot = pending_split_wo or vim.deepcopy(origin_wo)
      pending_split_wo = nil
      if vim.api.nvim_win_get_config(args.win).relative ~= "" then
        return
      end
      if vim.api.nvim_win_get_buf(args.win) == buf then
        set_dash_wo(args.win, snapshot)
      elseif not dash_wins[args.win] then
        apply_wo(args.win, snapshot)
        live_wo[args.win] = vim.deepcopy(snapshot)
      end
    end,
  })
  -- Cache normal options before Neovim overwrites window options from its own wininfo cache on buffer switch.
  vim.api.nvim_create_autocmd("BufLeave", {
    group = group,
    callback = function(args)
      if args.buf == buf then
        return
      end
      local w = vim.api.nvim_get_current_win()
      if vim.api.nvim_win_is_valid(w) and not dash_wins[w] and vim.api.nvim_win_get_config(w).relative == "" then
        live_wo[w] = read_wo(w)
      end
    end,
  })
  vim.api.nvim_create_autocmd("BufWinEnter", {
    group = group,
    callback = function(args)
      if args.buf == buf then
        if dash_wins[args.win] then
          set_dash_wo(args.win)
        else
          set_dash_wo(args.win, vim.deepcopy(live_wo[args.win] or origin_wo))
        end
      else
        if dash_wins[args.win] then
          restore_window_opts(args.win)
        end
        if vim.api.nvim_win_is_valid(args.win) and vim.api.nvim_win_get_config(args.win).relative == "" then
          live_wo[args.win] = read_wo(args.win)
        end
      end
    end,
  })
  vim.api.nvim_create_autocmd("BufWinLeave", { group = group, buf = buf, callback = function(args) restore_window_opts(args.win) end })
  vim.api.nvim_create_autocmd({ "BufLeave", "BufWipeout" }, {
    group = group,
    buf = buf,
    callback = search.cancel,
  })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = group,
    callback = function(args)
      local closed_win = tonumber(args.match)
      live_wo[closed_win] = nil
      restore_window_opts(closed_win)
    end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    buf = buf,
    callback = function()
      restore_window_opts()
      saved_wo = {}
      dash_wins = {}
      live_wo = {}
      origin_wo = nil
      pending_split_wo = nil
      pcall(vim.api.nvim_del_augroup_by_id, group)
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
