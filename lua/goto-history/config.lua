-- User options: their defaults, and checking what the user passed to setup().
--
-- A bad option never stops Neovim from starting. It is reported as an error
-- and the default value is used in its place.

local constants = require("goto-history.constants")
local log = require("goto-history.log")

local M = {}

-- Types ---------------------------------------------------------------------

---@class goto_history.Keys
---@field back string|false mapping for going back, false for none
---@field forward string|false mapping for going forward, false for none

---@class goto_history.Options
---@field keys goto_history.Keys
---@field debug boolean record every back/forward step in the log

-- Local constants -----------------------------------------------------------

local KNOWN_OPTIONS = { "keys", "debug" }
local KNOWN_KEY_OPTIONS = { "back", "forward" }

-- Helpers -------------------------------------------------------------------

---@return goto_history.Options
local function create_defaults()
  local defaults = {
    keys = {
      back = constants.DEFAULT_BACK_KEY,
      forward = constants.DEFAULT_FORWARD_KEY,
    },
    debug = constants.DEFAULT_DEBUG,
  }
  return defaults
end

---@param list string[]
---@param value any
---@return boolean
local function list_contains(list, value)
  for _, item in ipairs(list) do
    if item == value then
      return true
    end
  end
  return false
end

--- Warn about any option name we do not recognise, usually a typo.
---@param user_table table
---@param known_names string[]
---@param prefix string shown before the name, for example "keys."
local function warn_about_unknown_options(user_table, known_names, prefix)
  for name, _ in pairs(user_table) do
    if not list_contains(known_names, name) then
      log.warn("unknown option '%s%s' was ignored", prefix, name)
    end
  end
end

---@param value any
---@return boolean
local function is_valid_key(value)
  if value == false then
    return true
  end
  if type(value) == "string" and value ~= "" then
    return true
  end
  return false
end

---@param user_keys any
---@param options goto_history.Options the options being built, changed in place
local function apply_keys(user_keys, options)
  if user_keys == nil then
    return
  end
  if type(user_keys) ~= "table" then
    log.error("option 'keys' must be a table, got %s. Using the default keys", type(user_keys))
    return
  end

  warn_about_unknown_options(user_keys, KNOWN_KEY_OPTIONS, "keys.")

  for _, name in ipairs(KNOWN_KEY_OPTIONS) do
    local value = user_keys[name]
    if value ~= nil then
      if is_valid_key(value) then
        options.keys[name] = value
      else
        log.error("option 'keys.%s' must be a key string or false, got %s. Using the default", name, vim.inspect(value))
      end
    end
  end
end

---@param user_debug any
---@param options goto_history.Options
local function apply_debug(user_debug, options)
  if user_debug == nil then
    return
  end
  if type(user_debug) ~= "boolean" then
    log.error("option 'debug' must be true or false, got %s. Using false", vim.inspect(user_debug))
    return
  end
  options.debug = user_debug
end

-- Public API ----------------------------------------------------------------

--- The options in use. Read this; do not change it directly.
---@type goto_history.Options
M.options = create_defaults()

--- Whether setup() has been called, for :checkhealth.
M.has_setup_run = false

--- Check the user's options, fill in defaults for anything missing or wrong,
--- and make the result the options in use.
---@param user_options any whatever was passed to setup()
---@return goto_history.Options
function M.apply(user_options)
  local options = create_defaults()

  if user_options == nil then
    M.options = options
    return options
  end

  if type(user_options) ~= "table" then
    log.error("setup() expects a table of options, got %s. Using the defaults", type(user_options))
    M.options = options
    return options
  end

  warn_about_unknown_options(user_options, KNOWN_OPTIONS, "")
  apply_keys(user_options.keys, options)
  apply_debug(user_options.debug, options)

  M.options = options
  return options
end

return M
