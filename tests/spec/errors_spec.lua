local goto_history = require("goto-history")
local helpers = require("helpers")
local navigation = require("goto-history.navigation")
local utils = require("goto-history.utils")

local buffer_a = helpers.create_buffer("a.lua")
local buffer_b = helpers.create_buffer("b.lua")

local notifications

describe("errors the user can fix", function()
  before_each(function()
    notifications = helpers.capture_notifications()
    require("goto-history.log").clear()
    goto_history.setup()
    helpers.reset(buffer_a)
  end)

  it("warns when going back would abandon unsaved changes", function()
    helpers.jump_to_definition(buffer_b, 5)
    vim.o.hidden = false
    vim.api.nvim_buf_set_lines(buffer_b, 0, 1, false, { "changed" })

    local steps_taken = goto_history.back()

    assert.equals(0, steps_taken)
    helpers.assert_at(buffer_b, 5)
    assert.equals(1, #notifications)
    assert.equals(vim.log.levels.WARN, notifications[1].level)
    assert.contains(notifications[1].message, "could not go back: E37")

    vim.bo[buffer_b].modified = false
  end)
end)

describe("bugs in the plugin", function()
  before_each(function()
    notifications = helpers.capture_notifications()
    require("goto-history.log").clear()
    goto_history.setup()
  end)

  it("are caught, reported briefly and logged with a stack trace", function()
    local original_step_back = navigation.step_back
    local function broken_step_back()
      error("simulated bug")
    end
    navigation.step_back = broken_step_back

    local steps_taken = goto_history.back()
    navigation.step_back = original_step_back

    assert.equals(0, steps_taken)
    assert.equals(1, #notifications)
    assert.contains(notifications[1].message, "unexpected error during back")
    assert.contains(notifications[1].message, ":GotoHistoryLog")

    local log_text = helpers.log_text()
    assert.contains(log_text, "simulated bug")
    assert.contains(log_text, "stack traceback")
  end)
end)

describe("utils.clean_error_message", function()
  it("keeps only the Vim error code and text", function()
    local cleaned = utils.clean_error_message("Vim(pop):E37: No write since last change (add ! to override)")
    assert.equals("E37: No write since last change (add ! to override)", cleaned)
  end)

  it("leaves other messages alone", function()
    assert.equals("plain message", utils.clean_error_message("plain message"))
  end)
end)
