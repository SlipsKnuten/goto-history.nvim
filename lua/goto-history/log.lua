-- The log: a record of what the plugin did, for anyone working out why.
--
-- How it behaves:
--   * Kept in memory only, never written to a file, and capped at
--     MAX_LINES lines so it cannot grow. `:GotoHistoryLog` shows it.
--   * Warnings and errors are always recorded, and also shown with
--     `vim.notify`, so they appear in Neovim's message history and in
--     LazyVim's notification history (<leader>n).
--   * Info messages are always recorded but not shown.
--   * Debug messages (every back/forward step) are only recorded after the
--     user opts in with `debug = true` in setup().
--
-- Message arguments are converted with `tostring()`, so always use `%s` in
-- the message format, never `%d` or `%q`.

local constants = require("goto-history.constants")

local M = {}

-- Local constants -----------------------------------------------------------

local MAX_LINES = 500
local TIMESTAMP_FORMAT = "%H:%M:%S"

-- Messages at this level or higher are shown to the user, not only recorded.
local NOTIFY_MIN_LEVEL = vim.log.levels.WARN

-- Printable name for each level, for example vim.log.levels.WARN -> "WARN".
local LEVEL_NAMES = {
  [vim.log.levels.DEBUG] = "DEBUG",
  [vim.log.levels.INFO] = "INFO",
  [vim.log.levels.WARN] = "WARN",
  [vim.log.levels.ERROR] = "ERROR",
}

-- State ---------------------------------------------------------------------

---@type string[] oldest first
local lines = {}
local is_debug_enabled = constants.DEFAULT_DEBUG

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

--- Add one line, dropping the oldest when the log is full.
---@param line string
local function append_line(line)
  table.insert(lines, line)
  if #lines > MAX_LINES then
    table.remove(lines, 1)
  end
end

---@param level integer
---@param summary string recorded, and shown to the user for warnings and errors
---@param details string|nil recorded below the summary, never shown
local function write(level, summary, details)
  -- A buffer line cannot contain a newline, so a message that spans several
  -- lines is split: the first line gets the timestamp, the rest are indented.
  local timestamp = os.date(TIMESTAMP_FORMAT)
  local is_first_line = true
  for summary_line in string.gmatch(summary, "[^\n]+") do
    if is_first_line then
      append_line(string.format("%s [%s] %s", timestamp, LEVEL_NAMES[level], summary_line))
      is_first_line = false
    else
      append_line("    " .. summary_line)
    end
  end

  if details ~= nil then
    for detail_line in string.gmatch(details, "[^\n]+") do
      append_line("    " .. detail_line)
    end
  end

  if level >= NOTIFY_MIN_LEVEL then
    vim.notify(constants.PLUGIN_NAME .. ": " .. summary, level)
  end
end

-- Public API ----------------------------------------------------------------

--- Turn recording of debug messages on or off. Called by setup().
---@param enable_debug boolean
function M.configure(enable_debug)
  is_debug_enabled = enable_debug
end

---@return boolean
function M.is_debug_enabled()
  return is_debug_enabled
end

--- A copy of everything recorded so far, oldest first.
---@return string[]
function M.get_lines()
  local copy = {}
  for index, line in ipairs(lines) do
    copy[index] = line
  end
  return copy
end

--- Forget everything recorded so far.
function M.clear()
  lines = {}
end

function M.debug(message, ...)
  if not is_debug_enabled then
    return
  end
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

--- Record an unexpected Lua error: a short summary for the user, and the
--- full stack trace in the log only.
---@param summary string
---@param traceback string
function M.exception(summary, traceback)
  write(vim.log.levels.ERROR, summary, traceback)
end

return M
