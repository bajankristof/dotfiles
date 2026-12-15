local comments = require("discuss.comments")
local config = require("discuss.config")
local git = require("discuss.git")
local session = require("discuss.session")
local util = require("discuss.util")

local M = {}

local ns = vim.api.nvim_create_namespace("discuss")

local key_modes = {
  next_unreviewed = "n",
  prev_unreviewed = "n",
  next_file = "n",
  prev_file = "n",
  comment = { "n", "x" },
  drop_comment = "n",
  summary = "n",
  toggle_reviewed = "n",
  toggle_full_file = "n",
  files = "n",
  next_comment = "n",
  prev_comment = "n",
}

--- A read-only buffer with these lines, reused by name; path picks the filetype.
local function scratch(name, lines, path)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_get_name(buf) == name then
      return buf
    end
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(buf, name)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"
  if path then
    local ft = vim.filetype.match({ filename = path, contents = lines })
    if ft then
      vim.bo[buf].filetype = ft
    end
  end
  return buf
end

--- Buffers for both sides of file; diffable is false for binary files.
---@return integer left, integer right, boolean diffable
local function buffers(s, file)
  local real = session.is_real(s, file)
  local left_content = file.status ~= "A" and git.show(s.root, s.left, file.old_path) or ""
  local right_content
  if file.status == "D" then
    right_content = ""
  elseif real then
    right_content = util.read_prefix(s.root .. "/" .. file.path) or ""
  else
    right_content = git.show(s.root, s.right, file.path) or ""
  end

  if util.is_binary(left_content) or util.is_binary(right_content) then
    local buf = scratch("discuss://binary/" .. file.path, { "Binary file, not shown" })
    return buf, buf, false
  end

  local left_rev = file.status == "A" and "empty" or session.short(s.left)
  local left = scratch(("discuss://%s/%s"):format(left_rev, file.old_path), util.split_lines(left_content), file.old_path)

  local right
  if real then
    right = vim.fn.bufadd(s.root .. "/" .. file.path)
    vim.fn.bufload(right)
    vim.bo[right].buflisted = true
  else
    local right_rev = file.status == "D" and "empty" or session.short(s.right)
    right = scratch(("discuss://%s/%s"):format(right_rev, file.path), util.split_lines(right_content), file.path)
  end
  return left, right, true
end

--- Sets the file, revision and progress line above both diff windows.
local function winbars(s)
  local file = s.files[s.index]
  local left_rev = file.status == "A" and "(none)" or session.short(s.left)
  local reviewed = s.reviewed[file.path] and "  ✓ reviewed" or ""
  vim.wo[s.left_win].winbar = util.escape_statusline((" %s  %s"):format(left_rev, file.old_path))
  vim.wo[s.right_win].winbar = util.escape_statusline(
    (" [%d/%d · %d reviewed%s] %s %s  %s%s"):format(
      s.index,
      #s.files,
      session.reviewed_count(s),
      comments.summary() and " · summary" or "",
      file.status,
      file.path,
      session.short(s.right),
      reviewed
    )
  )
end

--- First line of a comment, cut to fit as virtual text.
local function preview(body)
  local first = body:match("^[^\n]*")
  if vim.fn.strchars(first) > 60 then
    first = vim.fn.strcharpart(first, 0, 59) .. "…"
  end
  return first
end

--- Maps the discussion keys in bufs, once per buffer.
local function attach(s, bufs)
  for _, buf in ipairs(bufs) do
    if not s.mapped[buf] then
      for action, lhs in pairs(config.options.keys) do
        if lhs then
          vim.keymap.set(key_modes[action], lhs, function()
            require("discuss")[action]()
          end, { buffer = buf, desc = "Discuss: " .. action })
        end
      end
      s.mapped[buf] = true
    end
  end
end

--- Resets the window options a discussion sets.
-- Neovim reuses a buffer's last window options when it is shown again, so these must be reset before it leaves.
local function reset_window(win)
  if win and vim.api.nvim_win_is_valid(win) then
    vim.wo[win].winbar = ""
    vim.wo[win].foldenable = vim.go.foldenable
  end
end

--- Undoes everything attach() and diffthis did to the windows and buffers.
local function detach(s)
  reset_window(s.left_win)
  reset_window(s.right_win)
  if s.left_win and vim.api.nvim_win_is_valid(s.left_win) then
    vim.api.nvim_win_call(s.left_win, function()
      vim.cmd("diffoff!")
    end)
  end
  for buf in pairs(s.mapped) do
    if vim.api.nvim_buf_is_valid(buf) then
      vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
      for action, lhs in pairs(config.options.keys) do
        if lhs then
          pcall(vim.keymap.del, key_modes[action], lhs, { buffer = buf })
        end
      end
    end
  end
  s.mapped = {}
end

--- Opens or closes the diff folds to match s.show_full_file.
local function update_folds(s)
  for _, win in ipairs({ s.left_win, s.right_win }) do
    vim.wo[win].foldenable = not s.show_full_file
  end
end

--- Title that marks the quickfix list as this discussion's file list.
local function quickfix_title(s)
  return "Discussion: " .. s.label
end

