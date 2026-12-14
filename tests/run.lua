-- Test entry point.
--
--   nvim --headless --clean -l tests/run.lua                 run every spec
--   nvim --headless --clean -l tests/run.lua tests/spec/x.lua run one spec
--
-- Each spec file runs in its own fresh Neovim, so module state (forward
-- history, log settings, mappings) never leaks from one file to the next.
-- Neovim is the only thing you need installed.

local TESTS_DIR = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")
local SPEC_DIR = TESTS_DIR .. "/spec"
local RUNNER = TESTS_DIR .. "/runner.lua"

local function find_spec_files()
  local requested = {}
  for _, argument in ipairs(arg) do
    table.insert(requested, vim.fn.fnamemodify(argument, ":p"))
  end
  if #requested > 0 then
    return requested
  end

  local found = vim.fn.glob(SPEC_DIR .. "/*_spec.lua", false, true)
  table.sort(found)
  return found
end

local function output(line)
  io.stdout:write(line, "\n")
end

local spec_files = find_spec_files()
local failed_files = {}

for _, spec_file in ipairs(spec_files) do
  local command = { vim.v.progpath, "--headless", "--clean", "-l", RUNNER, spec_file }
  local result = vim.system(command, { text = true }):wait()
  local spec_output = (result.stdout or "") .. (result.stderr or "")
  if string.sub(spec_output, -1) ~= "\n" then
    spec_output = spec_output .. "\n"
  end
  io.write(spec_output)
  if result.code ~= 0 then
    table.insert(failed_files, vim.fn.fnamemodify(spec_file, ":t"))
  end
end

output("")
if #failed_files == 0 then
  output(string.format("All %s spec files passed.", #spec_files))
  os.exit(0)
end

output(string.format("%s of %s spec files failed: %s", #failed_files, #spec_files, table.concat(failed_files, ", ")))
os.exit(1)
