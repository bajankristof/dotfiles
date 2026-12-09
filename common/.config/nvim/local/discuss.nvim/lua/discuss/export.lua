local M = {}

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

local function fence(lines)
  local longest = 0
  for _, line in ipairs(lines) do
    for run in line:gmatch("`+") do
      longest = math.max(longest, #run)
    end
  end
  return string.rep("`", math.max(3, longest + 1))
end

---@param range string
---@param list discuss.Comment[]
function M.render(range, list)
  local sorted = { unpack(list) }
  table.sort(sorted, function(a, b)
    if a.path ~= b.path then
      return a.path < b.path
    end
    return a.first < b.first
  end)

  local out = { "# Discussion", "", "`" .. (range == "" and "working tree" or range) .. "`" }
  for _, c in ipairs(sorted) do
    local f = fence(c.snippet)
    vim.list_extend(out, { "", "### " .. header(c), "", f .. "diff" })
    vim.list_extend(out, c.snippet)
    vim.list_extend(out, { f, "", c.body })
  end
  return table.concat(out, "\n")
end

return M
