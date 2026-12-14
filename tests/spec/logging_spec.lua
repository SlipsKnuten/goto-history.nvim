local goto_history = require("goto-history")
local helpers = require("helpers")
local log = require("goto-history.log")

local buffer_a = helpers.create_buffer("a.lua")
local buffer_b = helpers.create_buffer("b.lua")

local notifications

describe("log", function()
  before_each(function()
    notifications = helpers.capture_notifications()
    log.clear()
    log.configure(false)
  end)

  it("skips debug messages unless debug is on", function()
    log.debug("hidden debug message")
    assert.equals("", helpers.log_text())

    log.configure(true)
    log.debug("visible debug message")
    assert.contains(helpers.log_text(), "[DEBUG] visible debug message")
  end)

  it("always records info, warnings and errors", function()
    log.info("some information")
    log.warn("a warning")
    log.error("an error")

    local text = helpers.log_text()
    assert.contains(text, "[INFO] some information")
    assert.contains(text, "[WARN] a warning")
    assert.contains(text, "[ERROR] an error")
  end)

  it("shows warnings and errors to the user, but not info or debug", function()
    log.configure(true)
    log.debug("a step")
    log.info("just information")
    log.warn("a warning")
    log.error("an error")

    assert.equals(2, #notifications)
    assert.equals("goto-history: a warning", notifications[1].message)
    assert.equals(vim.log.levels.ERROR, notifications[2].level)
  end)

  it("formats any argument with %s", function()
    log.info("number %s, boolean %s, nil %s", 42, true, nil)
    assert.contains(helpers.log_text(), "number 42, boolean true, nil nil")
  end)

  it("puts exception details in the log but not in the notification", function()
    log.exception("short summary", "first detail\nsecond detail")

    assert.equals("goto-history: short summary", notifications[1].message)
    local text = helpers.log_text()
    assert.contains(text, "short summary")
    assert.contains(text, "    first detail")
    assert.contains(text, "    second detail")
  end)

  it("splits a message that spans several lines", function()
    log.info("first\nsecond")
    local lines = log.get_lines()
    assert.equals(2, #lines)
    assert.contains(lines[1], "[INFO] first")
    assert.equals("    second", lines[2])
  end)

  it("keeps only the newest 500 lines", function()
    for index = 1, 600 do
      log.info("line %s", index)
    end

    local lines = log.get_lines()
    assert.equals(500, #lines)
    assert.contains(lines[1], "line 101")
    assert.contains(lines[500], "line 600")
  end)

  it("never writes a file", function()
    local log_dir_before = vim.fn.glob(vim.fn.stdpath("log") .. "/goto-history*", false, true)
    log.configure(true)
    log.error("an error")
    log.debug("a step")
    local log_dir_after = vim.fn.glob(vim.fn.stdpath("log") .. "/goto-history*", false, true)
    assert.equals(log_dir_before, log_dir_after)
  end)
end)

describe("debug logging of navigation", function()
  it("records each step with both locations", function()
    helpers.capture_notifications()
    log.clear()
    goto_history.setup({ debug = true })

    helpers.reset(buffer_a)
    helpers.jump_to_definition(buffer_b, 5)
    goto_history.back()
    goto_history.forward()

    local text = helpers.log_text()
    assert.contains(text, "back: b.lua:5:1 -> a.lua:1:1")
    assert.contains(text, "forward: a.lua:1:1 -> b.lua:5:1")
  end)
end)
