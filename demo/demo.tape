# Records media/demo.gif with VHS (https://github.com/charmbracelet/vhs).
# Run `make demo` from the repository root. See "Updating the demo" in
# CONTRIBUTING.md.
#
# The story, in demo/project:
#   main.lua   --gd-->  config.lua  --gd-->  fs.lua,  then a search in fs.lua
#   Alt+i twice goes back to main.lua, skipping the search
#   Alt+o twice goes forward to fs.lua again

Output media/demo.gif

Require nvim
Require lua-language-server

Set Shell "bash"
Set FontSize 18
Set Width 1200
Set Height 560
Set Padding 20
Set TypingSpeed 120ms

# Start Neovim off camera and give the language server time to start.
Hide
Type "cd demo/project && nvim -u ../init.lua main.lua"
Enter
Sleep 4s
Show

Sleep 2.5s

# main.lua: put the cursor on `load` and go to its definition.
Type "2j"
Sleep 400ms
Type "fd"
Sleep 1s
Type "gd"
Sleep 2.6s

# config.lua: put the cursor on `read` and go to its definition.
Type "j"
Sleep 400ms
Type "fr"
Sleep 1s
Type "gd"
Sleep 2.6s

# fs.lua: a search moves the cursor, but it is not a definition jump.
Type "/close"
Sleep 500ms
Enter
Sleep 2s

# Back twice: config.lua, then main.lua. The search is skipped.
Alt+i
Sleep 2.4s
Alt+i
Sleep 2.4s

# Forward twice: config.lua, then fs.lua where we left it.
Alt+o
Sleep 2.4s
Alt+o
Sleep 3s
