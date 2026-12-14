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
    require("goto-history.log").clear()
    goto_history.setup()
    vim.cmd("GotoHistoryLog")
    assert.contains(notifications[1].message, "nothing has been logged yet")
    assert.contains(notifications[1].message, "debug = true")
  end)

  it(":GotoHistoryLog shows the log in a scratch buffer, not a file", function()
    goto_history.setup({ debug = true })
    vim.cmd("GotoBack")
    vim.cmd("GotoHistoryLog")

    assert.equals("goto-history://log", vim.api.nvim_buf_get_name(0))
    assert.equals("nofile", vim.bo.buftype)
    assert.is_false(vim.bo.modifiable)
    local text = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
    assert.contains(text, "back: ")

    vim.cmd("GotoHistoryLog") -- a second time replaces the first log buffer
    local log_buffer_count = 0
    for _, buffer in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_get_name(buffer) == "goto-history://log" then
        log_buffer_count = log_buffer_count + 1
      end
    end
    assert.equals(1, log_buffer_count)
    vim.cmd("close")
  end)
end)
