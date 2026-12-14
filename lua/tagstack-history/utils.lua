-- Global utilities: small helpers that more than one module uses.
--
-- A helper that only one module needs is a local function in that module
-- instead, so it is defined right where it is used.

local constants = require("tagstack-history.constants")
local log = require("tagstack-history.log")

local M = {}

-- Local constants -----------------------------------------------------------

-- Matches the "E37: No write since last change" part of a Vim error, without
-- the "Vim(pop):" prefix that `pcall(vim.cmd, ...)` puts in front of it.
local VIM_ERROR_PATTERN = "E%d+:.*"

-- Types ---------------------------------------------------------------------

---@class tagstack_history.Location
---@field buf integer buffer number
---@field pos integer[] cursor as { line, column }: line from 1, column from 0,
---                    the same as nvim_win_get_cursor()

-- Locations -----------------------------------------------------------------

--- Where the cursor is in a window right now.
---@param win integer
---@return tagstack_history.Location
function M.get_current_location(win)
  local buf = vim.api.nvim_win_get_buf(win)
  local pos = vim.api.nvim_win_get_cursor(win)
  return { buf = buf, pos = pos }
end

--- A short, readable description for log messages, for example
--- "lua/foo.lua:12:4". Columns are shown from 1, like the editor shows them.
---@param location tagstack_history.Location
---@return string
function M.describe_location(location)
  local name = "[buffer " .. location.buf .. "]"
  if vim.api.nvim_buf_is_valid(location.buf) then
    local full_name = vim.api.nvim_buf_get_name(location.buf)
    if full_name ~= "" then
      name = vim.fn.fnamemodify(full_name, ":~:.")
    end
  end
  return string.format("%s:%s:%s", name, location.pos[1], location.pos[2] + 1)
end

--- Show a location in a window. If the buffer has become shorter since the
--- location was saved, the cursor goes to the last line instead.
---@param win integer
---@param location tagstack_history.Location
---@return boolean ok
---@return string|nil error_message
function M.show_location(win, location)
  local switched, switch_error = pcall(vim.api.nvim_win_set_buf, win, location.buf)
  if not switched then
    return false, M.clean_error_message(switch_error)
  end

  local line = location.pos[1]
  local column = location.pos[2]
  local last_line = vim.api.nvim_buf_line_count(location.buf)
  if line > last_line then
    log.debug("line %s is past the end of the buffer, using line %s", line, last_line)
    line = last_line
  end

  vim.api.nvim_win_set_cursor(win, { line, column })
  return true, nil
end

-- Tag stack -----------------------------------------------------------------

--- The tag stack's current index for a window. 1 means nothing to go back to.
---@param win integer
---@return integer
function M.get_tagstack_index(win)
  local tagstack = vim.fn.gettagstack(win)
  return tagstack.curidx
end

--- Push an entry onto a window's tag stack, the same way a tag jump would.
--- After this, `:pop` returns to `from_location`.
---@param win integer
---@param from_location tagstack_history.Location
---@param tagname string only shown by `:tags`; `:pop` does not use it
function M.push_tagstack_entry(win, from_location, tagname)
  -- The tag stack wants columns counted from 1.
  local from = { from_location.buf, from_location.pos[1], from_location.pos[2] + 1, 0 }
  local entry = { tagname = tagname, from = from }
  vim.fn.settagstack(win, { items = { entry } }, constants.TAGSTACK_ACTION_PUSH)
end

-- Errors --------------------------------------------------------------------

--- Turn an error from `pcall` into something a person can read.
---@param error_value any
---@return string
function M.clean_error_message(error_value)
  local text = tostring(error_value)
  local vim_error = string.match(text, VIM_ERROR_PATTERN)
  if vim_error ~= nil then
    return vim_error
  end
  return text
end

--- Run an Ex command without letting its error escape.
---@param command string
---@return boolean ok
---@return string|nil error_message
function M.run_command(command)
  local ok, error_value = pcall(vim.cmd, command)
  if ok then
    return true, nil
  end
  return false, M.clean_error_message(error_value)
end

--- Call a function and catch any unexpected Lua error, so that a bug in this
--- plugin produces a short notification and a logged stack trace instead of
--- a wall of red text in the middle of editing.
---@param action_name string what the user was doing, for the message
---@param fn function
---@param ... any arguments for fn
---@return boolean ok
---@return any result the first value fn returned, or nil on error
function M.call_safely(action_name, fn, ...)
  local ok, result = xpcall(fn, debug.traceback, ...)
  if ok then
    return true, result
  end

  local summary = string.format("unexpected error during %s. Details: :%s", action_name, constants.COMMAND_OPEN_LOG)
  log.exception(summary, tostring(result))
  return false, nil
end

return M
