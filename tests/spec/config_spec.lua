local config = require("tagstack-history.config")
local constants = require("tagstack-history.constants")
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
    assert.equals(constants.DEFAULT_LOG_LEVEL, options.log_level)
    assert.equals(0, #notifications)
  end)

  it("accepts valid options", function()
    local options = config.apply({
      keys = { back = "<leader>b", forward = false },
      log_level = "debug",
      log_file = "/tmp/example.log",
    })
    assert.equals("<leader>b", options.keys.back)
    assert.equals(false, options.keys.forward)
    assert.equals("debug", options.log_level)
    assert.equals(vim.fn.expand("/tmp/example.log"), options.log_file)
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

  it("reports an unknown log level and keeps the default", function()
    local options = config.apply({ log_level = "loud" })
    assert.equals(constants.DEFAULT_LOG_LEVEL, options.log_level)
    assert.contains(notifications[1].message, "log_level")
  end)

  it("warns about unknown option names", function()
    config.apply({ kyes = {}, keys = { bakc = "x" } })
    assert.equals(2, #notifications)
    local all_messages = notifications[1].message .. notifications[2].message
    assert.contains(all_messages, "'kyes'")
    assert.contains(all_messages, "'keys.bakc'")
  end)
end)
