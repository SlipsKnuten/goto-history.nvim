-- Key combinations people use for back/forward on each operating system.
--
-- What these tests can and cannot check
-- ------------------------------------
-- Neovim sees a key press only after the terminal (or GUI) has turned it into
-- a key code. These tests feed those key codes, so they check that every
-- common back/forward combination can be configured and works once it
-- reaches Neovim. They run on Linux, macOS and Windows in CI.
--
-- They cannot check what a terminal sends for a physical key press: that
-- depends on the terminal's settings, not on this plugin. The README section
-- "Keys on macOS, Linux and Windows" covers that part.

local helpers = require("helpers")
local tagstack_history = require("tagstack-history")

local buffer_a = helpers.create_buffer("a.lua")
local buffer_b = helpers.create_buffer("b.lua")
local buffer_c = helpers.create_buffer("c.lua")

-- Local constants -----------------------------------------------------------

---@class KeyPreset
---@field name string where people use these keys
---@field back string key notation to configure
---@field forward string
---@field back_pressed string|nil what arrives when pressed, if different from `back`

---@type KeyPreset[]
local KEY_PRESETS = {
  {
    name = "default: Alt+i / Alt+o (Linux, Windows, macOS with Option as Meta)",
    back = "<M-i>",
    forward = "<M-o>",
  },
  {
    name = "default written as <A-…>, which Neovim treats as <M-…>",
    back = "<A-i>",
    forward = "<A-o>",
    back_pressed = "<M-i>",
  },
  {
    name = "VSCode on Windows: Alt+Left / Alt+Right",
    back = "<M-Left>",
    forward = "<M-Right>",
  },
  {
    name = "VSCode on Linux: Ctrl+Alt+- / Ctrl+Shift+-",
    back = "<C-M-->",
    forward = "<C-S-->",
  },
  {
    name = "VSCode on macOS: Ctrl+- / Ctrl+Shift+-",
    back = "<C-->",
    forward = "<C-S-->",
  },
  {
    name = "Ctrl+- in a terminal without extended keys, which arrives as <C-_>",
    back = "<C-_>",
    forward = "<C-S-->",
  },
  {
    name = "macOS GUIs such as Neovide: Cmd+[ / Cmd+] (like Safari and Xcode)",
    back = "<D-[>",
    forward = "<D-]>",
  },
}

-- Helpers -------------------------------------------------------------------

---@param keys string key notation, for example "<M-i>" or "2<M-i>"
local function press(keys)
  vim.api.nvim_feedkeys(vim.keycode(keys), "x", false)
end

-- Tests ---------------------------------------------------------------------

for _, preset in ipairs(KEY_PRESETS) do
  describe(preset.name, function()
    before_each(function()
      helpers.capture_notifications()
      tagstack_history.setup({ keys = { back = preset.back, forward = preset.forward } })
      helpers.reset(buffer_a)
      helpers.jump_to_definition(buffer_b, 5)
      helpers.jump_to_definition(buffer_c, 3)
    end)

    local back_pressed = preset.back_pressed or preset.back

    it("goes back and forward", function()
      press(back_pressed)
      helpers.assert_at(buffer_b, 5)

      press(back_pressed)
      helpers.assert_at(buffer_a, 1)

      press(preset.forward)
      helpers.assert_at(buffer_b, 5)
    end)

    it("takes a count", function()
      press("2" .. back_pressed)
      helpers.assert_at(buffer_a, 1)
    end)
  end)
end

describe("macOS without Option as Meta", function()
  it("Option+o types 'ø', which does not trigger the mapping", function()
    helpers.capture_notifications()
    tagstack_history.setup()
    helpers.reset(buffer_a)
    helpers.jump_to_definition(buffer_b, 5)
    press("<M-i>")

    press("ø")
    helpers.assert_at(buffer_a, 1)
  end)
end)
