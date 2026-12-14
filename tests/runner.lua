-- Runs one spec file inside the current Neovim. Started by tests/run.lua.
--
-- Spec files use a small, busted-like vocabulary, available as globals:
--
--   describe("thing", function() ... end)   group tests
--   it("does something", function() ... end) one test
--   before_each(function() ... end)          runs before every `it` in the group
--   assert.equals(expected, actual, message?)
--   assert.is_true(value, message?) / assert.is_false(value, message?)
--   assert.contains(text, fragment, message?)
--
-- A test fails when it raises an error; every assert raises on failure.

local ROOT_DIR = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")

-- Make the plugin and the test helpers loadable, then load the plugin/ file
-- the way Neovim would at start-up.
vim.opt.runtimepath:prepend(ROOT_DIR)
package.path = ROOT_DIR .. "/tests/?.lua;" .. package.path
vim.cmd.runtime("plugin/tagstack-history.lua")

-- Output -----------------------------------------------------------------------

-- Write a line straight to stdout. output() goes through Neovim's message
-- system, which joins lines with spaces after a test has fed keys.
local function output(line)
  io.stdout:write(line, "\n")
end

-- Test results ---------------------------------------------------------------

local passed_count = 0
local failures = {}

-- Groups -----------------------------------------------------------------------

---@class TestGroup
---@field name string
---@field before_each_hooks function[]

---@type TestGroup[]
local group_stack = {}

local function full_test_name(test_name)
  local parts = {}
  for _, group in ipairs(group_stack) do
    table.insert(parts, group.name)
  end
  table.insert(parts, test_name)
  return table.concat(parts, " > ")
end

local function run_before_each_hooks()
  for _, group in ipairs(group_stack) do
    for _, hook in ipairs(group.before_each_hooks) do
      hook()
    end
  end
end

function _G.describe(name, body)
  table.insert(group_stack, { name = name, before_each_hooks = {} })
  body()
  table.remove(group_stack)
end

function _G.before_each(hook)
  local current_group = group_stack[#group_stack]
  table.insert(current_group.before_each_hooks, hook)
end

function _G.it(name, body)
  local test_name = full_test_name(name)

  local function run_test()
    run_before_each_hooks()
    body()
  end

  local ok, error_value = xpcall(run_test, debug.traceback)
  if ok then
    passed_count = passed_count + 1
    output("  ok    " .. test_name)
  else
    table.insert(failures, { name = test_name, error = error_value })
    output("  FAIL  " .. test_name)
  end
end

-- Assertions -------------------------------------------------------------------

local function fail(default_message, message)
  local text = default_message
  if message ~= nil then
    text = message .. ": " .. default_message
  end
  error(text, 3)
end

-- `assert` becomes a table of checks, but must stay callable as Lua's own
-- assert(), because Neovim's runtime calls it too.
local builtin_assert = assert

local function call_builtin_assert(_, ...)
  return builtin_assert(...)
end

_G.assert = setmetatable({}, { __call = call_builtin_assert })

function assert.equals(expected, actual, message)
  if not vim.deep_equal(expected, actual) then
    fail(string.format("expected %s, got %s", vim.inspect(expected), vim.inspect(actual)), message)
  end
end

function assert.is_true(value, message)
  if value ~= true then
    fail("expected true, got " .. vim.inspect(value), message)
  end
end

function assert.is_false(value, message)
  if value ~= false then
    fail("expected false, got " .. vim.inspect(value), message)
  end
end

function assert.contains(text, fragment, message)
  if type(text) ~= "string" or not string.find(text, fragment, 1, true) then
    fail(string.format("expected %s to contain %s", vim.inspect(text), vim.inspect(fragment)), message)
  end
end

-- Run ------------------------------------------------------------------------------

local spec_file = arg[1]
output(vim.fn.fnamemodify(spec_file, ":t"))

local loaded, load_error = pcall(dofile, spec_file)
if not loaded then
  table.insert(failures, { name = "loading " .. spec_file, error = load_error })
end

for _, failure in ipairs(failures) do
  output("")
  output("FAILED: " .. failure.name)
  output(tostring(failure.error))
end

output(string.format("  %s passed, %s failed", passed_count, #failures))
os.exit(#failures == 0 and 0 or 1)
