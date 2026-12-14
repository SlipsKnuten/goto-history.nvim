-- The Neovim config used to record media/demo.gif.
--
--   make demo        record the GIF (needs vhs, ttyd and lua-language-server)
--
-- It loads the plugin from this checkout, starts the Lua language server for
-- the tiny project in demo/project, and adds three things so viewers can
-- follow along:
--
--   * a label (top right) naming each key, shown just before the key acts
--   * a "jump trail" panel listing the trail from get_trail(), with the
--     current spot marked, so you can see where in the trace you are
--   * a short flash on the line each jump lands on
--
-- See "Updating the demo" in CONTRIBUTING.md.

-- Local constants -----------------------------------------------------------

local DEMO_DIR = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")
local ROOT_DIR = vim.fn.fnamemodify(DEMO_DIR, ":h")

local LABEL_START = "Alt+i back   Alt+o forward   (only gd/gr jumps)"
local LABEL_DEFINITION = "gd     go to definition"
local LABEL_BACK = "Alt+i  back"
local LABEL_FORWARD = "Alt+o  forward"
local LABEL_SEARCH_SUFFIX = "   search: not added to the trail"

-- How long the label is on screen before the key acts, so viewers read the
-- key first and then see the jump.
local ACTION_DELAY_MS = 600

-- How long the line a jump lands on stays highlighted.
local FLASH_DURATION_MS = 900

local TRAIL_TITLE = " jump trail "
local TRAIL_WIDTH = 30
local TRAIL_CURRENT_MARKER = "▶ "
local TRAIL_OTHER_MARKER = "  "
local TRAIL_HERE_TEXT = "you are here"

local HIGHLIGHT_LABEL = "IncSearch"
local HIGHLIGHT_TRAIL_CURRENT = "PmenuSel"
local HIGHLIGHT_TRAIL_FORWARD = "Comment"
local HIGHLIGHT_FLASH = "Visual"

-- Load the plugin from this checkout ---------------------------------------

vim.opt.runtimepath:prepend(ROOT_DIR)
vim.cmd.runtime("plugin/tagstack-history.lua")

local tagstack_history = require("tagstack-history")
tagstack_history.setup({ keys = { back = false, forward = false } })

-- A quiet editor, so the recording only shows what matters -----------------

vim.o.swapfile = false
vim.o.shadafile = "NONE"
vim.o.number = true
vim.o.signcolumn = "no"
vim.o.showmode = false
vim.o.hlsearch = false
vim.opt.shortmess:append("S") -- no [1/1] search count
vim.o.laststatus = 2
vim.o.statusline = " %t" -- file name only, the same however the file was opened
vim.o.termguicolors = true
vim.diagnostic.config({ virtual_text = false, signs = false, underline = false })

-- Lua language server ---------------------------------------------------------

vim.lsp.config("lua_ls", {
  cmd = { "lua-language-server" },
  filetypes = { "lua" },
  root_markers = { ".luarc.json" },
})
vim.lsp.enable("lua_ls")

-- Floating windows --------------------------------------------------------------

local namespace = vim.api.nvim_create_namespace("tagstack_history_demo")

local label_buffer = vim.api.nvim_create_buf(false, true)
local label_window = nil
local trail_buffer = vim.api.nvim_create_buf(false, true)
local trail_window = nil

--- Open a float, or move it if it is already open.
---@param buffer integer
---@param window integer|nil
---@param window_config table
---@param highlight string|nil used for the whole float, border included
---@return integer window
local function place_float(buffer, window, window_config, highlight)
  if window ~= nil and vim.api.nvim_win_is_valid(window) then
    vim.api.nvim_win_set_config(window, window_config)
    return window
  end

  local new_window = vim.api.nvim_open_win(buffer, false, window_config)
  if highlight ~= nil then
    vim.wo[new_window].winhighlight = "NormalFloat:" .. highlight .. ",FloatBorder:" .. highlight
  end
  return new_window
end

-- Key label ---------------------------------------------------------------------

---@param text string
local function show_label(text)
  -- Clear what an earlier search left in the command line.
  vim.cmd.echo('""')

  local line = "  " .. text .. "  "
  vim.api.nvim_buf_set_lines(label_buffer, 0, -1, false, { line })

  local width = vim.fn.strdisplaywidth(line)
  label_window = place_float(label_buffer, label_window, {
    relative = "editor",
    row = 0,
    col = vim.o.columns - width - 2,
    width = width,
    height = 1,
    style = "minimal",
    border = "rounded",
    focusable = false,
    zindex = 50,
  }, HIGHLIGHT_LABEL)
end

-- Jump trail panel ------------------------------------------------------------------

