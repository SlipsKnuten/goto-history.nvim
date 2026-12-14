# goto-history.nvim

[![CI](https://github.com/SlipsKnuten/goto-history.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/SlipsKnuten/goto-history.nvim/actions/workflows/ci.yml)

Go back and forward through your go-to-definition jumps, like Go Back / Go
Forward in VSCode.

![demo](media/demo.gif)

## Requirements

- Neovim 0.10+

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{ "SlipsKnuten/goto-history.nvim", version = "*", opts = {} }
```

## Usage

| OS      | Go back    | Go forward |
|---------|------------|------------|
| Linux   | `Alt+i`    | `Alt+o`    |
| Windows | `Alt+i`    | `Alt+o`    |
| macOS   | `Option+i` | `Option+o` |

To use other keys:

```lua
opts = { keys = { back = "<M-Left>", forward = "<M-Right>" } }
```

On macOS you need to set your terminal's Option key to act as Alt.

Something not working? Run `:checkhealth goto-history`. See
`:help goto-history` for everything else.

## License

MIT
