-- :checkhealth goto-history
--
-- The first place to look when something does not work. It checks the
-- things that are most often wrong: the Neovim version, whether setup() ran,
-- whether the mappings are really ours, and whether a language server that
-- can "go to definition" is running.

local config = require("goto-history.config")
local constants = require("goto-history.constants")
local log = require("goto-history.log")

local M = {}

-- Local constants -----------------------------------------------------------

local MINIMUM_NEOVIM_VERSION = "0.10"
local DEFINITION_METHOD = "textDocument/definition"

-- Helpers -------------------------------------------------------------------

local function check_neovim_version()
  if vim.fn.has("nvim-" .. MINIMUM_NEOVIM_VERSION) == 1 then
    vim.health.ok("Neovim " .. tostring(vim.version()))
  else
    vim.health.error(
      "Neovim " .. MINIMUM_NEOVIM_VERSION .. " or newer is required, this is " .. tostring(vim.version())
    )
  end
end

local function check_setup()
  if config.has_setup_run then
    vim.health.ok("setup() has been called")
  else
    vim.health.info(
      "setup() has not been called: :GotoBack and :GotoForward work, but no keys are mapped. "
        .. "With lazy.nvim, add `opts = {}` to the plugin spec."
    )
  end
end

---@param name string "back" or "forward"
---@param lhs string|false the configured key
---@param our_description string
local function check_keymap(name, lhs, our_description)
  if lhs == false then
    vim.health.info(string.format("keys.%s = false: no mapping created for going %s", name, name))
    return
  end

  local mapping = vim.fn.maparg(lhs, "n", false, true)
  if next(mapping) == nil then
    vim.health.warn(string.format("%s should go %s, but nothing is mapped to it", lhs, name))
    return
  end

  if mapping.desc == our_description then
    vim.health.ok(string.format("%s goes %s", lhs, name))
    return
  end

  local other_description = mapping.desc or mapping.rhs or "an unnamed mapping"
  vim.health.warn(
    string.format("%s should go %s, but is mapped to something else: %s", lhs, name, other_description),
    { "Choose another key with `keys = { " .. name .. " = ... }`, or remove the other mapping." }
  )
end

local function check_keymaps()
  if not config.has_setup_run then
    return
  end
  check_keymap("back", config.options.keys.back, constants.KEYMAP_DESC_BACK)
  check_keymap("forward", config.options.keys.forward, constants.KEYMAP_DESC_FORWARD)
end

---@param client vim.lsp.Client
---@return boolean
local function supports_definition(client)
  -- Neovim 0.11 turned supports_method into a method (called with `:`).
  if vim.fn.has("nvim-0.11") == 1 then
    return client:supports_method(DEFINITION_METHOD)
  end
  return client.supports_method(DEFINITION_METHOD)
end

local function check_language_servers()
  local clients = vim.lsp.get_clients()
  if #clients == 0 then
    vim.health.warn(
      "No language server is running, so there are no definition jumps to go back and forward through.",
      { "Open a file that has a language server, then run :checkhealth goto-history again." }
    )
    return
  end

  local names = {}
  for _, client in ipairs(clients) do
    if supports_definition(client) then
      table.insert(names, client.name)
    end
  end

  if #names == 0 then
    vim.health.warn("Language servers are running, but none of them can go to definition.")
  else
    vim.health.ok("Language servers that can go to definition: " .. table.concat(names, ", "))
  end
end

local function check_debug()
  if log.is_debug_enabled() then
    vim.health.info("debug = true: every back/forward step is recorded. See it with :" .. constants.COMMAND_OPEN_LOG)
  else
    vim.health.info(
      "debug = false. To record every back/forward step, set `debug = true` and see it with :"
        .. constants.COMMAND_OPEN_LOG
    )
  end
end

-- Public API ----------------------------------------------------------------

--- Called by :checkhealth goto-history.
function M.check()
  vim.health.start(constants.PLUGIN_NAME)
  check_neovim_version()
  check_setup()
  check_keymaps()
  check_language_servers()
  check_debug()
end

return M
