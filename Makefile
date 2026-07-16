.PHONY: test

test:
	lua tests/run.lua
	NVIM_LOG_FILE=/tmp/latex-markdown-formatter-nvim.log nvim --headless -u NONE -i NONE -n -c "luafile tests/headless.lua" -c "qa!"
