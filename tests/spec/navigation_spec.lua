local helpers = require("helpers")
local tagstack_history = require("tagstack-history")

local buffer_a = helpers.create_buffer("a.lua")
local buffer_b = helpers.create_buffer("b.lua")
local buffer_c = helpers.create_buffer("c.lua")
local buffer_d = helpers.create_buffer("d.lua")

describe("back and forward", function()
  before_each(function()
    helpers.reset(buffer_a)
  end)

  it("goes back through a chain of jumps", function()
    helpers.jump_to_definition(buffer_b, 5)
    helpers.jump_to_definition(buffer_c, 3)

    tagstack_history.back()
    helpers.assert_at(buffer_b, 5)

    tagstack_history.back()
    helpers.assert_at(buffer_a, 1)
  end)

  it("goes forward again to where it went back from", function()
    helpers.jump_to_definition(buffer_b, 5)
    helpers.jump_to_definition(buffer_c, 3)
    tagstack_history.back()
    tagstack_history.back()

    tagstack_history.forward()
    helpers.assert_at(buffer_b, 5)

    tagstack_history.forward()
    helpers.assert_at(buffer_c, 3)
  end)

  it("can go back again after going forward", function()
    helpers.jump_to_definition(buffer_b, 5)
    helpers.jump_to_definition(buffer_c, 3)
    tagstack_history.back()
    tagstack_history.forward()

    tagstack_history.back()
    helpers.assert_at(buffer_b, 5)
  end)

  it("does nothing at the bottom of the tag stack", function()
    helpers.jump_to_definition(buffer_b, 5)
    tagstack_history.back()

    local steps_taken = tagstack_history.back()
    assert.equals(0, steps_taken)
    helpers.assert_at(buffer_a, 1)
  end)

  it("does nothing when there is no forward history", function()
    helpers.jump_to_definition(buffer_b, 5)

    local steps_taken = tagstack_history.forward()
    assert.equals(0, steps_taken)
    helpers.assert_at(buffer_b, 5)
  end)

  it("drops the forward history after a new jump", function()
    helpers.jump_to_definition(buffer_b, 5)
    helpers.jump_to_definition(buffer_c, 3)
    tagstack_history.back()
    helpers.jump_to_definition(buffer_d, 7)

    tagstack_history.forward()
    helpers.assert_at(buffer_d, 7)

    tagstack_history.back()
    helpers.assert_at(buffer_b, 5)
  end)

  it("returns to where the cursor was moved to after going back", function()
    helpers.jump_to_definition(buffer_b, 5)
    tagstack_history.back()
    vim.api.nvim_win_set_cursor(0, { 10, 0 })

    tagstack_history.forward()
    helpers.assert_at(buffer_b, 5)

    tagstack_history.back()
    helpers.assert_at(buffer_a, 10)
  end)

  it("sets the ' mark when going forward, so <C-o> still works", function()
    helpers.jump_to_definition(buffer_b, 5)
    tagstack_history.back()

    tagstack_history.forward()
    vim.api.nvim_feedkeys(vim.keycode("<C-o>"), "x", false)
    helpers.assert_at(buffer_a, 1)
  end)
end)

