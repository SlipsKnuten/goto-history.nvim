# Everyday commands for working on the plugin. Run `make help` for a list.

NVIM ?= nvim
LUA_DIRS := lua plugin tests demo

# Where Mason installs lua-language-server, used by `make demo`.
MASON_BIN ?= $(HOME)/.local/share/nvim/mason/bin

.PHONY: help test lint format format-check docs check demo

help: ## Show this list
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{ printf "  make %-14s %s\n", $$1, $$2 }'

test: ## Run every test (needs only Neovim)
	$(NVIM) --headless --clean -l tests/run.lua

lint: ## Check the code with luacheck
	luacheck $(LUA_DIRS)

format: ## Format the code with stylua
	stylua $(LUA_DIRS)

format-check: ## Fail if any file is not formatted
	stylua --check $(LUA_DIRS)

docs: ## Check that the help file builds (doc/tags is not committed)
	$(NVIM) --headless --clean -c "try | helptags doc | catch | cquit 1 | endtry" -c "qall!"

check: format-check lint test docs ## Run everything CI runs

demo: ## Record media/demo.gif (needs vhs, ttyd, lua-language-server)
	PATH="$(MASON_BIN):$$PATH" vhs demo/demo.tape
