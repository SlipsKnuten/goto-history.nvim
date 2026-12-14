-- Helpers shared by the spec files.

local M = {}

-- Local constants -------------------------------------------------------------

local LINES_PER_BUFFER = 20

-- Buffers and jumps -----------------------------------------------------------

--- Create a named, listed buffer with LINES_PER_BUFFER lines of text.
---@param name string
---@return integer buf
function M.create_buffer(name)
  local buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(buf, name)

  local lines = {}
  for line_number = 1, LINES_PER_BUFFER do
    lines[line_number] = string.format("%s line %s", name, line_number)
  end
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modified = false
  return buf
end

--- Do what an LSP picker does on "go to definition": push the current
--- position onto the tag stack, then move to the target.
---@param buf integer
---@param line integer
function M.jump_to_definition(buf, line)
  local win = vim.api.nvim_get_current_win()
  local cursor = vim.api.nvim_win_get_cursor(win)
  local from = { vim.api.nvim_get_current_buf(), cursor[1], cursor[2] + 1, 0 }
  vim.fn.settagstack(win, { items = { { tagname = "symbol", from = from } } }, "t")
  vim.api.nvim_win_set_buf(win, buf)
  vim.api.nvim_win_set_cursor(win, { line, 0 })
end

--- Start every test from a single window showing `buf` at line 1, with an
--- empty tag stack and no forward history.
---@param buf integer
function M.reset(buf)
  vim.cmd("silent! only")
  vim.o.hidden = true
  vim.fn.settagstack(0, { items = {} }, "r")
  require("tagstack-history").clear()
  vim.api.nvim_win_set_buf(0, buf)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
end

--- Fail unless the cursor is in `buf` at `line`.
---@param buf integer
---@param line integer
function M.assert_at(buf, line)
  local current_name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(0), ":t")
  local expected_name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":t")
  local actual = current_name .. ":" .. vim.fn.line(".")
  local expected = expected_name .. ":" .. line
  assert.equals(expected, actual, "cursor position")
end

-- Notifications and logs -----------------------------------------------------

--- Replace vim.notify with a recorder. Returns the list it records into.
---@return { message: string, level: integer }[]
function M.capture_notifications()
  local notifications = {}
  local function record(message, level)
    table.insert(notifications, { message = message, level = level })
  end
  vim.notify = record
  return notifications
end

--- A fresh, empty log file path in a temporary directory.
---@return string
function M.temporary_log_file()
  local path = vim.fn.tempname() .. ".log"
  return path
end

---@param path string
---@return string contents, "" if the file does not exist
function M.read_file(path)
  local file = io.open(path, "r")
  if file == nil then
    return ""
  end
  local contents = file:read("*a")
  file:close()
  return contents
end

return M
