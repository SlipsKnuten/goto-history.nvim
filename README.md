# goto-history.nvim

[![CI](https://github.com/SlipsKnuten/goto-history.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/SlipsKnuten/goto-history.nvim/actions/workflows/ci.yml)

**VSCode's Go Back / Go Forward for Neovim and LazyVim, through definition and reference jumps only.**

![Two gd jumps and a search, then Alt+i back twice and Alt+o forward twice. A jump trail panel shows where in the trace the cursor is, and that the search was skipped.](media/demo.gif)

<sub>The "jump trail" panel is drawn by the demo; the plugin itself adds no windows.</sub>

`<C-o>` stops at every search and `G` on the way back. `<C-t>` can't go
forward at all. This plugin does both, and only stops where `gd`, `gr` or
another LSP jump took you.

## Install

[lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{ "SlipsKnuten/goto-history.nvim", version = "*", opts = {} }
```

Needs Neovim 0.10+. Works with LazyVim, snacks.nvim, telescope.nvim and
plain `vim.lsp.buf.definition()`.

## Use

| Key | |
|---|---|
| `Alt+i` | Go back |
| `Alt+o` | Go forward |

Prefer other keys? `opts = { keys = { back = "<M-Left>", forward = "<M-Right>" } }`

On macOS, set your terminal's Option key to act as Alt (Meta) first.

Everything else (commands, other keys and terminal setup, logging, a
statusline API, how it works) is in
[`:help goto-history`](doc/goto-history.txt).

---

[Contributing](CONTRIBUTING.md) · [MIT license](LICENSE)
