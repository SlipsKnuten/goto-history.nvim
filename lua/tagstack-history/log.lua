-- Logging, for anyone trying to work out what the plugin did and why.
--
-- How it behaves:
--   * Every message at or above the configured level is appended to a log
--     file. `:TagstackLog` opens it.
--   * Warnings and errors are also shown with `vim.notify`, because they mean
--     something the user asked for did not happen.
--   * Set `log_level = "debug"` in setup() to record every back/forward step.
--
-- Message arguments are converted with `tostring()`, so always use `%s` in
-- the message format, never `%d` or `%q`.

local constants = require("tagstack-history.constants")

local M = {}

-- Local constants -----------------------------------------------------------

local TIMESTAMP_FORMAT = "%Y-%m-%d %H:%M:%S"

-- Messages at this level or higher are shown to the user, not only written
-- to the file.
local NOTIFY_MIN_LEVEL = vim.log.levels.WARN

-- State ---------------------------------------------------------------------

local current_level = constants.LOG_LEVELS[constants.DEFAULT_LOG_LEVEL]
local log_file_path = vim.fn.stdpath("log") .. "/" .. constants.LOG_FILE_NAME

-- If the log file cannot be written we tell the user once, not on every
-- message.
local has_reported_file_error = false

-- Numeric level -> printable name, for example 3 -> "WARN".
local level_names = {}
for name, level in pairs(constants.LOG_LEVELS) do
  level_names[level] = string.upper(name)
end

-- Helpers -------------------------------------------------------------------

---@param message string
---@param ... any
---@return string
local function format_message(message, ...)
  local argument_count = select("#", ...)
  if argument_count == 0 then
    return message
  end

  local arguments = {}
  for index = 1, argument_count do
    local value = select(index, ...)
    arguments[index] = tostring(value)
  end
  return string.format(message, unpack(arguments, 1, argument_count))
end

---@param line string
local function append_to_file(line)
  local file, open_error = io.open(log_file_path, "a")
  if file == nil then
    if not has_reported_file_error then
      has_reported_file_error = true
      local warning = string.format("%s: cannot write log file: %s", constants.PLUGIN_NAME, tostring(open_error))
      vim.notify(warning, vim.log.levels.WARN)
    end
    return
  end

  file:write(line, "\n")
  file:close()
end

---@param level integer
---@param summary string shown to the user and written to the file
---@param details string|nil written to the file only, below the summary
local function write(level, summary, details)
  if level < current_level then
    return
  end

  local timestamp = os.date(TIMESTAMP_FORMAT)
  local line = string.format("%s [%s] %s", timestamp, level_names[level], summary)
  if details ~= nil then
    line = line .. "\n" .. details
  end
  append_to_file(line)

  if level >= NOTIFY_MIN_LEVEL then
    vim.notify(constants.PLUGIN_NAME .. ": " .. summary, level)
  end
end

-- Public API ----------------------------------------------------------------

--- Set how much is logged and where. Called by setup().
---@param level_name string a key of constants.LOG_LEVELS
---@param file_path string|nil nil keeps the default location
function M.configure(level_name, file_path)
  current_level = constants.LOG_LEVELS[level_name]
  if file_path ~= nil then
    log_file_path = file_path
  end
  has_reported_file_error = false
end

---@return string
function M.get_file_path()
  return log_file_path
end

---@return string
function M.get_level_name()
  return string.lower(level_names[current_level])
end

function M.debug(message, ...)
  write(vim.log.levels.DEBUG, format_message(message, ...))
end

function M.info(message, ...)
  write(vim.log.levels.INFO, format_message(message, ...))
end

function M.warn(message, ...)
  write(vim.log.levels.WARN, format_message(message, ...))
end

function M.error(message, ...)
  write(vim.log.levels.ERROR, format_message(message, ...))
end

--- Log an unexpected Lua error: a short summary for the user, and the full
--- stack trace in the log file only.
---@param summary string
---@param traceback string
function M.exception(summary, traceback)
  write(vim.log.levels.ERROR, summary, traceback)
end

return M
