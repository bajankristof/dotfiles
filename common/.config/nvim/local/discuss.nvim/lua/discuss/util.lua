local M = {}

--- Splits file content into lines the way Neovim reads a file: a final newline ends the last line instead of starting an empty one.
function M.split_lines(content)
  local lines = vim.split(content, "\n", { plain = true })
  if lines[#lines] == "" then
    table.remove(lines)
  end
  return lines
end

--- Reads the first size bytes of a file; the default is how much git checks to tell whether a file is binary.
function M.read_prefix(path, size)
  local f = io.open(path, "rb")
  if not f then
    return nil
  end
  local data = f:read(size or 8000)
  f:close()
  return data
end

--- Whether content contains a NUL byte, git's test for binary.
function M.is_binary(content)
  return content ~= nil and content:find("\0", 1, true) ~= nil
end

--- Escapes text for use in 'statusline'-style options such as 'winbar'.
function M.escape_statusline(text)
  return (text:gsub("%%", "%%%%"))
end

return M
