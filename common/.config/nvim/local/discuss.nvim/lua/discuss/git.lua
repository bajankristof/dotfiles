local M = {}

-- Git's well-known empty tree, the parent side of a root commit.
M.EMPTY_TREE = "4b825dc642cb6eb9a060e54bf8d69288fbee4904"

--- Runs git; returns stdout, or nil and stderr on failure.
local function run(cwd, args)
  local result = vim.system(vim.list_extend({ "git" }, args), { cwd = cwd, text = true }):wait()
  if result.code ~= 0 then
    return nil, vim.trim(result.stderr or "")
  end
  return result.stdout
end

--- Like run(), with surrounding whitespace removed.
local function trimmed(cwd, args)
  local out, err = run(cwd, args)
  return out and vim.trim(out), err
end

--- Splits NUL-separated output from a -z command.
local function split(out)
  return vim.split(out or "", "\0", { plain = true, trimempty = true })
end

--- Full id of the commit rev names, or nil.
local function commit(root, rev)
  return (trimmed(root, { "rev-parse", "--verify", "--quiet", "--end-of-options", rev .. "^{commit}" }))
end

--- Top folder of the repo containing dir, or nil outside a repo.
function M.root(dir)
  return (trimmed(dir, { "rev-parse", "--show-toplevel" }))
end

--- Absolute path of the repo's .git folder.
function M.git_dir(root)
  return (trimmed(root, { "rev-parse", "--absolute-git-dir" }))
end

--- Commit id of HEAD, or nil when there are no commits.
function M.head(root)
  return commit(root, "HEAD")
end

--- Repo root and git folder of a file, or nil outside a repo; only starts git in worktrees and submodules.
---@param file string Path with symlinks resolved.
---@return string? root, string? git_dir
function M.find_repo(file)
  local root = vim.fs.root(file, ".git")
  if not root then
    return nil
  end
  local dot_git = root .. "/.git"
  -- Worktrees and submodules have a .git file that points elsewhere.
  return root, vim.fn.isdirectory(dot_git) == 1 and dot_git or M.git_dir(root)
end

--- The branch feature branches merge into: origin/HEAD, else main, else master.
function M.default_branch(root)
  local remote = trimmed(root, { "symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD" })
  if remote then
    return remote
  end
  for _, name in ipairs({ "main", "master" }) do
    if commit(root, name) then
      return name
    end
  end
end

--- Turns a range spec into commit ids; a nil right side means the working tree.
---@return string? left, string? right, string? err
function M.resolve(root, spec)
  if spec == "" then
    local head = M.head(root)
    if not head then
      return nil, nil, "The repository has no commits yet"
    end
    return head, nil
  end

  if spec == "branch" then
    local base = M.default_branch(root)
    local head = M.head(root)
    if not base or not head then
      return nil, nil, "No default branch to compare with"
    end
    local left = trimmed(root, { "merge-base", base, head })
    if not left then
      return nil, nil, "No merge base with " .. base
    end
    return left, nil
  end

  local a, sep, b = spec:match("^(.-)(%.%.%.?)(.*)$")
  if a then
    local left = commit(root, a ~= "" and a or "HEAD")
    local right = commit(root, b ~= "" and b or "HEAD")
    if not left or not right then
      return nil, nil, "Unknown revision in " .. spec
    end
    if sep == "..." then
      left = trimmed(root, { "merge-base", left, right })
      if not left then
        return nil, nil, "No merge base for " .. spec
      end
    end
    return left, right
  end

  local right = commit(root, spec)
  if not right then
    return nil, nil, "Unknown revision " .. spec
  end
  return commit(root, right .. "^") or M.EMPTY_TREE, right
end

---@class discuss.File
---@field status "A"|"D"|"M"|"R"|"C"
---@field path string
---@field old_path string

---@return discuss.File[]? files, string? err
function M.files(root, left, right)
  local out, err = run(root, { "diff", "--name-status", "-z", "-M", left, right })
  if not out then
    return nil, err
  end

  local files = {}
  local tokens = split(out)
  local i = 1
  while i <= #tokens do
    local code = tokens[i]:sub(1, 1)
    if code == "R" or code == "C" then
      files[#files + 1] = { status = code, old_path = tokens[i + 1], path = tokens[i + 2] }
      i = i + 3
    else
      local status = (code == "A" or code == "D") and code or "M"
      files[#files + 1] = { status = status, old_path = tokens[i + 1], path = tokens[i + 1] }
      i = i + 2
    end
  end

  if not right then
    for _, path in ipairs(split(run(root, { "ls-files", "--others", "--exclude-standard", "-z" }))) do
      files[#files + 1] = { status = "A", old_path = path, path = path }
    end
  end

  table.sort(files, function(x, y)
    return x.path < y.path
  end)
  return files
end

--- Paths with uncommitted changes to tracked files.
function M.dirty(root)
  local set = {}
  for _, path in ipairs(split(run(root, { "diff", "--name-only", "-z", "HEAD" }))) do
    set[path] = true
  end
  return set
end

--- Content of path at rev, or nil when it doesn't exist there.
function M.show(root, rev, path)
  return (run(root, { "cat-file", "blob", rev .. ":" .. path }))
end

--- Id of a file's content at rev, or on disk when rev is nil; "" when the file doesn't exist there.
function M.content_id(root, rev, path)
  local args = rev and { "rev-parse", "--verify", "--quiet", rev .. ":" .. path } or { "hash-object", "--", path }
  return trimmed(root, args) or ""
end

--- Short names of branches, remote branches and tags, for completion.
function M.refs(root)
  local out = run(root, { "for-each-ref", "--format=%(refname:short)", "refs/heads", "refs/remotes", "refs/tags" })
  return vim.split(out or "", "\n", { plain = true, trimempty = true })
end

return M
