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
  },
}
