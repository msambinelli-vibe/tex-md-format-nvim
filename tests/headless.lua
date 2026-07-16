local root = vim.fn.getcwd()
vim.opt.runtimepath:prepend(root)

local formatter = require("latex_markdown_formatter")
formatter.setup({ max_width = 20 })

vim.cmd("enew")
vim.bo.filetype = "markdown"
local original = { "First sentence. Second sentence." }
vim.api.nvim_buf_set_lines(0, 0, -1, false, original)
local undo_levels = vim.bo.undolevels
vim.bo.undolevels = -1
vim.bo.undolevels = undo_levels
vim.api.nvim_win_set_cursor(0, { 1, 7 })
formatter.format_buffer(0)

local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
assert(vim.deep_equal(lines, { "First sentence.", "Second sentence." }), vim.inspect(lines))
assert(vim.api.nvim_get_commands({})["LatexMarkdownFormatBuffer"] ~= nil)
vim.cmd("undo")
assert(vim.deep_equal(vim.api.nvim_buf_get_lines(0, 0, -1, false), original), "formatting did not undo in one step")

print("headless Neovim integration test passed")
