local helpers = require("helpers")
local log = require("tagstack-history.log")
local tagstack_history = require("tagstack-history")

local buffer_a = helpers.create_buffer("a.lua")
local buffer_b = helpers.create_buffer("b.lua")

local notifications
local log_file

describe("log", function()
  before_each(function()
    notifications = helpers.capture_notifications()
    log_file = helpers.temporary_log_file()
  end)

  it("writes messages at or above the level, and skips the rest", function()
    log.configure("info", log_file)
    log.debug("hidden debug message")
    log.info("visible info message")

    local contents = helpers.read_file(log_file)
    assert.contains(contents, "[INFO] visible info message")
    assert.equals(nil, string.find(contents, "hidden debug message", 1, true))
  end)

  it("shows warnings and errors to the user, but not info", function()
    log.configure("debug", log_file)
    log.info("just information")
    log.warn("a warning")
    log.error("an error")

    assert.equals(2, #notifications)
    assert.equals("tagstack-history: a warning", notifications[1].message)
    assert.equals(vim.log.levels.ERROR, notifications[2].level)
  end)

  it("logs nothing at all when the level is off", function()
    log.configure("off", log_file)
    log.error("should not appear")

    assert.equals(0, #notifications)
    assert.equals("", helpers.read_file(log_file))
  end)

  it("formats any argument with %s", function()
    log.configure("debug", log_file)
    log.debug("number %s, boolean %s, nil %s", 42, true, nil)
    assert.contains(helpers.read_file(log_file), "number 42, boolean true, nil nil")
  end)

  it("puts exception details in the file but not in the notification", function()
    log.configure("warn", log_file)
    log.exception("short summary", "long traceback")

    assert.equals("tagstack-history: short summary", notifications[1].message)
    local contents = helpers.read_file(log_file)
    assert.contains(contents, "short summary")
    assert.contains(contents, "long traceback")
  end)

  it("tells the user once when the log file cannot be written", function()
    log.configure("debug", "/nonexistent-directory/tagstack.log")
    log.debug("first")
    log.debug("second")

    assert.equals(1, #notifications)
    assert.contains(notifications[1].message, "cannot write log file")
  end)
end)

describe("debug logging of navigation", function()
  it("records each step with both locations", function()
    notifications = helpers.capture_notifications()
    log_file = helpers.temporary_log_file()
    tagstack_history.setup({ log_level = "debug", log_file = log_file })

    helpers.reset(buffer_a)
    helpers.jump_to_definition(buffer_b, 5)
    tagstack_history.back()
    tagstack_history.forward()

    local contents = helpers.read_file(log_file)
    assert.contains(contents, "back: b.lua:5:1 -> a.lua:1:1")
    assert.contains(contents, "forward: a.lua:1:1 -> b.lua:5:1")
  end)
end)
