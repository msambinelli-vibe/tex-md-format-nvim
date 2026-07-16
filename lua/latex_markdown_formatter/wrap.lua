local scanner = require("latex_markdown_formatter.scanner")

local M = {}

local function width(text)
  if _G.vim and vim.fn and vim.fn.strdisplaywidth then
    return vim.fn.strdisplaywidth(text)
  end
  return #text
end

function M.text(text, options)
  options = options or {}
  local maximum = options.max_width or 80
  local first_prefix = options.first_prefix or ""
  local continuation_prefix = options.continuation_prefix or first_prefix
  local tokens = scanner.scan(text, {
    protected_commands = options.protected_commands,
    protect_inline_code = options.protect_inline_code,
  })
  local lines = {}
  local content = ""
  local prefix = first_prefix

  local function flush()
    if content ~= "" then
      lines[#lines + 1] = prefix .. content
      content = ""
      prefix = continuation_prefix
    end
  end

  for _, token in ipairs(tokens) do
    local separator = content ~= "" and token.space_before and " " or ""
    local candidate = content .. separator .. token.text
    if content ~= "" and width(prefix .. candidate) > maximum then
      flush()
      separator = ""
      candidate = token.text
    end
    content = candidate
    if scanner.ends_sentence(token) then
      flush()
    end
  end
  flush()
  return lines
end

return M
