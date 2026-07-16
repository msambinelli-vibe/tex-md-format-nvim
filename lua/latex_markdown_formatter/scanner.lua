local M = {}

local function escaped(text, position)
  local count = 0
  position = position - 1
  while position > 0 and text:sub(position, position) == "\\" do
    count = count + 1
    position = position - 1
  end
  return count % 2 == 1
end

local function balanced_end(text, position, opening, closing)
  local depth = 0
  for index = position, #text do
    local character = text:sub(index, index)
    if not escaped(text, index) then
      if character == opening then
        depth = depth + 1
      elseif character == closing then
        depth = depth - 1
        if depth == 0 then
          return index
        end
      end
    end
  end
end

local function math_end(text, position, opening)
  local closing = ({ ["$"] = "$", ["$$"] = "$$", ["\\("] = "\\)", ["\\["] = "\\]" })[opening]
  local index = position + #opening
  while index <= #text - #closing + 1 do
    if text:sub(index, index + #closing - 1) == closing and not escaped(text, index) then
      if opening ~= "$" or (text:sub(index - 1, index - 1) ~= "$" and text:sub(index + 1, index + 1) ~= "$") then
        return index + #closing - 1
      end
    end
    index = index + 1
  end
end

local function opening_math(text, position)
  if escaped(text, position) then
    return nil
  end
  local pair = text:sub(position, position + 1)
  if pair == "$$" or pair == "\\(" or pair == "\\[" then
    return pair
  end
  if text:sub(position, position) == "$" then
    return "$"
  end
end

local function inline_code_end(text, position)
  if text:sub(position, position) ~= "`" then
    return nil
  end
  local run_end = position
  while text:sub(run_end + 1, run_end + 1) == "`" do
    run_end = run_end + 1
  end
  local marker = text:sub(position, run_end)
  local search = run_end + 1
  while search <= #text do
    local opening, closing = text:find(marker, search, true)
    if not opening then
      return nil
    end
    if text:sub(opening - 1, opening - 1) ~= "`" and text:sub(closing + 1, closing + 1) ~= "`" then
      return closing
    end
    search = closing + 1
  end
end

local function protected_end(text, position, protected)
  if text:sub(position, position) ~= "\\" then
    return nil
  end
  local name = text:sub(position):match("^\\([%a@]+)")
  if not name or not protected[name] then
    return nil
  end
  local index = position + #name + 1
  local last = index - 1
  if text:sub(index, index) == "*" then
    last = index
    index = index + 1
  end
  local found = false
  while index <= #text do
    local relative_end = text:sub(index):match("^%s*()")
    local whitespace_end = index + relative_end - 2
    local character = text:sub(whitespace_end + 1, whitespace_end + 1)
    local closing = character == "{" and "}" or character == "[" and "]" or nil
    if not closing then
      break
    end
    local finish = balanced_end(text, whitespace_end + 1, character, closing)
    if not finish then
      return #text
    end
    found = true
    last = finish
    index = finish + 1
  end
  return found and last or nil
end

function M.scan(text, options)
  options = options or {}
  local protected = options.protected_commands or {}
  local tokens = {}
  local index = 1
  local had_space = false
  while index <= #text do
    if text:sub(index, index):match("%s") then
      had_space = true
      index = index + 1
    else
      local finish
      local kind
      if options.protect_inline_code then
        finish = inline_code_end(text, index)
        kind = finish and "protected" or nil
      end
      local opening = not finish and opening_math(text, index) or nil
      if opening then
        finish = math_end(text, index, opening)
        kind = finish and "math" or nil
      end
      if not finish then
        finish = protected_end(text, index, protected)
        kind = finish and "protected" or nil
      end
      if finish then
        tokens[#tokens + 1] = {
          text = text:sub(index, finish),
          kind = kind,
          space_before = had_space,
        }
        index = finish + 1
      else
        local start = index
        index = index + 1
        while index <= #text and not text:sub(index, index):match("%s") do
          if
            (options.protect_inline_code and inline_code_end(text, index))
            or opening_math(text, index)
            or protected_end(text, index, protected)
          then
            break
          end
          index = index + 1
        end
        tokens[#tokens + 1] = {
          text = text:sub(start, index - 1),
          kind = "text",
          space_before = had_space,
        }
      end
      had_space = false
    end
  end
  return tokens
end

function M.ends_sentence(token)
  return token.kind == "text" and token.text:match("[.!?][\"')%]}]*$") ~= nil
end

M.is_escaped = escaped
M.balanced_end = balanced_end

return M
