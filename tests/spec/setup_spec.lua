local goto_history = require("goto-history")
local helpers = require("helpers")

local buffer_a = helpers.create_buffer("a.lua")
local buffer_b = helpers.create_buffer("b.lua")

---@param lhs string
---@return boolean
local function is_mapped(lhs)
  local mapping = vim.fn.maparg(lhs, "n", false, true)
  return next(mapping) ~= nil
end

describe("setup", function()
  before_each(function()
    helpers.capture_notifications()
  end)

  it("creates the default mappings", function()
    goto_history.setup()
    assert.is_true(is_mapped("<M-i>"))
    assert.is_true(is_mapped("<M-o>"))
  end)

  it("skips a mapping set to false", function()
    goto_history.setup({ keys = { back = "<leader>b", forward = false } })
    assert.is_true(is_mapped("<leader>b"))
    assert.is_false(is_mapped("<M-o>"))
  end)

  it("removes the old mappings when called again", function()
    goto_history.setup({ keys = { back = "<leader>x" } })
    goto_history.setup({ keys = { back = "<leader>y" } })
    assert.is_false(is_mapped("<leader>x"))
    assert.is_true(is_mapped("<leader>y"))
  end)

  it("mappings use the count", function()
    goto_history.setup()
    helpers.reset(buffer_a)
    helpers.jump_to_definition(buffer_b, 5)
    helpers.jump_to_definition(buffer_a, 9)

    vim.api.nvim_feedkeys(vim.keycode("2<M-i>"), "x", false)
    helpers.assert_at(buffer_a, 1)
  end)
end)

describe("commands", function()
  before_each(function()
    helpers.capture_notifications()
    helpers.reset(buffer_a)
    helpers.jump_to_definition(buffer_b, 5)
    helpers.jump_to_definition(buffer_a, 9)
  end)

  it(":GotoBack and :GotoForward move one step", function()
    vim.cmd("GotoBack")
    helpers.assert_at(buffer_b, 5)
    vim.cmd("GotoForward")
    helpers.assert_at(buffer_a, 9)
  end)

  it("take a count", function()
    vim.cmd("2GotoBack")
    helpers.assert_at(buffer_a, 1)
    vim.cmd("2GotoForward")
    helpers.assert_at(buffer_a, 9)
  end)

  it(":GotoHistoryLog tells the user when nothing has been logged", function()
    local notifications = helpers.capture_notifications()
    goto_history.setup({ log_file = helpers.temporary_log_file() })
    vim.cmd("GotoHistoryLog")
    assert.contains(notifications[1].message, "nothing has been logged yet")
  end)
end)
