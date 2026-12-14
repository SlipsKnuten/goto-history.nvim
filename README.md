# tagstack-history.nvim

[![CI](https://github.com/SlipsKnuten/tagstack-history.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/SlipsKnuten/tagstack-history.nvim/actions/workflows/ci.yml)

VSCode-style **Go Back / Go Forward**, but only through go-to-definition and
go-to-reference jumps.

![Two gd jumps and a search, then Alt+i back twice and Alt+o forward twice. A jump trail panel shows where in the trace the cursor is, and that the search was skipped.](media/demo.gif)

<sub>The "jump trail" panel on the right is drawn by the demo from <code>get_trail()</code> (see <a href="#lua-api">Lua API</a>); the plugin itself adds no windows.</sub>

Neovim's jumplist (`<C-o>`/`<C-i>`) records searches, `gg`/`G`, `%` and
jumps restored from earlier sessions, so stepping back to where you were
before `gd` can take many presses. The tag stack records only symbol jumps,
but `<C-t>` can only go back.

This plugin walks the tag stack in both directions:

```
main.lua ──gd──▶ util.lua ──gd──▶ fs.lua
         ◀─back─          ◀─back─
         ─forward─▶       ─forward─▶
```

Making a new `gd`/`gr` after going back drops the forward history, the same
way a browser does.

## Requirements

- Neovim >= 0.10
- Anything that pushes LSP jumps onto the tag stack. This includes
  `vim.lsp.buf.definition()` and the LSP pickers in
  [snacks.nvim](https://github.com/folke/snacks.nvim) (which LazyVim uses) and
  [telescope.nvim](https://github.com/nvim-telescope/telescope.nvim). Plain
  `<C-]>` tag jumps work too.

## Installation

[lazy.nvim](https://github.com/folke/lazy.nvim), loading on first use:

```lua
{
  "SlipsKnuten/tagstack-history.nvim",
  version = "*", -- only tagged releases
  keys = {
    { "<M-i>", function() require("tagstack-history").back(vim.v.count1) end, desc = "Tagstack back" },
    { "<M-o>", function() require("tagstack-history").forward(vim.v.count1) end, desc = "Tagstack forward" },
  },
  cmd = { "TagstackBack", "TagstackForward", "TagstackLog" },
  opts = { keys = { back = false, forward = false } }, -- mappings come from `keys` above
}
```

Or loaded at start-up, with the default mappings:

```lua
{ "SlipsKnuten/tagstack-history.nvim", version = "*", opts = {} }
```

[rocks.nvim](https://github.com/nvim-neorocks/rocks.nvim): `:Rocks install tagstack-history.nvim`

## Configuration

These are the defaults:

```lua
require("tagstack-history").setup({
  keys = {
    back = "<M-i>",    -- false for no mapping
    forward = "<M-o>", -- false for no mapping
  },
  log_level = "warn",  -- "debug", "info", "warn", "error" or "off"
  log_file = nil,      -- nil: stdpath("log") .. "/tagstack-history.log"
})
```

A mistake in the options never stops Neovim from starting: you get an error
message and the default is used instead.

## Usage

| Mapping | Command | Lua |
|---|---|---|
| `<M-i>` | `:[count]TagstackBack` | `require("tagstack-history").back(count)` |
| `<M-o>` | `:[count]TagstackForward` | `require("tagstack-history").forward(count)` |
| | `:TagstackLog` | `require("tagstack-history").open_log()` |

### Lua API

`require("tagstack-history").get_trail()` returns the jumps you can move
through in the current window:

```lua
{
  back = { ... },    -- where back() goes: the oldest first, the next one last
  current = { ... }, -- where the cursor is now
  forward = { ... }, -- where forward() goes: the next one first
}
-- each entry is { buf = <buffer number>, pos = { line, column } }
```

For example, a statusline component showing how many steps you can take
each way:

```lua
local function jump_trail()
  local trail = require("tagstack-history").get_trail()
  return string.format("◀ %d  ▶ %d", #trail.back, #trail.forward)
end
```

Both mappings take a count. Each window has its own history, like the tag
stack itself. Going forward also sets the `'` mark, so `<C-o>` still takes
you back across the jump.

## Keys on macOS, Linux and Windows

Neovim only sees a key after your terminal has translated it, so whether
Alt+i reaches Neovim depends on the terminal, not on this plugin.

**Linux and Windows.** Alt+i and Alt+o work in most terminals, including
Windows Terminal, without any setup.

**macOS.** By default the Option key types special characters (Option+o
types `ø`), so the mappings never fire. Make Option act as Alt (Meta) in
your terminal:

| Terminal | Setting |
|---|---|
| Terminal.app | Settings → Profiles → Keyboard → *Use Option as Meta key* |
| iTerm2 | Settings → Profiles → Keys → *Left Option key: Esc+* |
| Ghostty | `macos-option-as-alt = true` |
| kitty | `macos_option_as_alt yes` |
| Alacritty | `[window]` → `option_as_alt = "Both"` |
| WezTerm | Left Option already works; `send_composed_key_when_left_alt_is_pressed = false` |
| Neovide | `vim.g.neovide_input_macos_option_key_is_meta = "only_left"` |

**Choosing other keys.** Any key Neovim can map works. These match what
people are used to from other editors, and each is tested on every operating
system:

| Where it comes from | back | forward |
|---|---|---|
| VSCode on Windows | `<M-Left>` | `<M-Right>` |
| VSCode on Linux | `<C-M-->` | `<C-S-->` |
| VSCode on macOS | `<C-->` | `<C-S-->` |
| Safari, Xcode (macOS GUIs such as Neovide) | `<D-[>` | `<D-]>` |

Ctrl+- and Ctrl+Shift+- need a terminal that reports them separately, as
kitty, WezTerm, Ghostty and foot do. Older terminals send Ctrl+- as `<C-_>`,
so map that instead. The Cmd key (`<D-…>`) only reaches Neovim in GUIs, not
in terminals.

## Troubleshooting

Warnings and errors are shown as notifications. To see everything the plugin
does, set `log_level = "debug"`, reproduce the problem, and run
`:TagstackLog`. Each step is logged with where it went from and to:

```
2026-12-14 10:32:01 [DEBUG] back: lua/fs.lua:12:5 -> lua/util.lua:40:9 (tag stack 3 -> 2)
```

## How it works

Going back is just `:pop`. Going forward is the hard part: the tag stack only
stores where each jump came *from*, and `:tag` would look the symbol up again
by name instead of returning to the spot you left. So when you go back, the
plugin remembers your position for that window and pairs it with the tag
stack index. Going forward jumps there and pushes the position you left onto
the tag stack, so going back again still works. If the tag stack index no
longer matches (because you made a new jump), the forward history is dropped.

The comment at the top of `lua/tagstack-history/history.lua` explains this in
more detail.

## Contributing

Bug reports, ideas and pull requests are welcome. See
[CONTRIBUTING.md](CONTRIBUTING.md) for how to set up, how the code is
organised, and how to run the tests (`make test`; you only need Neovim).

## License

[MIT](LICENSE)
