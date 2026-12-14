-- The forward history: where to go when the user presses "forward".
--
-- Why this exists
-- ---------------
-- The tag stack only remembers where each jump came *from*. That is enough to
-- go back (`:pop`), but not to go forward again: `:tag` would look the symbol
-- up again by name instead of returning to the exact spot you left.
--
-- So every time we go back, we remember the spot we left. Forward then takes
-- the most recent remembered spot.
--
-- When the history is thrown away
-- -------------------------------
-- Each window's history is tied to the tag stack index it was made at. If the
-- index is different the next time we look, the user has made a new jump
-- since going back, so the remembered spots no longer lead anywhere sensible.
-- Like a browser, we then drop the forward history.
--
-- Histories are also dropped when their window closes.

local constants = require("tagstack-history.constants")
local log = require("tagstack-history.log")
local utils = require("tagstack-history.utils")

local M = {}

-- Types ---------------------------------------------------------------------

---@class tagstack_history.WindowHistory
---@field tagstack_index integer the tag stack index this history is valid at
---@field locations tagstack_history.Location[] spots to go forward to, the next one last

-- State ---------------------------------------------------------------------

---@type table<integer, tagstack_history.WindowHistory>
local histories_by_window = {}

local is_window_cleanup_enabled = false

-- Helpers -------------------------------------------------------------------

--- The window's history, but only if it is still valid at this tag stack
--- index. An out-of-date history is dropped.
---@param win integer
---@param tagstack_index integer
---@return tagstack_history.WindowHistory|nil
local function get_valid_history(win, tagstack_index)
  local history = histories_by_window[win]
  if history == nil then
    return nil
  end

  if history.tagstack_index ~= tagstack_index then
    log.debug(
      "window %s: tag stack moved from %s to %s since going back, dropping forward history",
      win,
      history.tagstack_index,
      tagstack_index
    )
    histories_by_window[win] = nil
    return nil
  end

  return history
end

---@param args { match: string }
local function on_window_closed(args)
  local win = tonumber(args.match)
  if win ~= nil and histories_by_window[win] ~= nil then
    histories_by_window[win] = nil
    log.debug("window %s closed, dropped its forward history", win)
  end
end

-- Public API ----------------------------------------------------------------

--- Remember a spot we just went back from.
---@param win integer
---@param index_before integer tag stack index before going back
---@param location tagstack_history.Location the spot we left
---@param index_after integer tag stack index after going back
function M.remember(win, index_before, location, index_after)
  local history = get_valid_history(win, index_before)
  if history == nil then
    history = { tagstack_index = index_before, locations = {} }
    histories_by_window[win] = history
  end

  table.insert(history.locations, location)
  history.tagstack_index = index_after
  log.debug("window %s: remembered %s for going forward", win, utils.describe_location(location))
end

--- The spot to go forward to, or nil if there is none.
---@param win integer
---@param tagstack_index integer the window's current tag stack index
---@return tagstack_history.Location|nil
function M.get_next(win, tagstack_index)
  local history = get_valid_history(win, tagstack_index)
  if history == nil then
    return nil
  end

  local count = #history.locations
  if count == 0 then
    return nil
  end
  return history.locations[count]
end

--- We have gone forward: forget that spot, and move the history to the new
--- tag stack index.
---@param win integer
---@param new_tagstack_index integer
function M.consume_next(win, new_tagstack_index)
  local history = histories_by_window[win]
  if history == nil then
    return
  end

  table.remove(history.locations)
  history.tagstack_index = new_tagstack_index
end

--- The spots forward would visit, the next one first. Only reads: unlike
--- get_next(), an out-of-date history is not dropped here.
---@param win integer
---@param tagstack_index integer the window's current tag stack index
---@return tagstack_history.Location[]
function M.get_forward_locations(win, tagstack_index)
  local locations = {}
  local history = histories_by_window[win]
  if history == nil or history.tagstack_index ~= tagstack_index then
    return locations
  end

  for index = #history.locations, 1, -1 do
    table.insert(locations, history.locations[index])
  end
  return locations
end

--- Forget the forward history of one window.
---@param win integer
function M.clear(win)
  histories_by_window[win] = nil
end

--- Drop each window's history when the window closes. Safe to call twice.
function M.enable_window_cleanup()
  if is_window_cleanup_enabled then
    return
  end
  is_window_cleanup_enabled = true

  local group = vim.api.nvim_create_augroup(constants.AUGROUP_NAME, { clear = true })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = group,
    callback = on_window_closed,
    desc = "Drop the forward history of a closed window",
  })
end

return M
