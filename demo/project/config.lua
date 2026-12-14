local fs = require("fs")

local M = {}

function M.load(path)
  local text = fs.read(path)
  return M.parse(text)
end

function M.parse(text)
  local settings = {}
  for key, value in text:gmatch("(%w+)%s*=%s*(%w+)") do
    settings[key] = value
  end
  return settings
end

return M
