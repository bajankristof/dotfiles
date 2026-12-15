local comments = require("discuss.comments")
local config = require("discuss.config")
local draft = require("discuss.draft")
local git = require("discuss.git")
local session = require("discuss.session")
local ui = require("discuss.ui")

local M = {}

local subcommands =
  { summary = "summary", yank = "yank", ["yank!"] = "yank_and_finish", close = "close", finish = "finish" }
-- Ranges that complete like subcommands but are passed to open().
local ranges = { "branch" }

--- Shows a message titled discuss.
local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO, { title = "discuss" })
end

--- The active discussion, or nil after warning that there is none.
local function current_session()
  local s = session.current
  if not s then
    notify("No active discussion", vim.log.levels.WARN)
    return nil
  end
  comments.use(s.git_dir)
  return s
end

--- The repo of the current buffer, or of the working directory when the buffer has no file.
local function current_root()
  local name = vim.api.nvim_buf_get_name(0):gsub("^oil://", "")
  local dir = vim.fn.isdirectory(name) == 1 and name or vim.fn.fnamemodify(name, ":h")
  if name == "" or vim.fn.isdirectory(dir) == 0 then
    dir = vim.fn.getcwd()
  end
  return git.root(dir)
end

--- Git folder of the active discussion, or of the current buffer's repo.
local function current_git_dir()
  local s = session.current
  if s then
    return s.git_dir
  end
  local root = current_root()
  return root and git.git_dir(root)
end

--- Ends the active session and closes its tab, keeping what's stored.
local function teardown()
  local s = session.current
  if not s then
    return
  end
  session.current = nil
  ui.close(s)
  -- Closing the tab cleared the comment signs of real files, which still have those comments outside it.
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    M.draw_signs(vim.api.nvim_win_get_buf(win))
  end
end

--- The side and window of the discussion the cursor is in, or nil outside the diff windows.
local function current_side(s)
  local win = vim.api.nvim_get_current_win()
  if win == s.left_win then
    return "old", win
  elseif win == s.right_win then
    return "new", win
  end
end

---@class discuss.Target
---@field git_dir string
---@field path string
---@field side "old"|"new"
---@field win integer
---@field rev string?
---@field real boolean
---@field session discuss.Session? Set when the cursor is in a discussion's diff window.

--- What comment actions apply to: the diff side under the cursor, or else the file in the current buffer.
--- Makes that repo's discussion the current one; nil outside both.
---@return discuss.Target?
local function target()
  local s = session.current
  local side, win = nil, nil
  if s then
    side, win = current_side(s)
  end
  if side then
    comments.use(s.git_dir)
    local file = s.files[s.index]
    return {
      git_dir = s.git_dir,
      path = side == "old" and file.old_path or file.path,
      side = side,
      win = win,
      rev = side == "old" and s.left or s.right,
      real = side == "new" and session.is_real(s, file),
      session = s,
    }
  end

  local name = vim.api.nvim_buf_get_name(0)
  if vim.bo.buftype ~= "" or name == "" then
    return nil
  end
  name = vim.fn.resolve(name)
  local root, git_dir = git.find_repo(name)
  local path = root and vim.fs.relpath(root, name)
  if not path then
    return nil
  end
  comments.use(git_dir)
  return { git_dir = git_dir, path = path, side = "new", win = vim.api.nvim_get_current_win(), real = true }
end

--- Redraws every view of the comments after they changed.
---@param t discuss.Target
local function redraw(t)
  local s = session.current
  if s and s.git_dir == t.git_dir then
    ui.render(s)
    ui.refresh_files(s)
  end
  if not t.session then
    ui.draw_signs(vim.api.nvim_win_get_buf(t.win), t.path, "new")
  end
end

---@param direction 1|-1
local function next_file(direction, skip_reviewed)
  local s = current_session()
  if not s then
    return
  end
  local i = session.next_index(s, direction, skip_reviewed)
  if not i then
    if not skip_reviewed then
      notify("This is the only file")
    elseif s.reviewed[s.files[s.index].path] then
      notify("All files reviewed")
    else
      notify("No other unreviewed files")
    end
    return
  end
  ui.show(s, i)
end

---@param direction 1|-1
local function next_comment(direction)
  local t = target()
  if not t then
    return
  end
  local list = comments.in_file(t.path, t.side)
  local cursor = vim.fn.line(".")
  local line
  for i = direction == 1 and 1 or #list, direction == 1 and #list or 1, direction do
    if (direction == 1 and list[i].first > cursor) or (direction == -1 and list[i].first < cursor) then
      line = list[i].first
      break
    end
  end
  if not line then
    notify("No more comments in this file")
    return
  end
  vim.api.nvim_win_set_cursor(t.win, { line, 0 })
  vim.cmd("normal! zv")
