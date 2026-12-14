-- :checkhealth goto-history: what health.lua reports in each situation.

local goto_history = require("goto-history")
local helpers = require("helpers")

--- Run the health check and return what it reported, one line per message.
--- The vim.health functions are replaced with recorders, because the
--- :checkhealth report buffer is filled asynchronously on newer Neovim.
---@return string
local function run_checkhealth()
  local report = {}
  local original = {}
  for _, kind in ipairs({ "start", "ok", "info", "warn", "error" }) do
    original[kind] = vim.health[kind]
    vim.health[kind] = function(message)
      table.insert(report, kind .. ": " .. message)
    end
  end

  local ok, problem = pcall(require("goto-history.health").check)

  for kind, fn in pairs(original) do
    vim.health[kind] = fn
  end
  if not ok then
    error(problem)
  end
  return table.concat(report, "\n")
end

describe(":checkhealth goto-history", function()
  before_each(function()
    helpers.capture_notifications()
  end)

  it("explains how to set up when setup() has not run", function()
    local report = run_checkhealth()
    assert.contains(report, "setup() has not been called")
    assert.contains(report, "opts = {}")
  end)

  it("reports the Neovim version, setup and both default keys", function()
    goto_history.setup()
    local report = run_checkhealth()
    assert.contains(report, "Neovim ")
    assert.contains(report, "setup() has been called")
    assert.contains(report, "<M-i> goes back")
    assert.contains(report, "<M-o> goes forward")
  end)

  it("warns when another mapping took one of our keys", function()
    goto_history.setup()
    vim.keymap.set("n", "<M-i>", "<Nop>", { desc = "Something else" })

    local report = run_checkhealth()
    assert.contains(report, "<M-i> should go back, but is mapped to something else: Something else")
  end)

  it("explains a key turned off with false", function()
    goto_history.setup({ keys = { forward = false } })
    local report = run_checkhealth()
    assert.contains(report, "keys.forward = false")
  end)

  it("warns when no language server is running", function()
    local report = run_checkhealth()
    assert.contains(report, "No language server is running")
  end)

  it("says whether debug is on", function()
    goto_history.setup({ debug = true })
    local report = run_checkhealth()
    assert.contains(report, "debug = true")
  end)
end)
