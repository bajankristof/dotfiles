local M = {}

--- Heading of a comment: a Claude Code mention for new lines, plain text for removed ones.
local function header(c)
  local short = c.rev and c.rev:sub(1, 7)
  if c.side == "old" then
    local what = c.first == c.last and ("removed line %d"):format(c.first)
      or ("removed lines %d-%d"):format(c.first, c.last)
    return ("%s (%s at %s)"):format(c.path, what, short)
  end

  local lines = c.first == c.last and ("L%d"):format(c.first) or ("L%d-%d"):format(c.first, c.last)
  local ref = c.path .. "#" .. lines
  -- Claude Code only parses mentions of paths with spaces in their quoted form.
  ref = c.path:find(" ") and ('@"%s"'):format(ref) or "@" .. ref
  if not c.real and short then
    ref = ref .. " (at " .. short .. ")"
  end
  return ref
end

-- The mention already points the agent at the full range, so a long snippet only needs its ends.
local LINES_PER_END = 10

--- Keeps the first and last lines of a long snippet, with a count of what was cut.
local function shorten(lines)
  if #lines <= 2 * LINES_PER_END then
    return lines
  end
  local out = vim.list_slice(lines, 1, LINES_PER_END)
  out[#out + 1] = (" … %d lines …"):format(#lines - 2 * LINES_PER_END)
  return vim.list_extend(out, vim.list_slice(lines, #lines - LINES_PER_END + 1))
end

--- A code fence longer than any backtick run in lines.
local function fence(lines)
  local longest = 0
  for _, line in ipairs(lines) do
    for run in line:gmatch("`+") do
      longest = math.max(longest, #run)
    end
  end
  return string.rep("`", math.max(3, longest + 1))
end

---@param label string Human-readable range.
---@param list discuss.Comment[]
---@param summary string? Comment about the changes as a whole, placed before the others.
function M.render(label, list, summary)
  local sorted = { unpack(list) }
  table.sort(sorted, function(a, b)
    if a.path ~= b.path then
      return a.path < b.path
    end
    return a.first < b.first
  end)

  local out = { "# Discussion", "", "`" .. label .. "`" }
  if summary then
    vim.list_extend(out, { "", summary })
  end
  for _, c in ipairs(sorted) do
    local snippet = shorten(c.snippet)
    local f = fence(snippet)
    vim.list_extend(out, { "", "### " .. header(c), "", f .. (c.language or "diff") })
    vim.list_extend(out, snippet)
    vim.list_extend(out, { f, "", c.body })
  end
  return table.concat(out, "\n")
end

return M
