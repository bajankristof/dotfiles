return {
  dir = vim.fn.stdpath("config") .. "/local/discuss.nvim",
  name = "discuss.nvim",
  lazy = false,
  opts = {
    ignore = { "*.lock", "go.sum", "package-lock.json", "pnpm-lock.yaml" },
  },
  keys = {
    { "<leader>dd", "<cmd>Discuss<CR>", desc = "Discuss working tree changes" },
    { "<leader>dy", "<cmd>Discuss yank!<CR>", desc = "Copy the discussion and finish it" },
    { "<leader>dx", "<cmd>Discuss finish<CR>", desc = "Finish the discussion" },
    { "<localleader>c", function() require("discuss").comment() end, mode = { "n", "x" }, desc = "Comment on the code" },
    { "<localleader>d", function() require("discuss").drop_comment() end, desc = "Drop the comment" },
    { "<localleader>s", function() require("discuss").summary() end, desc = "Write the discussion summary" },
    { "]m", function() require("discuss").next_comment() end, desc = "Next discussion comment" },
    { "[m", function() require("discuss").prev_comment() end, desc = "Previous discussion comment" },
  },
}
