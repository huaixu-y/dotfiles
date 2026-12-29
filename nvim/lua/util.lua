local M = {}

-- Keep the informative tail when a label does not fit.
function M.truncate_tail(text, width)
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

-- Second return value is the number of source bytes kept before the trailing ellipsis.
function M.truncate_head(text, width)
  if width <= 0 then
    return "", 0
  end
  if vim.fn.strdisplaywidth(text) <= width then
    return text, #text
  end
  local count = math.max(0, vim.fn.strchars(text) - 1)
  while count > 0 and vim.fn.strdisplaywidth(vim.fn.strcharpart(text, 0, count)) > width - 1 do
    count = count - 1
  end
  local kept = vim.fn.strcharpart(text, 0, count)
  return kept .. "…", #kept
end

function M.display_path(path)
  local text = path:sub(1, 1) == "/" and vim.fn.fnamemodify(path, ":~") or path
  return text:gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t"):gsub("%c", "?")
end

return M
