# latex-markdown-formatter.nvim

A structured LaTeX and Markdown formatter for Neovim. It formats a whole buffer, the paragraph under the cursor, or a Visual-line range while keeping math, protected LaTeX commands, verbatim environments, and Markdown fences intact.

## Requirements

- Neovim 0.8 or newer
- No external formatter or Lua dependency

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "your-name/latex-markdown-formatter.nvim",
  ft = { "tex", "plaintex", "markdown" },
  opts = {},
}
```

With [packer.nvim](https://github.com/wbthomason/packer.nvim):

```lua
use({
  "your-name/latex-markdown-formatter.nvim",
  config = function()
    require("latex_markdown_formatter").setup()
  end,
})
```

With vim-plug:

```vim
Plug 'your-name/latex-markdown-formatter.nvim'
lua require('latex_markdown_formatter').setup()
```

Replace `your-name` with the repository owner. For local development, add this directory to `runtimepath` and call `setup()`.

## Configuration

```lua
require("latex_markdown_formatter").setup({
  max_width = 80,
  latex = {
    default_environment_indent = 2,
    environment_indents = {
      itemize = 2,
      enumerate = 2,
      description = 2,
      theorem = 4,
    },
    -- Extra spaces before an \item, in addition to its environment indent.
    item_indent = 0,
    item_continuation = {
      style = "align_content", -- or "align_environment"
    },
    protected_commands = { "mycustomcommand", "url", "href" },
    verbatim_environments = { "verbatim", "lstlisting", "minted" },
  },
  markdown = {
    preserve_fenced_code_blocks = true,
  },
})
```

User-provided command and environment lists replace the defaults; keyed `environment_indents` entries merge with them. All indentation values are non-negative numbers of spaces.

`align_content` places continuation lines below the first character of item text:

```latex
  \item A long item begins here and
        continues here.
```

`align_environment` places them at the `\item` indentation:

```latex
  \item A long item begins here and
  continues here.
```

## Commands and mappings

- `:LatexMarkdownFormatBuffer` formats the entire buffer.
- `:LatexMarkdownFormatParagraph` formats the paragraph containing the cursor.
- `:'<,'>LatexMarkdownFormatVisual` formats the selected lines. Calling the command from Visual mode supplies this range automatically.

The same operations are Lua functions:

```lua
local formatter = require("latex_markdown_formatter")

vim.keymap.set("n", "<leader>fb", formatter.format_buffer, { desc = "Format buffer" })
vim.keymap.set("n", "<leader>fp", formatter.format_paragraph, { desc = "Format paragraph" })
vim.keymap.set("x", "<leader>f", ":LatexMarkdownFormatVisual<CR>", { desc = "Format selection" })

-- An explicit 1-based inclusive line range is also available.
formatter.format_range(0, 10, 20)
```

Each operation changes the buffer with one API replacement, so it creates one undo entry. The plugin saves the window view and maps a cursor within the changed range back to the same approximate non-whitespace text position.

## Formatting behavior

Text is tokenized rather than rewritten with a chain of substitutions. Whitespace between ordinary prose tokens is normalized, lines prefer to end at sentence punctuation, and remaining text wraps at whitespace before `max_width`.

The scanner recognizes `$...$`, `$$...$$`, `\(...\)`, and `\[...\]`, including escaped dollar signs. A complete math span is one token. A long span moves to a new line; math itself is never split and may exceed the width when it occupies its line.

Configured protected commands consume consecutive balanced `{...}` and `[...]` arguments, including nested braces. This means constructs such as `\href{a}{b}` and `\mycommand{outer {nested} value}` remain indivisible. If an indivisible protected construct is itself wider than the configured limit, preserving valid syntax takes precedence over the width limit.

The LaTeX formatter maintains an environment stack and sums configured indentation at every nesting level. It treats unescaped `%` comments and command-only lines conservatively. Configured verbatim environments are copied without modification. The Markdown formatter preserves fenced and inline code, headings, Setext headings, link definitions, HTML-like lines, tables, hard breaks, and indented code conservatively; prose and simple list items are reflowed.

## Architecture

- `scanner.lua` is a character-level scanner for whitespace adjacency, math delimiters, escaping, and balanced protected-command arguments.
- `wrap.lua` performs width-aware, sentence-preferred wrapping over scanner tokens.
- `latex.lua` is a state machine for nested and verbatim environments, structural commands, paragraphs, and list items.
- `markdown.lua` is a state machine for fences and Markdown block types.
- `core.lua` dispatches pure-Lua formatting and derives state for partial-buffer ranges.
- `init.lua` is the Neovim adapter for commands, ranges, view/cursor restoration, and one-shot buffer edits.

## Tests

Run both the pure-Lua suite and a headless Neovim integration test:

```sh
make test
```

The suite covers sentence wrapping, all major math behavior, escaped dollars, balanced protected commands, nested/environment-specific indentation, both list continuation styles, verbatim and fenced-code preservation, Markdown lists, blank lines, configuration replacement, and partial-range context.
