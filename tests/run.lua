package.path = "./lua/?.lua;./lua/?/init.lua;" .. package.path

local config = require("latex_markdown_formatter.config")
local core = require("latex_markdown_formatter.core")
local scanner = require("latex_markdown_formatter.scanner")

local passed = 0
local failed = 0

local function render(value)
  if type(value) ~= "table" then
    return tostring(value)
  end
  local parts = {}
  for _, item in ipairs(value) do
    parts[#parts + 1] = string.format("%q", item)
  end
  return "{" .. table.concat(parts, ", ") .. "}"
end

local function equal(actual, expected, name)
  local same = type(actual) == type(expected)
  if same and type(actual) == "table" then
    same = #actual == #expected
    for index = 1, math.max(#actual, #expected) do
      same = same and actual[index] == expected[index]
    end
  elseif same then
    same = actual == expected
  end
  if same then
    passed = passed + 1
    io.write("ok - " .. name .. "\n")
  else
    failed = failed + 1
    io.write("not ok - " .. name .. "\n  expected: " .. render(expected) .. "\n  actual:   " .. render(actual) .. "\n")
  end
end

local function options(overrides)
  return config.resolve(overrides)
end

local function format(lines, language, overrides)
  return core.format(lines, language, options(overrides))
end

equal(format({ "First sentence. Second sentence." }, "markdown"), {
  "First sentence.",
  "Second sentence.",
}, "sentences receive preferred line breaks")

equal(format({ "one two three four five" }, "markdown", { max_width = 13 }), {
  "one two three",
  "four five",
}, "ordinary text wraps before maximum width")

equal(format({ "alpha beta gamma $x + y$ tail." }, "markdown", { max_width = 20 }), {
  "alpha beta gamma",
  "$x + y$ tail.",
}, "inline dollar math moves as an indivisible token")

equal(format({ "prefix \\(x + y = z\\) suffix." }, "markdown", { max_width = 18 }), {
  "prefix",
  "\\(x + y = z\\)",
  "suffix.",
}, "parenthesized math is indivisible")

equal(format({ "$$abcdefghijklmnopqrstuvwxyz$$" }, "markdown", { max_width = 12 }), {
  "$$abcdefghijklmnopqrstuvwxyz$$",
}, "an overlong math-only line is retained")

equal(format({ "before \\[a + b = c\\] after." }, "markdown", { max_width = 18 }), {
  "before",
  "\\[a + b = c\\]",
  "after.",
}, "bracketed display math is indivisible")

local escaped_tokens = scanner.scan("Price is \\$5, not math.", { protected_commands = {} })
local math_count = 0
for _, token in ipairs(escaped_tokens) do
  if token.kind == "math" then
    math_count = math_count + 1
  end
end
equal(math_count, 0, "escaped dollar signs are not math delimiters")

local protected_tokens = scanner.scan("a \\safe{outer {nested} value} b", {
  protected_commands = { safe = true },
})
equal(
  protected_tokens[2] and protected_tokens[2].text,
  "\\safe{outer {nested} value}",
  "protected commands use balanced braces"
)
equal(protected_tokens[2] and protected_tokens[2].kind, "protected", "protected command token is marked indivisible")

local multiple_arguments = scanner.scan("\\href{https://example.test/a}{a label}", {
  protected_commands = { href = true },
})
equal(#multiple_arguments, 1, "all consecutive protected-command arguments stay together")

equal(
  format(
    {
      "\\begin{itemize}",
      "\\item This item has enough words to continue onto another line.",
      "\\end{itemize}",
    },
    "latex",
    {
      max_width = 35,
      latex = { item_indent = 0, item_continuation = { style = "align_content" } },
    }
  ),
  {
    "\\begin{itemize}",
    "  \\item This item has enough words",
    "        to continue onto another",
    "        line.",
    "\\end{itemize}",
  },
  "list continuation can align with item content"
)

equal(
  format(
    {
      "\\begin{itemize}",
      "\\item This item has enough words to continue onto another line.",
      "\\end{itemize}",
    },
    "latex",
    {
      max_width = 35,
      latex = { item_indent = 0, item_continuation = { style = "align_environment" } },
    }
  ),
  {
    "\\begin{itemize}",
    "  \\item This item has enough words",
    "  to continue onto another line.",
    "\\end{itemize}",
  },
  "list continuation can align with environment content"
)

equal(
  format({
    "\\begin{itemize}",
    "\\begin{theorem}",
    "Some theorem text.",
    "\\end{theorem}",
    "\\end{itemize}",
  }, "latex"),
  {
    "\\begin{itemize}",
    "  \\begin{theorem}",
    "      Some theorem text.",
    "  \\end{theorem}",
    "\\end{itemize}",
  },
  "nested environments use environment-specific indentation"
)

equal(
  format({
    "\\begin{minted}{lua}",
    "  local    x=1 -- unchanged",
    "\\end{minted}",
  }, "latex"),
  {
    "\\begin{minted}{lua}",
    "  local    x=1 -- unchanged",
    "\\end{minted}",
  },
  "verbatim-like LaTeX regions are byte-for-byte preserved"
)

equal(
  format({
    "Before text.",
    "```lua",
    "local    x = 1",
    "```",
    "After text.",
  }, "markdown"),
  {
    "Before text.",
    "```lua",
    "local    x = 1",
    "```",
    "After text.",
  },
  "Markdown fenced code blocks are preserved"
)

equal(format({ "- a list item with several words to wrap neatly" }, "markdown", { max_width = 25 }), {
  "- a list item with",
  "  several words to wrap",
  "  neatly",
}, "Markdown lists use a hanging indent")

equal(format({ "Text with `code containing spaces` after it." }, "markdown", { max_width = 24 }), {
  "Text with",
  "`code containing spaces`",
  "after it.",
}, "Markdown inline code spans are indivisible")

equal(
  format({ "one", "", "", "two" }, "markdown"),
  { "one", "", "", "two" },
  "blank lines and paragraph boundaries are preserved"
)

local replaced = options({ latex = { protected_commands = { "only_this" }, verbatim_environments = {} } })
equal(replaced.latex.protected_commands, { "only_this" }, "configured lists replace defaults")
equal(replaced.latex.verbatim_environments, {}, "configured lists can be cleared")
equal(
  options({ latex = {}, markdown = {} }).latex.default_environment_indent,
  2,
  "empty configuration sections retain defaults"
)

local range = { "outside", "\\begin{theorem}", "inside words." }
local context = core.context(range, 2, "latex", options())
equal(context.stack, { "theorem" }, "range formatting derives surrounding environment state")
equal(
  core.format({ range[3] }, "latex", options(), context),
  { "    inside words." },
  "range formatting applies surrounding indentation"
)

local first, last = core.paragraph_range({ "- first item", "  continuation", "- second item" }, 2, "markdown")
equal({ first, last }, { 1, 2 }, "paragraph selection does not consume an adjacent list item")

io.write(string.format("\n%d passed; %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
