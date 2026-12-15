if vim.g.loaded_discuss then
  return
end
vim.g.loaded_discuss = true

local group = vim.api.nvim_create_augroup("discuss", {})

--- Links the plugin's highlight groups, unless the colorscheme defines them.
local function define_highlights()
  vim.api.nvim_set_hl(0, "DiscussSign", { link = "DiagnosticInfo", default = true })
  vim.api.nvim_set_hl(0, "DiscussPreview", { link = "Comment", default = true })
end
define_highlights()

vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = define_highlights })

vim.api.nvim_create_autocmd("TabClosed", {
  group = group,
  callback = function()
    local session = package.loaded["discuss.session"]
    local s = session and session.current
    if s and not vim.api.nvim_tabpage_is_valid(s.tab) then
      require("discuss").close()
    end
  end,
})

vim.api.nvim_create_autocmd("BufWinEnter", {
  group = group,
  callback = function(args)
    require("discuss").draw_signs(args.buf)
  end,
})

vim.api.nvim_create_user_command("Discuss", function(opts)
  require("discuss").command(opts.fargs)
end, {
  nargs = "?",
  desc = "Discuss a diff: :Discuss [rev|summary|yank|yank!|close|finish]",
  complete = function(lead)
    return require("discuss").complete(lead)
  end,
})

local plugs = {
  { "next-unreviewed", "next_unreviewed", "n" },
  { "prev-unreviewed", "prev_unreviewed", "n" },
  { "next-file", "next_file", "n" },
  { "prev-file", "prev_file", "n" },
  { "comment", "comment", { "n", "x" } },
  { "drop-comment", "drop_comment", "n" },
  { "summary", "summary", "n" },
  { "toggle-reviewed", "toggle_reviewed", "n" },
  { "toggle-full-file", "toggle_full_file", "n" },
  { "files", "files", "n" },
  { "next-comment", "next_comment", "n" },
  { "prev-comment", "prev_comment", "n" },
  { "yank-and-finish", "yank_and_finish", "n" },
}

for _, plug in ipairs(plugs) do
  local name, action, modes = plug[1], plug[2], plug[3]
  vim.keymap.set(modes, "<Plug>(discuss-" .. name .. ")", function()
    require("discuss")[action]()
  end, { desc = "Discuss: " .. action })
end
