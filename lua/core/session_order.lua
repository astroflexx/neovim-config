-- session_order.lua: make a saved session restore the bufferline tabs in
-- the order they were shown.
--
-- :mksession writes one `badd` per buffer in buffer-number order, and on
-- load the buffers get fresh numbers in that order, which is what bufferline
-- sorts by. tab order and buffer numbers drift apart, though: <leader>x's
-- :bdelete keeps a buffer's old number for when it's reopened, and
-- telescope's place_tab_after moves tabs around. so after each save,
-- rewrite the `badd` lines into the visible tab order.

local M = {}

local function tab_order()
  local ok, state = pcall(require, "bufferline.state")
  if not ok or not state.components then
    return nil
  end
  local rank = {}
  for i, c in ipairs(state.components) do
    rank[vim.api.nvim_buf_get_name(c.id)] = i
  end
  return rank
end

function M.apply()
  local rank = tab_order()
  local file = require("persistence").current()
  if not rank or vim.fn.filereadable(file) == 0 then
    return
  end

  local lines = vim.fn.readfile(file)
  local slots, badds = {}, {}
  for i, line in ipairs(lines) do
    local path = line:match("^badd %+%d+ (.+)$")
    if path then
      -- undo fnameescape and expand ~ / cwd-relative paths
      path = vim.fn.fnamemodify(path:gsub("\\(.)", "%1"), ":p")
      table.insert(slots, i)
      table.insert(badds, { line = line, rank = rank[path] or math.huge, i = i })
    end
  end

  -- stable: buffers bufferline doesn't show keep their relative order, last
  table.sort(badds, function(a, b)
    if a.rank ~= b.rank then
      return a.rank < b.rank
    end
    return a.i < b.i
  end)
  for k, slot in ipairs(slots) do
    lines[slot] = badds[k].line
  end
  vim.fn.writefile(lines, file)
end

return M
