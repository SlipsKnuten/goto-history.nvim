local config = require("goto-history.config")
local constants = require("goto-history.constants")
local helpers = require("helpers")

local notifications

describe("config.apply", function()
  before_each(function()
    notifications = helpers.capture_notifications()
  end)

  it("uses the defaults when given nothing", function()
    local options = config.apply(nil)
    assert.equals(constants.DEFAULT_BACK_KEY, options.keys.back)
    assert.equals(constants.DEFAULT_FORWARD_KEY, options.keys.forward)
    assert.equals(false, options.debug)
    assert.equals(0, #notifications)
  end)

  it("accepts valid options", function()
    local options = config.apply({
      keys = { back = "<leader>b", forward = false },
      debug = true,
    })
    assert.equals("<leader>b", options.keys.back)
    assert.equals(false, options.keys.forward)
    assert.equals(true, options.debug)
    assert.equals(0, #notifications)
  end)

  it("keeps the default key when only the other one is set", function()
    local options = config.apply({ keys = { back = "<leader>b" } })
    assert.equals(constants.DEFAULT_FORWARD_KEY, options.keys.forward)
  end)

  it("reports a non-table and falls back to the defaults", function()
    local options = config.apply("not a table")
    assert.equals(constants.DEFAULT_BACK_KEY, options.keys.back)
    assert.equals(1, #notifications)
    assert.equals(vim.log.levels.ERROR, notifications[1].level)
    assert.contains(notifications[1].message, "expects a table")
  end)

  it("reports a bad key and keeps its default", function()
    local options = config.apply({ keys = { back = 42 } })
    assert.equals(constants.DEFAULT_BACK_KEY, options.keys.back)
    assert.contains(notifications[1].message, "keys.back")
  end)

  it("reports an empty key string", function()
    config.apply({ keys = { forward = "" } })
    assert.contains(notifications[1].message, "keys.forward")
  end)

  it("reports a debug value that is not true or false", function()
    local options = config.apply({ debug = "yes" })
    assert.equals(false, options.debug)
    assert.contains(notifications[1].message, "'debug'")
  end)

  it("warns about unknown option names", function()
    config.apply({ kyes = {}, keys = { bakc = "x" } })
    assert.equals(2, #notifications)
    local all_messages = notifications[1].message .. notifications[2].message
    assert.contains(all_messages, "'kyes'")
    assert.contains(all_messages, "'keys.bakc'")
  end)
end)
