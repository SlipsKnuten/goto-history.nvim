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
M.PLUGIN_NAME = "goto-history"

-- Name of the autocommand group that owns all our autocommands.
M.AUGROUP_NAME = "goto_history"

-- User commands -------------------------------------------------------------

M.COMMAND_BACK = "GotoBack"
M.COMMAND_FORWARD = "GotoForward"
M.COMMAND_OPEN_LOG = "GotoHistoryLog"

-- Default options -----------------------------------------------------------

M.DEFAULT_BACK_KEY = "<M-i>"
M.DEFAULT_FORWARD_KEY = "<M-o>"
M.DEFAULT_DEBUG = false

-- Mapping descriptions, also used by :checkhealth to recognise our mappings.
M.KEYMAP_DESC_BACK = "Go back"
M.KEYMAP_DESC_FORWARD = "Go forward"

-- Tag stack -----------------------------------------------------------------

-- `gettagstack().curidx` is 1 when there is no older entry to go back to.
M.TAGSTACK_BOTTOM_INDEX = 1

-- `settagstack()` action that drops every entry above the current one and
-- then pushes the new entries. This is what a normal tag jump does.
-- See `:help settagstack()`.
M.TAGSTACK_ACTION_PUSH = "t"

return M
