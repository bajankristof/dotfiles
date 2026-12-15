local config = require("discuss.config")
local git = require("discuss.git")

local M = {}

---@class discuss.Session
---@field root string
---@field git_dir string
---@field spec string Range as typed; "" is the working tree.
---@field label string Human-readable range, for titles and the export.
---@field left string
---@field right string? Nil when the right side is the working tree.
---@field head string
---@field dirty table<string, true>
---@field files discuss.File[]
---@field index integer
---@field reviewed table<string, string> Reviewed paths and the fingerprint of their diff when marked.
---@field show_full_file boolean
---@field tab integer?
---@field left_win integer?
---@field right_win integer?
---@field mapped table<integer, true> Buffers that currently carry discussion keymaps and comment signs.

---@type discuss.Session?
M.current = nil

---@return discuss.Session? session, string? err
function M.new(root, spec)
  local left, right, err = git.resolve(root, spec)
  if not left then
    return nil, err
  end

  local files, files_err = git.files(root, left, right)
  if not files then
    return nil, files_err
  end

  files = vim.tbl_filter(function(file)
    return not M.ignored(file.path)
  end, files)

  local head = git.head(root)
  return {
    root = root,
    git_dir = git.git_dir(root),
    spec = spec,
    label = spec == "branch" and (git.default_branch(root) .. "...working tree") or M.label(spec),
    left = left,
    right = right,
    head = head,
    dirty = (right and right == head) and git.dirty(root) or {},
    files = files,
    index = 1,
    reviewed = {},
    show_full_file = false,
    mapped = {},
  }
end

--- Whether path matches one of the ignore globs.
function M.ignored(path)
  local name = vim.fs.basename(path)
  for _, pattern in ipairs(config.options.ignore) do
    if vim.glob.to_lpeg(pattern):match(pattern:find("/") and path or name) then
      return true
    end
  end
  return false
end

--- Whether the right side can be the file on disk, so LSP works and line numbers match.
function M.is_real(s, file)
  return file.status ~= "D" and (s.right == nil or (s.right == s.head and not s.dirty[file.path]))
end

--- Readable name of a range spec.
function M.label(spec)
  return spec == "" and "working tree" or spec
end

--- Short commit id, or "working tree" for nil.
function M.short(rev)
  return rev and rev:sub(1, 7) or "working tree"
end

--- Index of the next file in direction (1 or -1), wrapping around; nil when there is none.
function M.next_index(s, direction, skip_reviewed)
  local n = #s.files
  for k = 1, n - 1 do
    local i = (s.index - 1 + direction * k) % n + 1
    if not (skip_reviewed and s.reviewed[s.files[i].path]) then
      return i
    end
  end
end

--- Identifies a file's diff, so a reviewed mark can tell when the file changed since.
function M.fingerprint(s, file)
  local old = file.status == "A" and "" or git.content_id(s.root, s.left, file.old_path)
  local new = file.status == "D" and "" or git.content_id(s.root, s.right, file.path)
  return old .. ":" .. new
end

--- Restores the stored marks whose file still has the same diff.
---@param stored table<string, string>
function M.restore_reviewed(s, stored)
  for _, file in ipairs(s.files) do
    local mark = stored[file.path]
    if mark and mark == M.fingerprint(s, file) then
      s.reviewed[file.path] = mark
    end
  end
end

--- Index of the file at path, relative to the repo root.
---@param path string?
function M.find(s, path)
  for i, file in ipairs(s.files) do
    if file.path == path then
      return i
    end
  end
end

--- Index of the first unreviewed file, or nil when all are reviewed.
function M.first_unreviewed(s)
  for i, file in ipairs(s.files) do
    if not s.reviewed[file.path] then
      return i
    end
  end
end

--- Number of files marked reviewed.
function M.reviewed_count(s)
  return vim.tbl_count(s.reviewed)
end

return M
