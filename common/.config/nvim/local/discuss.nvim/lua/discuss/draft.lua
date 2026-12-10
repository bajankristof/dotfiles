local M = {}

--- The buffer with this name, if one exists.
local function find(name)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_get_name(buf) == name then
      return buf
    end
  end
end

--- Opens a floating markdown buffer that only reports its text on :w.
---@param opts { name: string, title: string, body: string?, on_write: fun(body: string?) }
function M.open(opts)
  local buf = find(opts.name)
  if buf then
    local win = vim.fn.bufwinid(buf)
    if win ~= -1 then
      vim.api.nvim_set_current_win(win)
      return
    end
    vim.api.nvim_buf_delete(buf, { force = true })
  end

  buf = vim.api.nvim_create_buf(false, false)
  vim.api.nvim_buf_set_name(buf, opts.name)
  if opts.body then
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(opts.body, "\n", { plain = true }))
  end
  vim.bo[buf].buftype = "acwrite"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = "markdown"
  vim.bo[buf].modified = false

  vim.api.nvim_create_autocmd("BufWriteCmd", {
    buffer = buf,
    callback = function()
      local body = vim.trim(table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n"))
      opts.on_write(body ~= "" and body or nil)
      vim.bo[buf].modified = false
    end,
  })

  local origin = vim.api.nvim_get_current_win()
  local view = vim.fn.winsaveview()
  local width = math.min(80, vim.o.columns - 4)
  local height = math.min(12, vim.o.lines - 4)
  local float = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2),
    col = math.floor((vim.o.columns - width) / 2),
    -- A title needs a border, and 'winborder' is empty by default.
    border = vim.o.winborder == "" and "rounded" or nil,
    title = " " .. opts.title .. " ",
    title_pos = "center",
  })
  vim.wo[float].wrap = true
  vim.wo[float].linebreak = true

  vim.api.nvim_create_autocmd("WinClosed", {
    pattern = tostring(float),
    once = true,
    callback = function()
      if vim.api.nvim_get_current_win() ~= float then
        return
      end
      -- Neovim may return focus to the other diff window, whose cursor sits somewhere else.
      vim.schedule(function()
        if vim.api.nvim_win_is_valid(origin) then
          vim.api.nvim_set_current_win(origin)
          vim.fn.winrestview(view)
        end
      end)
    end,
  })

  if not opts.body then
    vim.cmd.startinsert()
  end
end

return M
