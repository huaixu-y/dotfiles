-- Streaming file search (fd, rg, git, or a built-in fs_scandir fallback) with cancellation.
local M = {}

local IGNORED_DIRS = { ".git", "node_modules", ".venv", "__pycache__", "target" }
local IGNORED_DIR_SET = {}
for _, name in ipairs(IGNORED_DIRS) do
  IGNORED_DIR_SET[name] = true
end

local EMIT_INTERVAL_NS = 60 * 1000 * 1000 -- 60ms batching for UI updates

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

local function cleanup()
  running = false
  job = nil
  origin_win, origin_buf = nil, nil
  if group then
    pcall(vim.api.nvim_del_augroup_by_id, group)
    group = nil
  end
end

function M.cancel()
  generation = generation + 1
  local proc = job
  cleanup()
  if proc then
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

-- on_update(cwd, files, done) runs on the main loop with cumulative relative paths.
-- `files` is append-only within a run; on fallback to scanning it is replaced by a new table.
function M.find_files(on_update, opts)
  if running then
    M.cancel()
  end

  local cwd = vim.fn.getcwd()
  local cmd = build_command(cwd)

  origin_win = opts and opts.origin_win or vim.api.nvim_get_current_win()
  origin_buf = opts and opts.origin_buf or nil
  if not origin_buf or not vim.api.nvim_buf_is_valid(origin_buf) then
    origin_buf = vim.api.nvim_get_current_buf()
  end
  if not origin_win or not vim.api.nvim_win_is_valid(origin_win) then
    origin_win = vim.api.nvim_get_current_win()
  end
  generation = generation + 1
  local token = generation
  running = true

  -- Cancel the job and let the caller close its picker when the origin window leaves origin_buf.
  local function abort_from_origin()
    if token ~= generation then
      return
    end
    M.cancel()
    if opts and opts.on_abort then
      opts.on_abort()
    end
  end

  group = vim.api.nvim_create_augroup("dotfiles.picker.search", { clear = true })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = group,
    pattern = tostring(origin_win),
    once = true,
    callback = abort_from_origin,
  })
  vim.api.nvim_create_autocmd("BufDelete", {
    group = group,
    buf = origin_buf,
    once = true,
    callback = abort_from_origin,
  })
  -- BufWinLeave only fires once a buffer leaves all windows; BufWinEnter also catches an
  -- origin window switching buffers while origin_buf stays visible in another split.
  vim.api.nvim_create_autocmd("BufWinEnter", {
    group = group,
    callback = function()
      if origin_win and (not vim.api.nvim_win_is_valid(origin_win) or vim.api.nvim_win_get_buf(origin_win) ~= origin_buf) then
        abort_from_origin()
      end
    end,
  })

  local files = {}
  local finished = false

  local function append_batch(batch)
    if #batch == 0 then
      return
    end
    table.sort(batch)
    for i = 1, #batch do
      files[#files + 1] = batch[i]
    end
  end

  -- Built-in fallback: prune ignored directories, keep all matches, yield per directory.
  local function scan_files()
    local dirs = { cwd }
    local prefix = cwd:sub(-1) == "/" and cwd or cwd .. "/"
    local last_emit = 0

    local function step()
      if finished or token ~= generation or not running then
        return
      end
      if not is_active(token) then
        abort_from_origin()
        return
      end
      local dir = table.remove(dirs)
      if not dir then
        finished = true
        cleanup()
        on_update(cwd, files, true)
        return
      end
      local batch = {}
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
              batch[#batch + 1] = path:sub(#prefix + 1)
            end
          end
        end
      end
      append_batch(batch)
      local now = vim.uv.hrtime()
      if now - last_emit >= EMIT_INTERVAL_NS then
        last_emit = now
        on_update(cwd, files, false)
      end
      vim.schedule(step)
    end

    vim.schedule(step)
  end

  if not cmd then
    scan_files()
    return
  end

  -- Only pure Lua state is touched in fast-event callbacks; UI work runs via vim.schedule.
  local chunks = {}
  local tail = ""
  local flush_scheduled = false
  local last_emit = 0
  local emitted_count = 0
  local emit_scheduled = false

  local function extract(final)
    local data = tail .. table.concat(chunks)
    chunks = {}
    local from = 1
    local batch = {}
    while true do
      local nul = data:find("\0", from, true)
      if not nul then
        break
      end
      local path = data:sub(from, nul - 1)
      from = nul + 1
      if path:sub(1, 2) == "./" then
        path = path:sub(3)
      end
      if path ~= "" and not in_ignored_dir(path) then
        batch[#batch + 1] = path
      end
    end
    tail = final and "" or data:sub(from)
    if final and from <= #data then
      local path = data:sub(from)
      if path:sub(1, 2) == "./" then
        path = path:sub(3)
      end
      if path ~= "" and not in_ignored_dir(path) then
        batch[#batch + 1] = path
      end
    end
    return batch
  end

  local function emit_now()
    last_emit = vim.uv.hrtime()
    emitted_count = #files
    on_update(cwd, files, false)
  end

  local function maybe_emit()
    if finished or #files == emitted_count then
      return
    end
    if vim.uv.hrtime() - last_emit >= EMIT_INTERVAL_NS then
      emit_now()
    elseif not emit_scheduled then
      emit_scheduled = true
      vim.defer_fn(function()
        emit_scheduled = false
        if not finished and is_active(token) and #files > emitted_count then
          emit_now()
        end
      end, 60)
    end
  end

  local function flush_pending()
    if finished or token ~= generation or not running then
      return
    end
    if not is_active(token) then
      abort_from_origin()
      return
    end
    append_batch(extract(false))
    maybe_emit()
  end

  local function on_exit(result)
    if finished or token ~= generation or not running then
      return
    end
    if not is_active(token) then
      abort_from_origin()
      return
    end
    if result.code == 0 then
      append_batch(extract(true))
      finished = true
      cleanup()
      on_update(cwd, files, true)
    else
      job = nil
      -- Restart from scratch if the external tool failed midway.
      files = {}
      chunks = {}
      tail = ""
      emitted_count = 0
      scan_files()
    end
  end

  local ok, proc = pcall(vim.system, cmd, {
    cwd = cwd,
    stdout = function(_, data)
      if data and #data > 0 then
        chunks[#chunks + 1] = data
        if not flush_scheduled then
          flush_scheduled = true
          vim.schedule(function()
            flush_scheduled = false
            flush_pending()
          end)
        end
      end
    end,
  }, function(result)
    vim.schedule(function()
      on_exit(result)
    end)
  end)

  if not ok then
    job = nil
    scan_files()
    return
  end
  job = proc
end

local function json_text(field)
  if type(field) ~= "table" then
    return nil
  end
  if type(field.text) == "string" then
    return field.text
  end
  if type(field.bytes) == "string" then
    local ok, decoded = pcall(vim.base64.decode, field.bytes)
    if ok then
      return decoded
    end
  end
  return nil
end

-- Live content search via ripgrep --json; returns a handle with cancel().
-- on_update(items, done, code) runs on the main loop with cumulative
-- { path, lnum, col, text, spans } where spans are 1-based inclusive byte ranges in text.
-- rg exit codes 0 (matches) and 1 (no matches) are normal; code 2 indicates an error (e.g. bad regex).
function M.grep(pattern, on_update)
  local cmd = {
    "rg",
    "--json",
    "--max-columns=250",
    "--max-columns-preview",
    "--hidden",
  }
  for _, name in ipairs(IGNORED_DIRS) do
    vim.list_extend(cmd, { "--glob", "!" .. name .. "/" })
  end
  vim.list_extend(cmd, { "--", pattern })

  local cwd = vim.fn.getcwd()
  local cancelled, finished = false, false
  local proc = nil
  local chunks, tail = {}, ""
  local flush_scheduled = false
  local items = {}
  local last_emit = 0
  local emitted_count = 0
  local emit_scheduled = false

  local handle = {}
  function handle.cancel()
    if cancelled then
      return
    end
    cancelled = true
    finished = true
    if proc then
      pcall(function() proc:kill(15) end)
      proc = nil
    end
  end

  local function extract(final)
    local data = tail .. table.concat(chunks)
    chunks = {}
    local from = 1
    local batch = {}

    local function parse(line)
      if line == "" then
        return
      end
      local ok, obj = pcall(vim.json.decode, line)
      if not ok or type(obj) ~= "table" or obj.type ~= "match" or type(obj.data) ~= "table" then
        return
      end
      local d = obj.data
      local path = json_text(d.path)
      if path and path:sub(1, 2) == "./" then
        path = path:sub(3)
      end
      local lnum = tonumber(d.line_number)
      if not path or path == "" or not lnum then
        return
      end
      local text = (json_text(d.lines) or ""):gsub("\n$", ""):gsub("\r$", "")
      local subs = type(d.submatches) == "table" and d.submatches or {}
      if #subs == 0 then
        return
      end
      local spans = {}
      for k = 1, math.min(#subs, 32) do
        local s, e = subs[k].start, subs[k]["end"]
        if type(s) == "number" and type(e) == "number" and e > s then
          spans[#spans + 1] = { s + 1, e }
        end
      end
      batch[#batch + 1] = {
        path = path,
        lnum = lnum,
        col = subs[1].start + 1,
        text = text,
        spans = spans,
      }
    end

    while true do
      local nl = data:find("\n", from, true)
      if not nl then
        break
      end
      parse(data:sub(from, nl - 1))
      from = nl + 1
    end
    if final then
      parse(data:sub(from))
      tail = ""
    else
      tail = data:sub(from)
    end
    return batch
  end

  local function emit_now(done, code)
    last_emit = vim.uv.hrtime()
    emitted_count = #items
    on_update(items, done, code)
  end

  local function maybe_emit()
    if cancelled or finished or #items == emitted_count then
      return
    end
    if vim.uv.hrtime() - last_emit >= EMIT_INTERVAL_NS then
      emit_now(false, 0)
    elseif not emit_scheduled then
      emit_scheduled = true
      vim.defer_fn(function()
        emit_scheduled = false
        if not cancelled and not finished and #items > emitted_count then
          emit_now(false, 0)
        end
      end, 50)
    end
  end

  local function flush_pending()
    if cancelled or finished then
      return
    end
    local batch = extract(false)
    for i = 1, #batch do
      items[#items + 1] = batch[i]
    end
    maybe_emit()
  end

  local function on_exit(result)
    if cancelled then
      return
    end
    proc = nil
    finished = true
    local batch = extract(true)
    for i = 1, #batch do
      items[#items + 1] = batch[i]
    end
    on_update(items, true, result.code)
  end

  local ok, started = pcall(vim.system, cmd, {
    cwd = cwd,
    stdout = function(_, data)
      if data and #data > 0 then
        chunks[#chunks + 1] = data
        if not flush_scheduled then
          flush_scheduled = true
          vim.schedule(function()
            flush_scheduled = false
            flush_pending()
          end)
        end
      end
    end,
  }, function(result)
    vim.schedule(function()
      on_exit(result)
    end)
  end)

  if not ok then
    vim.schedule(function()
      if not cancelled then
        on_exit({ code = 2 })
      end
    end)
    return handle
  end
  proc = started
  return handle
end

return M
