-- Global constants: values that more than one module needs.
--
-- Convention used throughout this plugin:
--   * A value used by several files lives here, in UPPER_SNAKE_CASE.
--   * A value used by one file only is a local UPPER_SNAKE_CASE constant at
--     the top of that file, so you can see it next to the code that uses it.
--
-- Nothing in this table is changed at runtime. User-facing settings that can
-- change live in `config.lua`; only their default values come from here.

local M = {}

-- Identity ------------------------------------------------------------------

-- Prefix for every notification, and the base name for files we create.
M.PLUGIN_NAME = "tagstack-history"

-- Name of the autocommand group that owns all our autocommands.
M.AUGROUP_NAME = "tagstack_history"

-- User commands -------------------------------------------------------------

M.COMMAND_BACK = "TagstackBack"
M.COMMAND_FORWARD = "TagstackForward"
M.COMMAND_OPEN_LOG = "TagstackLog"

-- Default options -----------------------------------------------------------

M.DEFAULT_BACK_KEY = "<M-i>"
M.DEFAULT_FORWARD_KEY = "<M-o>"
M.DEFAULT_LOG_LEVEL = "warn"
M.LOG_FILE_NAME = "tagstack-history.log"

-- Logging -------------------------------------------------------------------

-- The names a user may give as `log_level`, and the numeric level each one
-- stands for. Messages below the chosen level are ignored.
M.LOG_LEVELS = {
  debug = vim.log.levels.DEBUG,
  info = vim.log.levels.INFO,
  warn = vim.log.levels.WARN,
  error = vim.log.levels.ERROR,
  off = vim.log.levels.OFF,
}

-- Tag stack -----------------------------------------------------------------

-- `gettagstack().curidx` is 1 when there is no older entry to go back to.
M.TAGSTACK_BOTTOM_INDEX = 1

-- `settagstack()` action that drops every entry above the current one and
-- then pushes the new entries. This is what a normal tag jump does.
-- See `:help settagstack()`.
M.TAGSTACK_ACTION_PUSH = "t"

return M
