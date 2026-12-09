return {
  dir = vim.fn.stdpath("config") .. "/local/discuss.nvim",
  name = "discuss.nvim",
  lazy = false,
  opts = {},
  keys = {
    { "<leader>dd", "<cmd>Discuss<CR>", desc = "Discuss working tree changes" },
    { "<leader>dy", "<cmd>Discuss yank!<CR>", desc = "Copy the discussion and finish it" },
  },
}
