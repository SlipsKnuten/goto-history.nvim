-- User options: their defaults, and checking what the user passed to setup().
--
-- A bad option never stops Neovim from starting. It is reported as an error
-- and the default value is used in its place.

local constants = require("tagstack-history.constants")
local log = require("tagstack-history.log")

local M = {}

-- Types ---------------------------------------------------------------------

---@class tagstack_history.Keys
---@field back string|false mapping for going back, false for none
---@field forward string|false mapping for going forward, false for none

---@class tagstack_history.Options
---@field keys tagstack_history.Keys
---@field log_level "debug"|"info"|"warn"|"error"|"off"
---@field log_file string|nil path of the log file, nil for the default

-- Local constants -----------------------------------------------------------

local KNOWN_OPTIONS = { "keys", "log_level", "log_file" }
local KNOWN_KEY_OPTIONS = { "back", "forward" }

-- Helpers -------------------------------------------------------------------

---@return tagstack_history.Options
local function create_defaults()
  local defaults = {
    keys = {
      back = constants.DEFAULT_BACK_KEY,
      forward = constants.DEFAULT_FORWARD_KEY,
    },
    log_level = constants.DEFAULT_LOG_LEVEL,
    log_file = nil,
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
---@param options tagstack_history.Options the options being built, changed in place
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

---@param user_level any
---@param options tagstack_history.Options
local function apply_log_level(user_level, options)
  if user_level == nil then
    return
  end
  if constants.LOG_LEVELS[user_level] == nil then
    log.error(
      "option 'log_level' must be one of debug, info, warn, error, off; got %s. Using '%s'",
      vim.inspect(user_level),
      constants.DEFAULT_LOG_LEVEL
    )
    return
  end
  options.log_level = user_level
end

---@param user_file any
---@param options tagstack_history.Options
local function apply_log_file(user_file, options)
  if user_file == nil then
    return
  end
  if type(user_file) ~= "string" or user_file == "" then
    log.error("option 'log_file' must be a file path, got %s. Using the default", vim.inspect(user_file))
    return
  end
  options.log_file = vim.fn.expand(user_file)
end

-- Public API ----------------------------------------------------------------

--- The options in use. Read this; do not change it directly.
---@type tagstack_history.Options
M.options = create_defaults()

--- Check the user's options, fill in defaults for anything missing or wrong,
--- and make the result the options in use.
---@param user_options any whatever was passed to setup()
---@return tagstack_history.Options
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
  apply_log_level(user_options.log_level, options)
  apply_log_file(user_options.log_file, options)

  M.options = options
  return options
end

return M
