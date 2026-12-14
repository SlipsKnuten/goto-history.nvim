-- The Neovim config used to record media/demo.gif.
--
--   make demo        record the GIF (needs vhs, ttyd and lua-language-server)
--
-- It loads the plugin from this checkout, starts the Lua language server for
-- the tiny project in demo/project, and shows a label in the top-right corner
-- naming each key as it is pressed, so viewers can follow along.
-- See "Updating the demo" in CONTRIBUTING.md.

-- Local constants -----------------------------------------------------------

local DEMO_DIR = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")
local ROOT_DIR = vim.fn.fnamemodify(DEMO_DIR, ":h")

local LABEL_START = "tagstack-history.nvim"
local LABEL_DEFINITION = "gd     go to definition"
local LABEL_BACK = "Alt+i  back"
local LABEL_FORWARD = "Alt+o  forward"
local LABEL_HIGHLIGHT = "IncSearch"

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

-- Key label in the top-right corner ------------------------------------------

local label_buffer = vim.api.nvim_create_buf(false, true)
local label_window = nil

---@param text string
local function show_label(text)
  -- Clear what an earlier search left in the command line.
  vim.cmd.echo('""')

  local line = "  " .. text .. "  "
  vim.api.nvim_buf_set_lines(label_buffer, 0, -1, false, { line })

  local width = vim.fn.strdisplaywidth(line)
  local window_config = {
    relative = "editor",
    row = 0,
    col = vim.o.columns - width - 2,
    width = width,
    height = 1,
    style = "minimal",
    border = "rounded",
    focusable = false,
    zindex = 50,
  }

  if label_window ~= nil and vim.api.nvim_win_is_valid(label_window) then
    vim.api.nvim_win_set_config(label_window, window_config)
  else
    label_window = vim.api.nvim_open_win(label_buffer, false, window_config)
    vim.wo[label_window].winhighlight = "NormalFloat:" .. LABEL_HIGHLIGHT .. ",FloatBorder:" .. LABEL_HIGHLIGHT
  end
end

-- Mappings that name themselves before doing the real thing -------------------

local function go_to_definition()
  show_label(LABEL_DEFINITION)
  vim.lsp.buf.definition()
end

local function go_back()
  show_label(LABEL_BACK)
  tagstack_history.back(vim.v.count1)
end

local function go_forward()
  show_label(LABEL_FORWARD)
  tagstack_history.forward(vim.v.count1)
end

local function on_search_done()
  if vim.v.event.cmdtype ~= "/" then
    return
  end
  local search_text = vim.fn.getcmdline()
  show_label("/" .. search_text .. "  search (not a definition jump)")
end

local function on_start()
  show_label(LABEL_START)
end

vim.keymap.set("n", "gd", go_to_definition)
vim.keymap.set("n", "<M-i>", go_back)
vim.keymap.set("n", "<M-o>", go_forward)
vim.api.nvim_create_autocmd("CmdlineLeave", { callback = on_search_done })

vim.api.nvim_create_autocmd("VimEnter", { callback = on_start })