---@param location { buf: integer, pos: integer[] }
---@return string
local function describe_location(location)
  local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(location.buf), ":t")
  return name .. ":" .. location.pos[1]
end

--- Redraw the trail: back spots above, the current spot marked, forward
--- spots below in a dimmer colour.
local function refresh_trail()
  local trail = tagstack_history.get_trail()
  local lines = {}
  local highlights = {}

  for _, location in ipairs(trail.back) do
    table.insert(lines, TRAIL_OTHER_MARKER .. describe_location(location))
  end

  local current_text = TRAIL_CURRENT_MARKER .. describe_location(trail.current)
  local padding = TRAIL_WIDTH - vim.fn.strdisplaywidth(current_text .. TRAIL_HERE_TEXT) - 1
  table.insert(lines, current_text .. string.rep(" ", math.max(padding, 1)) .. TRAIL_HERE_TEXT)
  table.insert(highlights, { line = #lines - 1, group = HIGHLIGHT_TRAIL_CURRENT })

  for _, location in ipairs(trail.forward) do
    table.insert(lines, TRAIL_OTHER_MARKER .. describe_location(location))
    table.insert(highlights, { line = #lines - 1, group = HIGHLIGHT_TRAIL_FORWARD })
  end

  vim.api.nvim_buf_set_lines(trail_buffer, 0, -1, false, lines)
  vim.api.nvim_buf_clear_namespace(trail_buffer, namespace, 0, -1)
  for _, highlight in ipairs(highlights) do
    vim.api.nvim_buf_set_extmark(trail_buffer, namespace, highlight.line, 0, {
      line_hl_group = highlight.group,
    })
  end

  trail_window = place_float(trail_buffer, trail_window, {
    relative = "editor",
    row = 4,
    col = vim.o.columns - TRAIL_WIDTH - 2,
    width = TRAIL_WIDTH,
    height = #lines,
    style = "minimal",
    border = "rounded",
    title = TRAIL_TITLE,
    title_pos = "center",
    focusable = false,
    zindex = 50,
  }, nil)
end

-- Flash the line a jump landed on ---------------------------------------------------

local flash_buffer = nil
local flash_extmark = nil
local is_waiting_for_landing = false

local function remove_flash()
  if flash_extmark == nil then
    return
  end
  pcall(vim.api.nvim_buf_del_extmark, flash_buffer, namespace, flash_extmark)
  flash_buffer = nil
  flash_extmark = nil
end

local function flash_cursor_line()
  remove_flash()
  flash_buffer = vim.api.nvim_get_current_buf()
  local line = vim.fn.line(".") - 1
  flash_extmark = vim.api.nvim_buf_set_extmark(flash_buffer, namespace, line, 0, { line_hl_group = HIGHLIGHT_FLASH })
  vim.defer_fn(remove_flash, FLASH_DURATION_MS)
end

-- Mappings that name themselves, then act ---------------------------------------------

---@param label string
---@param action function
local function run_after_label(label, action)
  show_label(label)
  vim.defer_fn(action, ACTION_DELAY_MS)
end

local function go_to_definition()
  local function jump()
    -- The language server answers asynchronously; on_cursor_moved() flashes
    -- the line once the jump has landed.
    is_waiting_for_landing = true
    vim.lsp.buf.definition()
  end
  run_after_label(LABEL_DEFINITION, jump)
end

local function go_back()
  local count = vim.v.count1
  local function step()
    tagstack_history.back(count)
    flash_cursor_line()
    refresh_trail()
  end
  run_after_label(LABEL_BACK, step)
end

local function go_forward()
  local count = vim.v.count1
  local function step()
    tagstack_history.forward(count)
    flash_cursor_line()
    refresh_trail()
  end
  run_after_label(LABEL_FORWARD, step)
end

local function on_cursor_moved()
  if is_waiting_for_landing then
    is_waiting_for_landing = false
    flash_cursor_line()
  end
  refresh_trail()
end

local function on_search_done()
  if vim.v.event.cmdtype ~= "/" then
    return
  end
  show_label("/" .. vim.fn.getcmdline() .. LABEL_SEARCH_SUFFIX)
end

local function on_start()
  show_label(LABEL_START)
  refresh_trail()
end

vim.keymap.set("n", "gd", go_to_definition)
vim.keymap.set("n", "<M-i>", go_back)
vim.keymap.set("n", "<M-o>", go_forward)
vim.api.nvim_create_autocmd({ "CursorMoved", "BufEnter" }, { callback = on_cursor_moved })
vim.api.nvim_create_autocmd("CmdlineLeave", { callback = on_search_done })
vim.api.nvim_create_autocmd("VimEnter", { callback = on_start })
