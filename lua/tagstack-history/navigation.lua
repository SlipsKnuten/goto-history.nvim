-- The two moves this plugin makes: one step back and one step forward.
--
-- Each function returns true if the cursor moved and false if it did not.
-- "Nothing to go back to" is normal and only logged at debug level. A move
-- that should have worked but failed (for example `:pop` refusing to leave a
-- modified buffer) is logged as a warning, so the user sees why.

local constants = require("tagstack-history.constants")
local history = require("tagstack-history.history")
local log = require("tagstack-history.log")
local utils = require("tagstack-history.utils")

local M = {}

-- Local constants -----------------------------------------------------------

-- Ex command that goes back one tag stack entry.
local POP_COMMAND = "pop"

-- Sets the ' mark, so <C-o> can still return across a forward jump.
local SET_JUMPLIST_MARK_COMMAND = "normal! m'"

-- Public API ----------------------------------------------------------------

---@return boolean moved
function M.step_back()
  local win = vim.api.nvim_get_current_win()
  local index_before = utils.get_tagstack_index(win)

  -- 1. Is there anywhere to go back to?
  if index_before <= constants.TAGSTACK_BOTTOM_INDEX then
    log.debug("back: window %s is at the bottom of the tag stack", win)
    return false
  end

  -- 2. Note where we are, so forward can bring us back here.
  local here = utils.get_current_location(win)

  -- 3. Go back.
  local ok, error_message = utils.run_command(POP_COMMAND)
  if not ok then
    log.warn("could not go back: %s", error_message)
    return false
  end

  -- 4. Remember the spot we left.
  local index_after = utils.get_tagstack_index(win)
  history.remember(win, index_before, here, index_after)

  local now = utils.get_current_location(win)
  log.debug(
    "back: %s -> %s (tag stack %s -> %s)",
    utils.describe_location(here),
    utils.describe_location(now),
    index_before,
    index_after
  )
  return true
end

---@return boolean moved
function M.step_forward()
  local win = vim.api.nvim_get_current_win()
  local index_before = utils.get_tagstack_index(win)

  -- 1. Is there anywhere to go forward to?
  local target = history.get_next(win, index_before)
  if target == nil then
    log.debug("forward: window %s has no forward history", win)
    return false
  end

  -- 2. The buffer may have been deleted since we went back.
  if not vim.api.nvim_buf_is_valid(target.buf) then
    log.info("forward: buffer %s was deleted, dropping the forward history", target.buf)
    history.clear(win)
    return false
  end

  -- 3. Note where we are and the word under the cursor, before moving.
  local here = utils.get_current_location(win)
  local tagname = vim.fn.expand("<cword>")

  -- 4. Go forward.
  vim.cmd(SET_JUMPLIST_MARK_COMMAND)
  local ok, error_message = utils.show_location(win, target)
  if not ok then
    log.warn("could not go forward: %s", error_message)
    return false
  end

  -- 5. Push the spot we left onto the tag stack, so going back returns there.
  utils.push_tagstack_entry(win, here, tagname)
  local index_after = utils.get_tagstack_index(win)
  history.consume_next(win, index_after)

  log.debug(
    "forward: %s -> %s (tag stack %s -> %s)",
    utils.describe_location(here),
    utils.describe_location(target),
    index_before,
    index_after
  )
  return true
end

return M
