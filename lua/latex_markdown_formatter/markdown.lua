local wrap = require("latex_markdown_formatter.wrap")

local M = {}

local function trim(text)
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function fence(line)
  local marker = line:match("^%s*([`~][`~][`~]+)")
  if not marker then
    return nil
  end
  local character = marker:sub(1, 1)
  if marker:match("^" .. character .. "+$") then
    return { character = character, length = #marker }
  end
end

local function closes_fence(line, active)
  local marker = line:match("^%s*([`~][`~][`~]+)%s*$")
  return marker and marker:sub(1, 1) == active.character and #marker >= active.length
end

local function list_prefix(line)
  return line:match("^(%s*[-+*]%s+)") or line:match("^(%s*%d+[.)]%s+)")
end

local function quote_prefix(line)
  return line:match("^(%s*>%s?)")
end

local function structural(line)
  local stripped = trim(line)
  return stripped == ""
    or fence(line) ~= nil
    or stripped:match("^#{1,6}%s") ~= nil
    or stripped:match("^[-*_][-*_ ]+%s*$") ~= nil
    or stripped:match("^%[[^]]+%]:") ~= nil
    or stripped:match("^<[%a!/]") ~= nil
    or line:match("^    %S") ~= nil
    or line:match("%s%s$") ~= nil
    or stripped:find("|", 1, true) ~= nil
    or list_prefix(line) ~= nil
    or quote_prefix(line) ~= nil
end

function M.context(lines, last, options)
  local active
  if not options.preserve_fenced_code_blocks then
    return { fence = nil, document_start = (last or #lines) == 0 }
  end
  for index = 1, math.min(last or #lines, #lines) do
    if active then
      if closes_fence(lines[index], active) then
        active = nil
      end
    else
      active = fence(lines[index])
    end
  end
  return { fence = active, document_start = (last or #lines) == 0 }
end

function M.format(lines, config, initial)
  local output = {}
  local active = initial and initial.fence or nil
  local preserve_fences = config.markdown.preserve_fenced_code_blocks
  local index = 1

  local function append_wrapped(text, first, continuation)
    for _, line in
      ipairs(wrap.text(text, {
        max_width = config.max_width,
        first_prefix = first or "",
        continuation_prefix = continuation or first or "",
        protected_commands = {},
        protect_inline_code = true,
      }))
    do
      output[#output + 1] = line
    end
  end

  while index <= #lines do
    local raw = lines[index]
    if preserve_fences and active then
      output[#output + 1] = raw
      if closes_fence(raw, active) then
        active = nil
      end
      index = index + 1
    elseif preserve_fences and fence(raw) then
      active = fence(raw)
      output[#output + 1] = raw
      index = index + 1
    elseif index == 1 and (not initial or initial.document_start) and trim(raw) == "---" then
      local closing
      for candidate = index + 1, #lines do
        if trim(lines[candidate]) == "---" then
          closing = candidate
          break
        end
      end
      if not closing then
        output[#output + 1] = raw
        index = index + 1
      else
        output[#output + 1] = raw
        index = index + 1
        while index <= closing do
          output[#output + 1] = lines[index]
          index = index + 1
        end
      end
    elseif index < #lines and lines[index + 1]:match("^%s*[=-]+%s*$") then
      output[#output + 1] = raw
      output[#output + 1] = lines[index + 1]
      index = index + 2
    elseif trim(raw) == "" or structural(raw) and not list_prefix(raw) and not quote_prefix(raw) then
      output[#output + 1] = raw
      index = index + 1
    else
      local prefix = list_prefix(raw) or quote_prefix(raw)
      local body = prefix and raw:sub(#prefix + 1) or trim(raw)
      local parts = { trim(body) }
      local next_index = index + 1
      while next_index <= #lines and not structural(lines[next_index]) do
        parts[#parts + 1] = trim(lines[next_index])
        next_index = next_index + 1
      end
      if prefix then
        append_wrapped(table.concat(parts, " "), prefix, string.rep(" ", #prefix))
      else
        append_wrapped(table.concat(parts, " "), "", "")
      end
      index = next_index
    end
  end
  return output
end

return M
