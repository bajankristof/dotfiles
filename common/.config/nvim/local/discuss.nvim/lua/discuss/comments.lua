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
---@field body string

local state = { git_dir = nil, range = "", label = "", list = {} }

local function dir(git_dir)
  return git_dir .. "/discuss"
end

---@return { range: string, comments: discuss.Comment[] }?
function M.read(git_dir)
  local file = dir(git_dir) .. "/comments.json"
  if vim.fn.filereadable(file) == 0 then
    return nil
  end
  local ok, data = pcall(vim.json.decode, table.concat(vim.fn.readfile(file), "\n"))
  if not ok or type(data) ~= "table" then
    return nil
  end
  data.range = data.range or ""
  data.comments = data.comments or {}
  return data
end

function M.load(git_dir, range, label, list)
  state = { git_dir = git_dir, range = range, label = label, list = list }
end

function M.find(path, side, line)
  for _, c in ipairs(state.list) do
    if c.path == path and c.side == side and line >= c.first and line <= c.last then
      return c
    end
  end
end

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

function M.upsert(c)
  if not vim.list_contains(state.list, c) then
    table.insert(state.list, c)
  end
end

function M.remove(c)
  for i, x in ipairs(state.list) do
    if x == c then
      table.remove(state.list, i)
      return
    end
  end
end

function M.save()
  local d = dir(state.git_dir)
  vim.fn.mkdir(d, "p")
  vim.fn.writefile({ vim.json.encode({ version = 1, range = state.range, comments = state.list }) }, d .. "/comments.json")
  vim.fn.writefile(vim.split(export.render(state.label, state.list), "\n", { plain = true }), d .. "/review.md")
end

function M.review_path(git_dir)
  return dir(git_dir) .. "/review.md"
end

function M.delete(git_dir)
  vim.fn.delete(dir(git_dir), "rf")
end

return M