end

--- Configures the plugin.
---@param opts? { register?: string, sign?: string, keys?: false|table<string, string|false> }
function M.setup(opts)
  config.setup(opts)
end

--- Entry point of :Discuss.
---@param fargs string[]
function M.command(fargs)
  local arg = fargs[1]
  if subcommands[arg] then
    M[subcommands[arg]]()
  else
    M.open(arg)
  end
end

--- Completes subcommands, and refs on either side of `..` or `...`.
---@param lead string
function M.complete(lead)
  local prefix, rest = lead:match("^(.*%.%.%.?)(.*)$")
  prefix, rest = prefix or "", rest or lead

  local candidates = prefix == "" and vim.list_extend(vim.tbl_keys(subcommands), ranges) or {}
  local root = current_root()
  if root then
    vim.list_extend(candidates, git.refs(root))
  end

  local matches = {}
  for _, candidate in ipairs(candidates) do
    if vim.startswith(candidate, rest) then
      matches[#matches + 1] = prefix .. candidate
    end
  end
  table.sort(matches)
  return matches
end

--- Opens a discussion in a new tab.
---@param spec? string A commit (`abc123`), `A..B`, `A...B`, `branch` for everything since the default branch,
--- including uncommitted changes; empty or nil for the working tree against HEAD.
function M.open(spec)
  spec = spec or ""
  local origin = vim.fn.resolve(vim.api.nvim_buf_get_name(0))
  local root = current_root()
  if not root then
    notify("Not inside a git repository", vim.log.levels.ERROR)
    return
  end

  local current = session.current
  if current then
    if current.root == root and current.spec == spec and vim.api.nvim_tabpage_is_valid(current.tab) then
      vim.api.nvim_set_current_tabpage(current.tab)
      return
    end
    teardown()
  end

  local s, err = session.new(root, spec)
  if not s then
    notify(err or "Could not read the diff", vim.log.levels.ERROR)
    return
  end
  if #s.files == 0 then
    notify("No changes in " .. session.label(spec))
    return
  end

  local stored = comments.read(s.git_dir)
  local list = stored and stored.comments or {}
  local reviewed = stored and stored.reviewed or {}
  local summary = stored and stored.summary
  if stored and stored.range ~= spec and (#list > 0 or next(reviewed) or summary) then
    local msg = ("Keep the stored discussion from %s?"):format(session.label(stored.range))
    local choice = vim.fn.confirm(msg, "&Keep\n&Discard\n&Cancel", 1)
    if choice == 2 then
      list, reviewed, summary = {}, {}, nil
    elseif choice ~= 1 then
      return
    end
  end
  session.restore_reviewed(s, reviewed)
  comments.load(s.git_dir, spec, s.label, list, s.reviewed, summary)
  if stored and stored.range ~= spec then
    comments.save()
  end

  local relative = vim.fs.relpath(root, origin)
  s.index = session.find(s, relative) or session.first_unreviewed(s) or 1

  session.current = s
  ui.open(s)
end

--- Closes the discussion tab; comments are kept.
function M.close()
  if current_session() then
    teardown()
  end
end

--- Closes the discussion and deletes its comments.
---@param opts? { confirm?: boolean } Ask before deleting comments; defaults to true.
function M.finish(opts)
  local git_dir = current_git_dir()
  if not git_dir then
    notify("Not inside a git repository", vim.log.levels.ERROR)
    return
  end
  local stored = comments.read(git_dir)
  local written = stored and (#stored.comments > 0 or stored.summary)
  if written and (not opts or opts.confirm ~= false) then
    if vim.fn.confirm("Delete the stored discussion?", "&Yes\n&No", 2) ~= 1 then
      return
    end
  end
  teardown()
  comments.delete(git_dir)
  ui.clear_signs()
  notify("Discussion finished")
end

--- Copies the exported review to the configured register.
---@return boolean copied
function M.yank()
  local git_dir = current_git_dir()
  local path = git_dir and comments.review_path(git_dir)
  if not path or vim.fn.filereadable(path) == 0 then
    notify("Nothing written yet", vim.log.levels.WARN)
    return false
  end
  local review = table.concat(vim.fn.readfile(path), "\n")
  vim.fn.setreg(config.options.register, review)
  -- A failing clipboard provider only prints an error, so check the copy landed before anyone deletes the comments.
  if vim.fn.getreg(config.options.register) ~= review then
    notify("Could not copy the review to register " .. config.options.register, vim.log.levels.ERROR)
    return false
  end
  notify("Copied the review")
  return true
end

--- Copies the review, then finishes the discussion without asking; what :Discuss yank! runs.
function M.yank_and_finish()
  if M.yank() then
    M.finish({ confirm = false })
  end
end

--- Writes or edits the comment on the cursor line, or on the visual selection.
function M.comment()
  local t = target()
  if not t then
    notify("Not in a file of a git repository", vim.log.levels.WARN)
    return
  end
  local path, side = t.path, t.side

  local cursor = vim.fn.line(".")
  local first, last = cursor, cursor
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" then
    local v = vim.fn.line("v")
    first, last = math.min(v, cursor), math.max(v, cursor)
    vim.cmd("normal! \27")
  end

  local c = comments.find(path, side, first)
  if not c then
    c = {
      path = path,
      side = side,
      rev = t.rev,
      real = t.real,
      first = first,
      last = last,
      snippet = ui.snippet(t.win, side, first, last),
      language = not vim.wo[t.win].diff and vim.bo[vim.api.nvim_win_get_buf(t.win)].filetype or nil,
    }
  end

  local range = c.first == c.last and tostring(c.first) or ("%d-%d"):format(c.first, c.last)
  draft.open({
    name = ("discuss://comment/%s/%s:%s"):format(side, path, range),
    title = ("%s:%s%s"):format(path, range, side == "old" and " (old)" or ""),
    body = c.body,
    on_write = function(body)
      if body then
        c.body = body
        comments.upsert(c)
      else
        comments.remove(c)
      end
      comments.use(t.git_dir)
      comments.save()
      redraw(t)
    end,
  })
end

--- Writes or edits the comment about the changes as a whole.
function M.summary()
  local git_dir = current_git_dir()
  if not git_dir then
    notify("Not inside a git repository", vim.log.levels.ERROR)
    return
  end
  comments.use(git_dir)
  draft.open({
    name = "discuss://summary",
    title = "Summary",
    body = comments.summary(),
    on_write = function(body)
      comments.use(git_dir)
      comments.set_summary(body)
      comments.save()
      local s = session.current
      if s and s.git_dir == git_dir then
        ui.render(s)
      end
    end,
  })
end

--- Deletes the comment on the cursor line.
function M.drop_comment()
  local t = target()
  local c = t and comments.find(t.path, t.side, vim.fn.line("."))
  if not c then
    notify("No comment on this line")
    return
  end
  comments.remove(c)
  comments.save()
  redraw(t)
  notify("Comment dropped")
end

--- Draws the comment signs of a file buffer outside the discussion tab; what the BufWinEnter autocmd runs.
---@param buf integer
function M.draw_signs(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  if vim.bo[buf].buftype ~= "" or name == "" then
    return
  end
  local s = session.current
  if s and s.mapped[buf] then
    return
  end
  name = vim.fn.resolve(name)
  local root, git_dir = git.find_repo(name)
  if not root or not comments.exists(git_dir) then
    return
  end
  comments.use(git_dir)
  ui.draw_signs(buf, vim.fs.relpath(root, name), "new")
end

--- Jumps to the next unreviewed file.
function M.next_unreviewed()
  next_file(1, true)
end

--- Jumps to the previous unreviewed file.
function M.prev_unreviewed()
  next_file(-1, true)
end

--- Jumps to the next file, reviewed or not.
function M.next_file()
  next_file(1, false)
end

--- Jumps to the previous file, reviewed or not.
function M.prev_file()
  next_file(-1, false)
end

--- Marks the current file reviewed and moves to the next unreviewed file, or to the file list when none is left; on a reviewed file, unmarks it.
function M.toggle_reviewed()
  local s = current_session()
  if not s then
    return
  end
  local file = s.files[s.index]
  local path = file.path
  s.reviewed[path] = not s.reviewed[path] and session.fingerprint(s, file) or nil
  comments.save()
  ui.render(s)
  ui.refresh_files(s)
  local status = s.reviewed[path] and "Reviewed" or "Unreviewed"
  notify(("%s (%d/%d)"):format(status, session.reviewed_count(s), #s.files))

  if s.reviewed[path] then
    local i = session.next_index(s, 1, true)
    if i then
      ui.show(s, i)
    else
      ui.files(s)
    end
  end
end

--- Switches between showing only the changes and the full file.
function M.toggle_full_file()
  local s = current_session()
  if s then
    ui.toggle_full_file(s)
  end
end

--- Lists the files in quickfix; <CR> opens one in the discussion.
function M.files()
  local s = current_session()
  if s then
    ui.files(s)
  end
end

--- Jumps to the next comment in the current file.
function M.next_comment()
  next_comment(1)
end

--- Jumps to the previous comment in the current file.
function M.prev_comment()
  next_comment(-1)
end

return M
