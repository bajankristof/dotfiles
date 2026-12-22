vim.lsp.log.set_level("off")
vim.keymap.set("n", "<leader>/", vim.lsp.buf.hover)
vim.keymap.set("n", "<leader>cf", vim.lsp.buf.format)
vim.keymap.set("n", "<leader>e", vim.diagnostic.open_float)
