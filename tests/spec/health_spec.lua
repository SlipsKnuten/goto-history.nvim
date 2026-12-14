-- :checkhealth goto-history, read back from the buffer it opens.

local goto_history = require("goto-history")
local helpers = require("helpers")

---@return string the text of the health report
local function run_checkhealth()
  vim.cmd("silent checkhealth goto-history")
  local report_buffer = vim.api.nvim_get_current_buf()
  local text = table.concat(vim.api.nvim_buf_get_lines(report_buffer, 0, -1, false), "\n")
  -- Deleting the buffer also closes the tab or window it opened in.
  vim.api.nvim_buf_delete(report_buffer, { force = true })
  return text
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
