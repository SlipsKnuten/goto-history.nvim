-- tagstack-history.nvim: go back and forward through definition jumps.
--
-- This file is the public API, the only module users should require. It
-- handles setup and catches unexpected errors; the work is done elsewhere:
--
--   constants.lua   values shared by every module
--   config.lua      default options and checking the user's options
--   log.lua         log file and notifications
--   utils.lua       helpers shared by several modules
--   history.lua     the forward history kept for each window
--   navigation.lua  one step back, one step forward

local config = require("tagstack-history.config")
local history = require("tagstack-history.history")
local log = require("tagstack-history.log")
local navigation = require("tagstack-history.navigation")
local utils = require("tagstack-history.utils")

local M = {}

-- Types ---------------------------------------------------------------------

---@class tagstack_history.Trail
---@field back tagstack_history.Location[] where back() goes, the oldest first and the next one last
---@field current tagstack_history.Location where the cursor is now
---@field forward tagstack_history.Location[] where forward() goes, the next one first

-- State ---------------------------------------------------------------------

-- Mappings created by the last setup() call, so a second call can remove
-- them before creating new ones.
---@type string[]
local active_keymaps = {}

-- Helpers -------------------------------------------------------------------

---@param count integer|nil
---@return integer
local function normalize_count(count)
  if count == nil or count < 1 then
    return 1
  end
  return count
end

local function on_back_key()
  M.back(vim.v.count1)
end

local function on_forward_key()
  M.forward(vim.v.count1)
end

local function remove_keymaps()
  for _, lhs in ipairs(active_keymaps) do
    pcall(vim.keymap.del, "n", lhs)
  end
  active_keymaps = {}
end

---@param lhs string|false
---@param callback function
---@param description string
local function create_keymap(lhs, callback, description)
  if lhs == false then
    return
  end
  vim.keymap.set("n", lhs, callback, { desc = description })
  table.insert(active_keymaps, lhs)
  log.debug("mapped %s to '%s'", lhs, description)
end

local function back_steps(count)
  local steps_taken = 0
  for _ = 1, count do
    local moved = navigation.step_back()
    if not moved then
      break
    end
    steps_taken = steps_taken + 1
  end
  return steps_taken
end

local function forward_steps(count)
  local steps_taken = 0
  for _ = 1, count do
    local moved = navigation.step_forward()
    if not moved then
      break
    end
    steps_taken = steps_taken + 1
  end
  return steps_taken
end

--- Where back() would go, the oldest first: the spot each jump below the
--- current tag stack index came from.
---@param win integer
---@return tagstack_history.Location[]
local function get_back_locations(win)
  local tagstack = vim.fn.gettagstack(win)
  local locations = {}
  for index = 1, tagstack.curidx - 1 do
    local from = tagstack.items[index].from
    local buf = from[1]
    if buf == 0 then
      buf = vim.api.nvim_win_get_buf(win) -- 0 means the window's own buffer
    end
    -- The tag stack counts columns from 1, Location from 0.
    table.insert(locations, { buf = buf, pos = { from[2], from[3] - 1 } })
  end
  return locations
end

---@param win integer
---@return tagstack_history.Trail
local function build_trail(win)
  local trail = {
    back = get_back_locations(win),
    current = utils.get_current_location(win),
    forward = history.get_forward_locations(win, utils.get_tagstack_index(win)),
  }
  return trail
end

-- Start-up ------------------------------------------------------------------

history.enable_window_cleanup()

-- Public API ----------------------------------------------------------------

--- Go back to where the last definition/reference jump came from.
---@param count? integer how many steps, default 1
---@return integer steps_taken
function M.back(count)
  local steps = normalize_count(count)
  local ok, steps_taken = utils.call_safely("back", back_steps, steps)
  if not ok then
    return 0
  end
  return steps_taken
end

--- Go forward again after back().
---@param count? integer how many steps, default 1
---@return integer steps_taken
function M.forward(count)
  local steps = normalize_count(count)
  local ok, steps_taken = utils.call_safely("forward", forward_steps, steps)
  if not ok then
    return 0
  end
  return steps_taken
end

--- Forget the forward history of a window.
---@param win? integer default: the current window
function M.clear(win)
  local target_win = win
  if target_win == nil then
    target_win = vim.api.nvim_get_current_win()
  end
  history.clear(target_win)
end

--- The jumps you can go back and forward through in a window, for example to
--- show `#trail.back` and `#trail.forward` in a statusline.
---@param win? integer default: the current window
---@return tagstack_history.Trail
function M.get_trail(win)
  local target_win = win
  if target_win == nil or target_win == 0 then
    target_win = vim.api.nvim_get_current_win()
  end

  local ok, trail = utils.call_safely("get_trail", build_trail, target_win)
  if not ok then
    return { back = {}, current = utils.get_current_location(target_win), forward = {} }
  end
  return trail
end

--- Open the log file in a split.
function M.open_log()
  local path = log.get_file_path()
  if vim.fn.filereadable(path) == 0 then
    local message =
      string.format("nothing has been logged yet (log level is '%s'). Log file: %s", log.get_level_name(), path)
    vim.notify("tagstack-history: " .. message, vim.log.levels.INFO)
    return
  end
  vim.cmd("split " .. vim.fn.fnameescape(path))
end

--- Configure the plugin and create its mappings.
---@param user_options? tagstack_history.Options
function M.setup(user_options)
  -- Options are checked before logging is configured, so problems with them
  -- are reported at the default level ("warn"), which always shows errors.
  -- Everything after this line uses the user's own log level and file.
  local options = config.apply(user_options)
  log.configure(options.log_level, options.log_file)
  log.debug("setup() called with %s", vim.inspect(user_options))

  remove_keymaps()
  create_keymap(options.keys.back, on_back_key, "Tagstack back")
  create_keymap(options.keys.forward, on_forward_key, "Tagstack forward")
end

return M
