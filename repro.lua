-- Minimal config for reproducing a bug, without your own config.
--
--   nvim -u repro.lua path/to/some/file
--
-- Add whatever else is needed to show the bug (for example a language server
-- plugin) to `spec`, then paste this file into the bug report.

vim.env.LAZY_STDPATH = ".repro"
load(vim.fn.system("curl -s https://raw.githubusercontent.com/folke/lazy.nvim/main/bootstrap.lua"))()

require("lazy.minit").repro({
  spec = {
    {
      "SlipsKnuten/tagstack-history.nvim",
      opts = { log_level = "debug" },
    },
  },
})
