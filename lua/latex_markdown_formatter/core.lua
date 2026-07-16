local config_module = require("latex_markdown_formatter.config")
local latex = require("latex_markdown_formatter.latex")
local markdown = require("latex_markdown_formatter.markdown")

local M = {}

function M.language(filetype)
  if filetype == "tex" or filetype == "plaintex" or filetype == "latex" then
    return "latex"
  end
  if filetype == "markdown" or filetype == "md" then
    return "markdown"
  end
end

function M.format(lines, filetype, options, initial)
  local config = config_module.resolve(options)
  local language = M.language(filetype) or filetype
  if language == "latex" then
    return latex.format(lines, config, initial)
  elseif language == "markdown" then
    return markdown.format(lines, config, initial)
  end
  error("unsupported filetype: " .. tostring(filetype), 2)
end

function M.context(lines, last, filetype, options)
  local config = config_module.resolve(options)
  local language = M.language(filetype) or filetype
  if language == "latex" then
    return latex.context(lines, last, config.latex)
  elseif language == "markdown" then
    return markdown.context(lines, last, config.markdown)
  end
  error("unsupported filetype: " .. tostring(filetype), 2)
end

function M.paragraph_range(lines, cursor_line, filetype)
  local language = M.language(filetype) or filetype
  local function latex_kind(line)
    if not line or line:match("^%s*$") then
      return "blank"
    end
    local stripped = line:gsub("^%s+", "")
    if stripped:match("^\\item[%s%[]") then
      return "item"
    end
    if
      stripped:match("^\\begin%s*{")
      or stripped:match("^\\end%s*{")
      or stripped:match("^%%")
      or stripped:match("^\\[%a@]+%*?%s*[%[{]")
    then
      return "structure"
    end
    return "text"
  end
  local function markdown_kind(line)
    if not line or line:match("^%s*$") then
      return "blank"
    end
    if line:match("^%s*[-+*]%s+") or line:match("^%s*%d+[.)]%s+") then
      return "item"
    end
    if
      line:match("^%s*[`~][`~][`~]")
      or line:match("^%s*#")
      or line:match("^%s*>%s?")
      or line:match("^%s*%[[^]]+%]:")
    then
      return "structure"
    end
    return "text"
  end
  local classify = language == "latex" and latex_kind or markdown_kind
  local kind = classify(lines[cursor_line])
  if kind == "blank" or kind == "structure" then
    return cursor_line, cursor_line
  end
  local first = cursor_line
  if kind == "text" then
    while first > 1 and classify(lines[first - 1]) == "text" do
      first = first - 1
    end
    if first > 1 and classify(lines[first - 1]) == "item" then
      first = first - 1
      kind = "item"
    end
  end
  local last = cursor_line
  while last < #lines and classify(lines[last + 1]) == "text" do
    last = last + 1
  end
  return first, last
end

return M