--- One quickfix entry per file, with reviewed state and comment count.
local function quickfix_items(s)
  return vim.tbl_map(function(f)
    local n = comments.count(f.path, f.old_path)
    local count = n == 0 and "" or (" (%d comment%s)"):format(n, n == 1 and "" or "s")
    return { text = ("%s %s %s%s"):format(s.reviewed[f.path] and "[x]" or "[ ]", f.status, f.path, count) }
  end, s.files)
end

--- Opens the discussion tab with two diff windows and shows the current file.
function M.open(s)
  vim.cmd("tabnew")
  s.tab = vim.api.nvim_get_current_tabpage()
  vim.bo.bufhidden = "wipe"
  vim.cmd("tcd " .. vim.fn.fnameescape(s.root))
  s.right_win = vim.api.nvim_get_current_win()
  vim.cmd("leftabove vsplit")
  s.left_win = vim.api.nvim_get_current_win()
  -- Closing the tab directly skips detach().
  for _, win in ipairs({ s.left_win, s.right_win }) do
    vim.api.nvim_create_autocmd("WinClosed", {
      pattern = tostring(win),
      once = true,
      callback = function()
        reset_window(win)
      end,
    })
  end
  M.show(s, s.index)
end

--- Undoes the discussion's changes to windows and buffers, then closes its tab.
function M.close(s)
  detach(s)
  if s.tab and vim.api.nvim_tabpage_is_valid(s.tab) then
    if #vim.api.nvim_list_tabpages() == 1 then
      vim.cmd("tabnew")
    end
    vim.cmd("tabclose " .. vim.api.nvim_tabpage_get_number(s.tab))
  end
end

--- Shows file index in the diff windows.
function M.show(s, index)
  detach(s)
  s.index = index
  local left, right, diffable = buffers(s, s.files[index])
  vim.api.nvim_win_set_buf(s.left_win, left)
  vim.api.nvim_win_set_buf(s.right_win, right)

  vim.api.nvim_set_current_win(s.right_win)
  if diffable then
    for _, win in ipairs({ s.left_win, s.right_win }) do
      vim.api.nvim_win_call(win, function()
        vim.cmd("diffthis")
      end)
    end
    update_folds(s)
    vim.api.nvim_win_set_cursor(s.right_win, { 1, 0 })
    if vim.fn.diff_hlID(1, 1) == 0 then
      pcall(vim.cmd, "normal! ]c")
    end
  end

  attach(s, { left, right })
  M.render(s)
  M.refresh_files(s)
end

--- Draws the gutter signs and previews of the current discussion's comments on one side of path in buf.
function M.draw_signs(buf, path, side)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local count = vim.api.nvim_buf_line_count(buf)
  for _, c in ipairs(comments.in_file(path, side)) do
    for line = c.first, math.min(c.last, count) do
      vim.api.nvim_buf_set_extmark(buf, ns, line - 1, 0, {
        sign_text = config.options.sign,
        sign_hl_group = "DiscussSign",
        virt_text = line == c.first and { { "  " .. preview(c.body), "DiscussPreview" } } or nil,
        virt_text_pos = "eol",
      })
    end
  end
end

--- Removes the comment signs and previews from every buffer.
function M.clear_signs()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  end
end

--- Redraws comment signs and winbars for the file on screen.
function M.render(s)
  comments.use(s.git_dir)
  local file = s.files[s.index]
  for side, win in pairs({ old = s.left_win, new = s.right_win }) do
    local buf = vim.api.nvim_win_get_buf(win)
    if s.mapped[buf] then
      M.draw_signs(buf, side == "old" and file.old_path or file.path, side)
    end
  end
  winbars(s)
end

--- Switches between showing only the changes and the full file.
function M.toggle_full_file(s)
  s.show_full_file = not s.show_full_file
  update_folds(s)
end

--- Opens the file list in quickfix; <CR> shows a file in the discussion.
function M.files(s)
  vim.fn.setqflist({}, " ", { title = quickfix_title(s), items = quickfix_items(s), idx = s.index })
  vim.cmd("botright copen")
  vim.keymap.set("n", "<CR>", function()
    local line = vim.fn.line(".")
    local current = session.current
    if current and vim.fn.getqflist({ title = 0 }).title == quickfix_title(current) then
      M.show(current, line)
    else
      vim.cmd("cc " .. line)
    end
  end, { buffer = 0, desc = "Discuss: open file" })
end

--- Keeps the file list in quickfix in step, if it is the current list.
function M.refresh_files(s)
  if vim.fn.getqflist({ title = 0 }).title == quickfix_title(s) then
    vim.fn.setqflist({}, "r", { items = quickfix_items(s), idx = s.index })
  end
end

--- The lines first..last of the window's buffer, prefixed like a unified diff when the window is in diff mode.
function M.snippet(win, side, first, last)
  local lines = vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(win), first - 1, last, false)
  if not vim.wo[win].diff then
    return lines
  end
  local marker = side == "new" and "+" or "-"
  return vim.api.nvim_win_call(win, function()
    for i, line in ipairs(lines) do
      lines[i] = (vim.fn.diff_hlID(first + i - 1, 1) ~= 0 and marker or " ") .. line
    end
    return lines
  end)
end

return M
