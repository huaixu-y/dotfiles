local M = {}

local BANNER_LINES = 6 -- matches the dashboard banner line count

local function hex(n)
  return n and string.format("#%06x", n) or nil
end

local function group_hl(name)
  local ok, hl = pcall(vim.api.nvim_get_hl, 0, { name = name, link = false })
  return ok and hl or {}
end

local function first_fg(names)
  for _, name in ipairs(names) do
    local fg = group_hl(name).fg
    if fg then
      return hex(fg)
    end
  end
  return nil
end

local function first_bg(names)
  for _, name in ipairs(names) do
    local bg = group_hl(name).bg
    if bg then
      return hex(bg)
    end
  end
  return nil
end

local function hex_to_rgb(h)
  return tonumber(h:sub(2, 3), 16), tonumber(h:sub(4, 5), 16), tonumber(h:sub(6, 7), 16)
end

local function lerp_hex(from, to, t)
  local r1, g1, b1 = hex_to_rgb(from)
  local r2, g2, b2 = hex_to_rgb(to)
  local function mix(a, b)
    return math.floor(a + (b - a) * t + 0.5)
  end
  return string.format("#%02x%02x%02x", mix(r1, r2), mix(g1, g2), mix(b1, b2))
end

-- Derive all colors from the active colorscheme's resolved highlight groups so themes
-- (including light ones) work without depending on catppuccin's Lua palette module.
local function apply()
  local normal_fg = first_fg({ "Normal" }) or "#cdd6f4"
  local accent_from = first_fg({ "Statement", "Title", "Function", "Directory" }) or normal_fg
  local accent_to = first_fg({ "Function", "Type", "Directory", "Identifier" }) or accent_from
  local muted_fg = first_fg({ "Comment", "LineNr", "NonText" }) or normal_fg

  for i = 1, BANNER_LINES do
    vim.api.nvim_set_hl(0, "DotfilesDashboardBanner" .. i, {
      fg = lerp_hex(accent_from, accent_to, (i - 1) / (BANNER_LINES - 1)),
      bold = true,
    })
  end

  vim.api.nvim_set_hl(0, "DotfilesDashboardSubtitle", { fg = muted_fg })
  vim.api.nvim_set_hl(0, "DotfilesDashboardVersion", { fg = first_fg({ "Special", "Identifier", "Function" }) or normal_fg })
  vim.api.nvim_set_hl(0, "DotfilesDashboardRule", { fg = first_fg({ "LineNr", "NonText" }) or muted_fg })
  vim.api.nvim_set_hl(0, "DotfilesDashboardIcon", { fg = first_fg({ "Constant", "Statement" }) or accent_from })
  vim.api.nvim_set_hl(0, "DotfilesDashboardFindIcon", { fg = first_fg({ "Function", "Title" }) or accent_to })
  vim.api.nvim_set_hl(0, "DotfilesDashboardRecentIcon", { fg = first_fg({ "Identifier", "Type" }) or normal_fg })
  vim.api.nvim_set_hl(0, "DotfilesDashboardConfigIcon", { fg = first_fg({ "String", "Directory", "Function" }) or accent_to })
  vim.api.nvim_set_hl(0, "DotfilesDashboardMutedIcon", { fg = muted_fg })
  vim.api.nvim_set_hl(0, "DotfilesDashboardLabel", { fg = normal_fg })
  vim.api.nvim_set_hl(0, "DotfilesDashboardKey", { fg = accent_from, bold = true })

  local picker_bg = first_bg({ "Normal", "NormalFloat" })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerNormal", { fg = normal_fg, bg = picker_bg })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerBorder", { fg = first_fg({ "LineNr", "NonText", "Comment" }) or muted_fg, bg = picker_bg })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerTitle", { fg = first_fg({ "Title", "Function" }) or accent_from, bold = true })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerFooter", { fg = muted_fg })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerSelection", { bg = first_bg({ "CursorLine", "Visual" }), bold = true })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerDirectory", { fg = muted_fg })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerPath", { fg = normal_fg, bold = true })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerCount", { fg = first_fg({ "Directory", "Function" }) or accent_to, bold = true })
  vim.api.nvim_set_hl(0, "DotfilesDashboardPickerMatch", { fg = accent_from, bold = true })
end

function M.setup()
  apply()
  -- Shared by the dashboard and the picker; must outlive a wiped dashboard buffer.
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("dotfiles.highlights", { clear = true }),
    desc = "Reapply dashboard and picker highlights from active colorscheme",
    callback = apply,
  })
end

return M
