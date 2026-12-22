return {
  "ibhagwan/fzf-lua",
  event = "VeryLazy",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  config = function()
    local fzf = require("fzf-lua")

    fzf.setup {
      fzf_colors = true,
      winopts = {
        border = "rounded",
        preview = {
          border    = "rounded",
          title     = true,
          title_pos = "center",
        },
      },
      files = {
        cwd_prompt = false,
      },
      grep = {
        hidden = true,
      },
      keymap = {
        fzf = {
          ["ctrl-q"] = "select-all+accept",
          ["ctrl-f"] = "accept",
        },
      },
    }

    vim.keymap.set("n", "<leader>ff", function() fzf.files({ resume = true }) end)
    vim.keymap.set("n", "<leader>fg", function() fzf.live_grep({ resume = true }) end)
    vim.keymap.set("n", "<leader>fs", fzf.lsp_document_symbols)

    fzf.register_ui_select()
  end,
}
