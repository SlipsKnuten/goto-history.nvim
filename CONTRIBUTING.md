# Contributing to goto-history.nvim

Thanks for helping. This guide covers everything from a first bug report to
cutting a release. You don't need to read all of it: jump to the section you
need.

- [Reporting a bug](#reporting-a-bug)
- [Setting up](#setting-up)
- [How the code is organised](#how-the-code-is-organised)
- [Code style](#code-style)
- [Errors and logging](#errors-and-logging)
- [Tests](#tests)
- [Commit messages](#commit-messages)
- [Opening a pull request](#opening-a-pull-request)
- [Updating the demo](#updating-the-demo)
- [How releases work](#how-releases-work)

## Reporting a bug

1. Run `:checkhealth goto-history`. It often explains the problem.
2. Set `debug = true` in your options, reproduce the bug, then run
   `:GotoHistoryLog` and copy the lines from that attempt.
3. If you can, reproduce it without your own config:
   `nvim -u repro.lua some/file`. Edit `repro.lua` to add whatever the bug
   needs, such as your language server setup.
4. Open a bug report. The template asks for the rest.

## Setting up

All you need is Neovim 0.10 or newer and `make`. To run the linters too,
install [stylua](https://github.com/JohnnyMorganz/StyLua) and
[luacheck](https://github.com/lunarmodules/luacheck) (`luarocks install luacheck`).

```sh
git clone https://github.com/SlipsKnuten/goto-history.nvim
cd goto-history.nvim
make test
```

To try your changes in your own editor, point lazy.nvim at your checkout:

```lua
{ dir = "~/path/to/goto-history.nvim", opts = { debug = true } }
```

Useful commands (`make help` lists them):

| Command | What it does |
|---|---|
| `make test` | Run all tests. Needs only Neovim. |
| `make lint` | Static checks with luacheck. |
| `make format` | Format the code with stylua. |
| `make docs` | Check that the help file builds. |
| `make check` | Everything CI runs. Run this before you push. |

## How the code is organised

```
plugin/goto-history.lua     user commands, created at start-up
lua/goto-history/
  init.lua         public API: setup(), back(), forward(), clear(), get_trail(), open_log()
  constants.lua    values shared by several modules
  config.lua       default options, and checking what the user passed in
  log.lua          the in-memory log, and notifications
  utils.lua        helpers shared by several modules
  history.lua      the forward history kept for each window
  navigation.lua   one step back, one step forward
  health.lua       :checkhealth goto-history
tests/
  run.lua          runs every spec file, each in a fresh Neovim
  runner.lua       the small test framework (describe / it / assert)
  helpers.lua      helpers shared by the spec files
  spec/*_spec.lua  the tests
doc/goto-history.txt   the :help page
```

Each module only requires modules above it in this order, so there are no
circular requires:

```
constants  ←  log  ←  utils  ←  config, history  ←  navigation  ←  init
```

If you are new to the code, read `history.lua` first: the comment at the top
explains the one idea the plugin is built on.

## Code style

The goal is code a person can read top to bottom and understand the first
time, without knowing Neovim's API by heart.

**Write it step by step.** Prefer plain `if` statements, `for` loops and
named local functions over chains of `vim.tbl_*` calls, anonymous callbacks
and clever one-liners. Long and obvious beats short and clever.

```lua
-- Yes
local count = 0
for _, location in ipairs(locations) do
  if vim.api.nvim_buf_is_valid(location.buf) then
    count = count + 1
  end
end

-- No
local count = #vim.tbl_filter(function(l) return vim.api.nvim_buf_is_valid(l.buf) end, locations)
```

**Constants.**
- A value used by more than one file goes in `constants.lua`.
- A value used by one file only is a local constant at the top of that file.
- Both are `UPPER_SNAKE_CASE`, and neither is ever changed at runtime.
- No unexplained literals in the code (`"t"`, `1`, `"pop"`): give them a name.

**Helpers.**
- A helper used by more than one module goes in `utils.lua`.
- A helper used by one module is a `local function` in that module, above the
  code that uses it.

**Names.** Spell words out: `tagstack_index`, not `idx`; `location`, not
`loc`. Booleans read as questions: `is_valid`, `has_reported_file_error`.

**Comments** explain *why*, not *what*. Every module starts with a short
comment saying what it is for. Public functions have
[LuaLS annotations](https://luals.github.io/wiki/annotations/)
(`---@param`, `---@return`).

**Module layout.** In this order, with a divider comment for each section
used: requires, `local M = {}`, types, local constants, state, helpers,
public API, `return M`.

Formatting is done by stylua. Don't format by hand; run `make format`.

## Errors and logging

**Never throw at the user.** Every public function goes through
`utils.call_safely()`. If a bug in the plugin raises an error, the user sees a
one-line notification and the full stack trace goes to the log.

**Expected problems are handled where they happen.** Anything that can fail
for a normal reason (running `:pop`, switching buffer) is called with `pcall`
or `utils.run_command()`, and the failure is logged at the right level.

**Bad options never stop Neovim starting.** `config.lua` reports the problem
and uses the default instead.

**The log stays in memory.** It is never written to a file, holds the newest
500 lines, and `:GotoHistoryLog` shows it. Warnings and errors also go
through `vim.notify()`, so they reach `:messages` and LazyVim's notification
history like any other plugin's.

**Setup problems belong in `:checkhealth`.** If users could get something
wrong before the plugin even runs (a key taken by another mapping, no
language server), add a check to `health.lua` rather than a log message.

Choosing a log level:

| Level | Use for | Shown to the user? |
|---|---|---|
| `debug` | Every step, so someone can follow what happened. Recorded only with `debug = true`. | No, log only |
| `info` | Something notable that needs no action (forward history dropped because a buffer was deleted). | No, log only |
| `warn` | Something the user asked for didn't happen, and they can fix it (unsaved changes blocked `:pop`). | Yes |
| `error` | A bad option, or a bug in the plugin. | Yes |

Log messages use `%s` for every argument (they're passed through
`tostring()`), and describe locations with `utils.describe_location()`.

## Tests

Tests live in `tests/spec/`, one file per area (`navigation_spec.lua`,
`config_spec.lua`, ...). Each file runs in its own fresh Neovim, so tests in
different files cannot affect each other. Within a file, use `before_each`
to reset state.

```lua
local helpers = require("helpers")
local goto_history = require("goto-history")

local buffer_a = helpers.create_buffer("a.lua")
local buffer_b = helpers.create_buffer("b.lua")

describe("back", function()
  before_each(function()
    helpers.reset(buffer_a)
  end)

  it("returns to where the jump came from", function()
    helpers.jump_to_definition(buffer_b, 5)
    goto_history.back()
    helpers.assert_at(buffer_a, 1)
  end)
end)
```

Available checks: `assert.equals(expected, actual)`, `assert.is_true`,
`assert.is_false`, `assert.contains(text, fragment)`. Each takes an optional
last argument that is printed on failure.

Run one file with `nvim --headless --clean -l tests/run.lua tests/spec/navigation_spec.lua`.

**Operating systems.** CI runs the tests on Linux, macOS and Windows. Keep
code and tests portable:

- Build paths with `/`; Neovim accepts it on Windows too. Never hard-code
  `\`, `~` or `/tmp`: use `vim.fn.tempname()` and `vim.fn.stdpath()`.
- When a test needs a key press, feed it with
  `vim.api.nvim_feedkeys(vim.keycode("<M-i>"), "x", false)`, not with
  `:normal` and raw escape bytes.
- Key combinations that differ between operating systems belong in the
  `KEY_PRESETS` table in `tests/spec/keys_spec.lua`. Adding one row tests a
  new combination on every OS.
- The tests can only feed key codes, not physical key presses: what a
  terminal sends for Alt, Option or Cmd is up to the terminal. If you find a
  terminal that needs setup, add it to the table in
  `:help goto-history-keys` (`doc/goto-history.txt`).

On Windows without `make`, run the commands from the `Makefile` directly,
for example `nvim --headless --clean -l tests/run.lua`.

Every bug fix should come with a test that failed before the fix.

## Commit messages

This project uses [Conventional Commits](https://www.conventionalcommits.org/).
Pull requests are squash-merged, so the **pull request title** becomes the
commit message, and a check on the pull request tells you if it doesn't fit.
The prefix decides the next version number and where the change appears in
the changelog:

| Prefix | Use for | Version change (before 1.0) |
|---|---|---|
| `fix:` | A bug fix | 0.1.0 → 0.1.1 |
| `feat:` | A new feature | 0.1.0 → 0.2.0 |
| `feat!:` or `BREAKING CHANGE:` in the body | Changing or removing something users rely on | 0.1.0 → 0.2.0 (after 1.0: next major) |
| `docs:`, `test:`, `refactor:`, `ci:`, `chore:` | Everything else | No release on its own |

Examples:

```
fix: keep forward history when the target buffer is reloaded
feat: add option to also follow <C-]> jumps
docs: explain the debug option in the help file
```

## Opening a pull request

1. For anything bigger than a small fix, open an issue first so we can agree
   on the approach before you spend time on it.
2. Create a branch, make your change, and add or update tests.
3. Run `make check`.
4. Update `doc/goto-history.txt` if options, commands or behaviour
   changed. The README is the short pitch: only touch it if installing or the
   two keys change.
5. Open the pull request and fill in the template.

## Updating the demo

The GIF at the top of the README is recorded from a script, so anyone can
re-record it after a change instead of filming it by hand.

| File | What it is |
|---|---|
| `demo/demo.tape` | The recording script: every key press and pause. |
| `demo/init.lua` | The Neovim config used for the recording. It names each key just before it acts, flashes the line each jump lands on, and draws a "jump trail" panel from `get_trail()`. |
| `demo/project/` | The tiny Lua project the demo navigates. |
| `media/demo.gif` | The result. Commit it together with the change that made it. |

You need [VHS](https://github.com/charmbracelet/vhs), which uses `ttyd` and
`ffmpeg`, plus `lua-language-server` (for example from Mason). Then:

```sh
make demo
```

`make demo` looks for `lua-language-server` in Mason's folder; set
`MASON_BIN=/other/path` if yours is elsewhere. To try the demo by hand, run
`cd demo/project && nvim -u ../init.lua main.lua`.

Keep the GIF under 30 seconds and under 2 MB, so the README loads
quickly.

## How releases work

Releases are automatic; nobody edits version numbers or the changelog by hand.

1. Every push to `main` runs
   [release-please](https://github.com/googleapis/release-please). It keeps a
   pull request called `chore(main): release x.y.z` open, with the changelog
   built from the commit messages since the last release.
2. When a maintainer merges that pull request, release-please creates the git
   tag (`v0.2.0`) and the GitHub release.
3. If the repository has a `LUAROCKS_API_KEY` secret, the same workflow
   publishes the release to [LuaRocks](https://luarocks.org/).

lazy.nvim users who set `version = "*"` get only tagged releases.

One-time repository setup (maintainers):

- Settings → Actions → General → enable **Allow GitHub Actions to create and
  approve pull requests**, or release-please cannot open its pull request.
- Optional: add a `LUAROCKS_API_KEY` secret (from your luarocks.org account
  settings) to publish to LuaRocks.
- Optional: add a `RELEASE_PLEASE_TOKEN` secret (a fine-grained personal
  access token with contents and pull-request write access) so CI also runs
  on the release pull request.
- Settings → General → Pull Requests: allow **squash merging** only, with
  "Default to pull request title".
