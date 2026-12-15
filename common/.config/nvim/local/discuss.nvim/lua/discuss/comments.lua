local export = require("discuss.export")

local M = {}

---@class discuss.Comment
---@field path string
---@field side "old"|"new"
---@field rev string? Commit of that side; nil for the working tree.
---@field real boolean? Whether the new side was the file on disk.
---@field first integer
---@field last integer
---@field snippet string[]
---@field language string? Fence language of a snippet taken outside the diff; nil means a diff snippet.
---@field body string

local empty = { git_dir = nil, range = "", label = "", list = {}, reviewed = {}, summary = nil }
-- Discussions by git folder, so commenting in another repo doesn't drop the open one.
local states = {}
-- The discussion the other functions work on.
local state = empty

--- Folder that holds a repo's discussion files.
local function dir(git_dir)
  return git_dir .. "/discuss"
end

---@return { range: string, label: string?, comments: discuss.Comment[], reviewed: table<string, string>, summary: string? }?
function M.read(git_dir)
  local file = dir(git_dir) .. "/state.json"
  if vim.fn.filereadable(file) == 0 then
    return nil
  end
  local ok, data = pcall(vim.json.decode, table.concat(vim.fn.readfile(file), "\n"))
  if not ok or type(data) ~= "table" then
    return nil
  end
  data.range = data.range or ""
  data.comments = data.comments or {}
  data.summary = type(data.summary) == "string" and data.summary or nil
  -- An empty table encodes as a JSON array.
  data.reviewed = type(data.reviewed) == "table" and not vim.islist(data.reviewed) and data.reviewed or {}
  return data
end

--- Sets what save() writes; reviewed is the session's own table, so marks are saved as they change.
function M.load(git_dir, range, label, list, reviewed, summary)
  state = { git_dir = git_dir, range = range, label = label, list = list, reviewed = reviewed, summary = summary }
  states[git_dir] = state
end

--- Makes git_dir's discussion the current one, reading it from disk the first time;
--- a repo without one gets an unsaved working-tree discussion.
function M.use(git_dir)
  if not states[git_dir] then
    local stored = M.read(git_dir) or { range = "", comments = {}, reviewed = {} }
    local label = stored.label or (stored.range == "" and "working tree" or stored.range)
    M.load(git_dir, stored.range, label, stored.comments, stored.reviewed, stored.summary)
  end
  state = states[git_dir]
end

--- Whether git_dir has a discussion in memory or on disk.
function M.exists(git_dir)
  return states[git_dir] ~= nil or vim.fn.filereadable(dir(git_dir) .. "/state.json") == 1
end

--- The comment about the changes as a whole, if one was written.
---@return string?
function M.summary()
  return state.summary
end

--- Replaces the summary; nil deletes it.
---@param body string?
function M.set_summary(body)
  state.summary = body
end

--- The comment whose range covers line on that side of path, if any.
function M.find(path, side, line)
  for _, c in ipairs(state.list) do
    if c.path == path and c.side == side and line >= c.first and line <= c.last then
      return c
    end
  end
end

--- Comments on one side of a file, sorted by first line.
---@return discuss.Comment[]
function M.in_file(path, side)
  local found = vim.tbl_filter(function(c)
    return c.path == path and c.side == side
  end, state.list)
  table.sort(found, function(a, b)
    return a.first < b.first
  end)
  return found
end

--- Number of comments on either side of a file.
function M.count(path, old_path)
  local n = 0
  for _, c in ipairs(state.list) do
    if (c.side == "new" and c.path == path) or (c.side == "old" and c.path == old_path) then
      n = n + 1
    end
  end
  return n
end

--- Adds a new comment; an edited one is already in the list.
function M.upsert(c)
  if not vim.list_contains(state.list, c) then
    table.insert(state.list, c)
  end
end

--- Removes a comment from the list.
function M.remove(c)
  for i, x in ipairs(state.list) do
    if x == c then
      table.remove(state.list, i)
      return
    end
  end
end

--- Writes state.json, and review.md while there are comments or a summary.
function M.save()
  local d = dir(state.git_dir)
  vim.fn.mkdir(d, "p")
  local data = {
    version = 2,
    range = state.range,
    label = state.label,
    comments = state.list,
    reviewed = state.reviewed,
    summary = state.summary,
  }
  vim.fn.writefile({ vim.json.encode(data) }, d .. "/state.json")
  if #state.list > 0 or state.summary then
    local review = export.render(state.label, state.list, state.summary)
    vim.fn.writefile(vim.split(review, "\n", { plain = true }), d .. "/review.md")
  else
    vim.fn.delete(d .. "/review.md")
  end
end

--- Path of the exported review.
function M.review_path(git_dir)
  return dir(git_dir) .. "/review.md"
end

--- Deletes every stored file of the discussion.
function M.delete(git_dir)
  states[git_dir] = nil
  if state.git_dir == git_dir then
    state = empty
  end
  vim.fn.delete(dir(git_dir), "rf")
end

return M
