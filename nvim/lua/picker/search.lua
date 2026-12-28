-- Asynchronous project file search (fd, rg, git, or a built-in fs_scandir fallback) with cancellation.
local M = {}

local IGNORED_DIRS = { ".git", "node_modules", ".venv", "__pycache__", "target" }
local IGNORED_DIR_SET = {}
for _, name in ipairs(IGNORED_DIRS) do
  IGNORED_DIR_SET[name] = true
end

local function in_ignored_dir(path)
  for dir in path:gmatch("([^/]+)/") do
    if IGNORED_DIR_SET[dir] then
      return true
    end
  end
  return false
end

local running = false
local generation = 0
local job, origin_win, origin_buf, group

function M.cancel()
  generation = generation + 1
  running = false
  origin_win, origin_buf = nil, nil
  if group then
    pcall(vim.api.nvim_del_augroup_by_id, group)
    group = nil
  end
  if job then
    local proc = job
    job = nil
    pcall(function() proc:kill(15) end)
  end
end

local function is_active(token)
  return running
    and token == generation
    and origin_win ~= nil
    and origin_buf ~= nil
    and vim.api.nvim_win_is_valid(origin_win)
    and vim.api.nvim_buf_is_valid(origin_buf)
    and vim.api.nvim_win_get_buf(origin_win) == origin_buf
end

local function build_command(cwd)
  local fd = vim.fn.executable("fd") == 1 and "fd"
    or (vim.fn.executable("fdfind") == 1 and "fdfind" or nil)
  if fd then
    local cmd = { fd, "--type", "f", "--hidden", "--color", "never", "--print0" }
    for _, name in ipairs(IGNORED_DIRS) do
      vim.list_extend(cmd, { "--exclude", name })
    end
    return cmd
  end
  if vim.fn.executable("rg") == 1 then
    local cmd = { "rg", "--files", "--hidden", "--color", "never", "--null" }
    for _, name in ipairs(IGNORED_DIRS) do
      vim.list_extend(cmd, { "--glob", "!" .. name .. "/" })
    end
    return cmd
  end
  if vim.fn.executable("git") == 1 and vim.fs.find(".git", { path = cwd, upward = true })[1] then
    return { "git", "ls-files", "--cached", "--others", "--exclude-standard", "-z" }
  end
  return nil
end

-- on_done(cwd, files) runs on the main loop with sorted relative paths.
function M.find_files(on_done)
  if running then
    -- Restart an in-flight search instead of silently dropping the new request.
    M.cancel()
  end

  local cwd = vim.fn.getcwd()
  local cmd = build_command(cwd)

  origin_win = vim.api.nvim_get_current_win()
  origin_buf = vim.api.nvim_get_current_buf()
  generation = generation + 1
  local token = generation
  running = true

  group = vim.api.nvim_create_augroup("dotfiles.picker.search", { clear = true })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = group,
    pattern = tostring(origin_win),
    once = true,
    callback = M.cancel,
  })

  local function finish(files)
    M.cancel()
    table.sort(files)
    on_done(cwd, files)
  end

  -- Prune ignored directories, keep all matches, and yield between directories.
  local function scan_files()
    local files, dirs = {}, { cwd }
    local prefix = cwd:sub(-1) == "/" and cwd or cwd .. "/"
    local function step()
      if not is_active(token) then
        if token == generation then
          M.cancel()
        end
        return
      end
      local dir = table.remove(dirs)
      if not dir then
        finish(files)
        return
      end
      local scanner = vim.uv.fs_scandir(dir)
      if scanner then
        while true do
          local name, kind = vim.uv.fs_scandir_next(scanner)
          if not name then
            break
          end
          local path = vim.fs.joinpath(dir, name)
          if kind == "directory" then
            if not IGNORED_DIR_SET[name] then
              dirs[#dirs + 1] = path
            end
          elseif kind == "file" or kind == "link" then
            local target = kind == "link" and vim.uv.fs_stat(path) or nil
            if kind == "file" or (target and target.type == "file") then
              files[#files + 1] = path:sub(#prefix + 1)
            end
          end
        end
      end
      vim.schedule(step)
    end
    step()
  end

  if not cmd then
    scan_files()
    return
  end

  local ok, proc = pcall(vim.system, cmd, { cwd = cwd, text = true }, function(result)
    local files = {}
    if result.code == 0 then
      for path in (result.stdout or ""):gmatch("([^%z]+)") do
        if path:sub(1, 2) == "./" then
          path = path:sub(3)
        end
        if not in_ignored_dir(path) then
          files[#files + 1] = path
        end
      end
    end
    vim.schedule(function()
      if not is_active(token) then
        if token == generation then
          M.cancel()
        end
        return
      end
      job = nil
      if result.code == 0 then
        finish(files)
      else
        scan_files()
      end
    end)
  end)
  if not ok then
    scan_files()
    return
  end
  job = proc
end

return M