describe("get_trail", function()
  before_each(function()
    helpers.reset(buffer_a)
  end)

  ---@param location tagstack_history.Location
  ---@return string
  local function describe_location(location)
    local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(location.buf), ":t")
    return name .. ":" .. location.pos[1]
  end

  ---@param locations tagstack_history.Location[]
  ---@return string[]
  local function describe_locations(locations)
    local descriptions = {}
    for _, location in ipairs(locations) do
      table.insert(descriptions, describe_location(location))
    end
    return descriptions
  end

  it("is empty before any jump", function()
    local trail = tagstack_history.get_trail()
    assert.equals({}, trail.back)
    assert.equals("a.lua:1", describe_location(trail.current))
    assert.equals({}, trail.forward)
  end)

  it("lists back spots oldest first and forward spots next first", function()
    helpers.jump_to_definition(buffer_b, 5)
    helpers.jump_to_definition(buffer_c, 3)
    helpers.jump_to_definition(buffer_d, 7)
    tagstack_history.back(2)

    local trail = tagstack_history.get_trail()
    assert.equals({ "a.lua:1" }, describe_locations(trail.back))
    assert.equals("b.lua:5", describe_location(trail.current))
    assert.equals({ "c.lua:3", "d.lua:7" }, describe_locations(trail.forward))
  end)

  it("drops the forward spots after a new jump", function()
    helpers.jump_to_definition(buffer_b, 5)
    helpers.jump_to_definition(buffer_c, 3)
    tagstack_history.back()
    helpers.jump_to_definition(buffer_d, 7)

    local trail = tagstack_history.get_trail()
    assert.equals({ "a.lua:1", "b.lua:5" }, describe_locations(trail.back))
    assert.equals({}, trail.forward)
  end)

  it("does not change the history by reading it", function()
    helpers.jump_to_definition(buffer_b, 5)
    tagstack_history.back()
    tagstack_history.get_trail()

    tagstack_history.forward()
    helpers.assert_at(buffer_b, 5)
  end)
end)

describe("counts", function()
  before_each(function()
    helpers.reset(buffer_a)
    helpers.jump_to_definition(buffer_b, 5)
    helpers.jump_to_definition(buffer_c, 3)
    helpers.jump_to_definition(buffer_d, 7)
  end)

  it("goes back several steps at once", function()
    local steps_taken = tagstack_history.back(2)
    assert.equals(2, steps_taken)
    helpers.assert_at(buffer_b, 5)
  end)

  it("stops at the bottom when the count is too large", function()
    local steps_taken = tagstack_history.back(10)
    assert.equals(3, steps_taken)
    helpers.assert_at(buffer_a, 1)
  end)

  it("goes forward several steps at once", function()
    tagstack_history.back(3)
    local steps_taken = tagstack_history.forward(2)
    assert.equals(2, steps_taken)
    helpers.assert_at(buffer_c, 3)
  end)

  it("treats 0 and nil as one step", function()
    tagstack_history.back(0)
    helpers.assert_at(buffer_c, 3)
    tagstack_history.back(nil)
    helpers.assert_at(buffer_b, 5)
  end)
end)

describe("buffers that change", function()
  before_each(function()
    helpers.reset(buffer_a)
  end)

  it("drops the forward history when the target buffer was wiped", function()
    local temporary = helpers.create_buffer("temporary.lua")
    helpers.jump_to_definition(buffer_b, 5)
    helpers.jump_to_definition(temporary, 3)
    tagstack_history.back()
    vim.api.nvim_buf_delete(temporary, { force = true })

    local steps_taken = tagstack_history.forward()
    assert.equals(0, steps_taken)
    helpers.assert_at(buffer_b, 5)
  end)

  it("uses the last line when the target buffer got shorter", function()
    local shrinking = helpers.create_buffer("shrinking.lua")
    helpers.jump_to_definition(shrinking, 18)
    tagstack_history.back()
    vim.api.nvim_buf_set_lines(shrinking, 5, -1, false, {})

    tagstack_history.forward()
    helpers.assert_at(shrinking, 5)
  end)
end)

describe("windows", function()
  before_each(function()
    helpers.reset(buffer_a)
  end)

  it("keeps a separate forward history for each window", function()
    helpers.jump_to_definition(buffer_b, 5)
    tagstack_history.back()

    vim.cmd("split")
    local steps_taken = tagstack_history.forward()
    assert.equals(0, steps_taken, "new window has no forward history")

    vim.cmd("close")
    tagstack_history.forward()
    helpers.assert_at(buffer_b, 5)
  end)

  it("clear() forgets the forward history", function()
    helpers.jump_to_definition(buffer_b, 5)
    tagstack_history.back()

    tagstack_history.clear()
    local steps_taken = tagstack_history.forward()
    assert.equals(0, steps_taken)
  end)
end)
