-- Static checks: run `make lint`. See CONTRIBUTING.md.
std = "luajit"
max_line_length = 120

-- `vim` is Neovim's API. Plugin code reads it; tests also replace fields
-- such as vim.notify, so it is writable.
globals = { "vim" }

-- The test runner provides these to every spec file.
files["tests/"] = {
  globals = { "describe", "it", "before_each", "assert" },
}
