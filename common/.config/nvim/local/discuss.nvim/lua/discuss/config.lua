local M = {}

M.defaults = {
  -- Register :Discuss yank copies the review into.
  register = "+",
  -- Sign shown next to commented lines.
  sign = "",
  -- Globs of files to leave out of discussions; a pattern without a slash matches the file name in any folder.
  ignore = {},
  -- Keys mapped in discussion buffers only; set one to false to skip it, or keys = false for none.
  keys = {
    next_unreviewed = "]f",
    prev_unreviewed = "[f",
    next_file = "]F",
    prev_file = "[F",
    comment = "<localleader>c",
    drop_comment = "<localleader>d",
    summary = "<localleader>s",
    toggle_reviewed = "<localleader>r",
    toggle_full_file = "<localleader>e",
    files = "<localleader>f",
    next_comment = "]m",
    prev_comment = "[m",
  },
}

M.options = vim.deepcopy(M.defaults)

--- Merges user options over the defaults; keys = false turns off every key.
function M.setup(opts)
  M.options = vim.tbl_deep_extend("force", vim.deepcopy(M.defaults), opts or {})
  if M.options.keys == false then
    M.options.keys = {}
  end
end

return M
