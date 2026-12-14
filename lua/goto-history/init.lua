-- goto-history.nvim: go back and forward through definition jumps.
--
-- This file is the public API, the only module users should require. It
-- handles setup and catches unexpected errors; the work is done elsewhere:
--
--   constants.lua   values shared by every module
--   config.lua      default options and checking the user's options
--   log.lua         the in-memory log, and notifications
--   utils.lua       helpers shared by several modules
--   history.lua     the forward history kept for each window
--   navigation.lua  one step back, one step forward
--   health.lua      :checkhealth goto-history

local config = require("goto-history.config")
local constants = require("goto-history.constants")
local history = require("goto-history.history")
local log = require("goto-history.log")
local navigation = require("goto-history.navigation")
local utils = require("goto-history.utils")

local M = {}

-- Types ---------------------------------------------------------------------

---@class goto_history.Trail
---@field back goto_history.Location[] where back() goes, the oldest first and the next one last
---@field current goto_history.Location where the cursor is now
---@field forward goto_history.Location[] where forward() goes, the next one first

-- Local constants -----------------------------------------------------------

-- Name of the scratch buffer :GotoHistoryLog opens.
local LOG_BUFFER_NAME = "goto-history://log"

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
---@return goto_history.Location[]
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
---@return goto_history.Trail
local function build_trail(win)
  local trail = {
    back = get_back_locations(win),
    current = utils.get_current_location(win),
    forward = history.get_forward_locations(win, utils.get_tagstack_index(win)),
  }
  return trail
end

--- Wipe the log buffer if an earlier :GotoHistoryLog left one open, so the
--- new one can take its name.
local function wipe_old_log_buffer()
  local old_buffer = vim.fn.bufnr(LOG_BUFFER_NAME)
  if old_buffer ~= -1 then
    vim.api.nvim_buf_delete(old_buffer, { force = true })
  end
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
---@return goto_history.Trail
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

--- Show the log in a scratch buffer in a split. Nothing is written to disk;
--- the buffer disappears when you close it.
function M.open_log()
  local lines = log.get_lines()
  if #lines == 0 then
    local hint = "turn on `debug = true` in setup() to record every back/forward step"
    if log.is_debug_enabled() then
      hint = "debug is on; go back or forward once and try again"
    end
    vim.notify(constants.PLUGIN_NAME .. ": nothing has been logged yet (" .. hint .. ")", vim.log.levels.INFO)
    return
  end

  wipe_old_log_buffer()
  vim.cmd("split")
  local buffer = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(buffer, LOG_BUFFER_NAME)
  vim.api.nvim_buf_set_lines(buffer, 0, -1, false, lines)
  vim.bo[buffer].modifiable = false
  vim.bo[buffer].bufhidden = "wipe"
  vim.api.nvim_win_set_buf(0, buffer)
  vim.api.nvim_win_set_cursor(0, { #lines, 0 })
end

--- Configure the plugin and create its mappings.
---@param user_options? goto_history.Options
function M.setup(user_options)
  -- Problems with the options are warnings or errors, which are always
  -- shown, so it does not matter that debug is not configured yet here.
  local options = config.apply(user_options)
  log.configure(options.debug)
  config.has_setup_run = true
  log.debug("setup() called with %s", vim.inspect(user_options, { newline = " ", indent = "" }))

  remove_keymaps()
  create_keymap(options.keys.back, on_back_key, constants.KEYMAP_DESC_BACK)
  create_keymap(options.keys.forward, on_forward_key, constants.KEYMAP_DESC_FORWARD)
end

return M
