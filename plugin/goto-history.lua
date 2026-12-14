-- Runs once at start-up. Only creates the user commands; the Lua modules are
-- loaded the first time a command is used.

if vim.g.loaded_goto_history then
  return
end
vim.g.loaded_goto_history = true

local constants = require("goto-history.constants")

---@param args { count: integer }
local function run_back(args)
  require("goto-history").back(args.count)
end

---@param args { count: integer }
local function run_forward(args)
  require("goto-history").forward(args.count)
end

local function run_open_log()
  require("goto-history").open_log()
end

vim.api.nvim_create_user_command(constants.COMMAND_BACK, run_back, {
  count = true,
  desc = "Go back through definition/reference jumps",
})

vim.api.nvim_create_user_command(constants.COMMAND_FORWARD, run_forward, {
  count = true,
  desc = "Go forward through definition/reference jumps",
})

vim.api.nvim_create_user_command(constants.COMMAND_OPEN_LOG, run_open_log, {
  desc = "Open the goto-history log file",
})
