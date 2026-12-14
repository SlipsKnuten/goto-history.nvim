local config = require("config")

local settings = config.load("settings.txt")
print(settings.theme)
