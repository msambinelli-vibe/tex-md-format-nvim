local config_module = require("latex_markdown_formatter.config")
local wrap = require("latex_markdown_formatter.wrap")

local M = {}

local function trim(text)
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function unescaped_comment(text)
  for index = 1, #text do
    if text:sub(index, index) == "%" then
      local slashes = 0
      local before = index - 1
      while before > 0 and text:sub(before, before) == "\\" do
        slashes = slashes + 1
        before = before - 1
      end
      if slashes % 2 == 0 then
        return index
      end
    end
  end
end

local function begin_environment(text)
  return trim(text):match("^\\begin%s*{%s*([^}%s]+)%s*}")
end

local function end_environment(text)
  return trim(text):match("^\\end%s*{%s*([^}%s]+)%s*}")
end

local function environment_width(name, options)
  local configured = options.environment_indents[name]
  if configured == nil then
    return options.default_environment_indent
  end
  return configured
end

local function stack_width(stack, options)
  local result = 0
  for _, name in ipairs(stack) do
    result = result + environment_width(name, options)
  end
  return result
end

local function pop_environment(stack, name)
  if stack[#stack] == name then
    table.remove(stack)
    return
  end
  for index = #stack, 1, -1 do
    if stack[index] == name then
      for _ = #stack, index, -1 do
        table.remove(stack)
      end
      return
    end
  end
end

local function is_barrier(line)
  local stripped = trim(line)
  return stripped == ""
    or begin_environment(stripped) ~= nil
    or end_environment(stripped) ~= nil
    or stripped:match("^\\item[%s%[]") ~= nil
    or stripped:match("^\\[%a@]+%*?%s*[%[{]") ~= nil
    or unescaped_comment(line) ~= nil
end

function M.context(lines, last, options)
  local verbatim_set = config_module.as_set(options.verbatim_environments)
  local state = { stack = {}, verbatim = nil }
  for index = 1, math.min(last or #lines, #lines) do
    local line = lines[index]
    if state.verbatim then
      local ending = end_environment(line)
      if ending == state.verbatim then
        pop_environment(state.stack, ending)
        state.verbatim = nil
      end
    else
      local ending = end_environment(line)
      if ending then
        pop_environment(state.stack, ending)
      end
      local beginning = begin_environment(line)
      if beginning then
        state.stack[#state.stack + 1] = beginning
        if verbatim_set[beginning] then
          state.verbatim = beginning
        end
      end
    end
  end
  return state
end

function M.format(lines, config, initial)
  local options = config.latex
  local protected = config_module.as_set(options.protected_commands)
  local verbatim_set = config_module.as_set(options.verbatim_environments)
  local stack = {}
  for _, name in ipairs((initial and initial.stack) or {}) do
    stack[#stack + 1] = name
  end
  local verbatim = initial and initial.verbatim or nil
  local output = {}
  local index = 1

  local function append_wrapped(text, first_prefix, continuation_prefix)
    local wrapped = wrap.text(text, {
      max_width = config.max_width,
      first_prefix = first_prefix,
      continuation_prefix = continuation_prefix,
      protected_commands = protected,
    })
    for _, line in ipairs(wrapped) do
      output[#output + 1] = line
    end
  end

  while index <= #lines do
    local raw = lines[index]
    local stripped = trim(raw)

    if verbatim then
      output[#output + 1] = raw
      local ending = end_environment(raw)
      if ending == verbatim then
        pop_environment(stack, ending)
        verbatim = nil
      end
      index = index + 1
    elseif stripped == "" then
      output[#output + 1] = raw
      index = index + 1
    else
      local ending = end_environment(raw)
      local beginning = begin_environment(raw)
      if ending then
        pop_environment(stack, ending)
        output[#output + 1] = string.rep(" ", stack_width(stack, options)) .. stripped
        index = index + 1
      elseif beginning then
        output[#output + 1] = string.rep(" ", stack_width(stack, options)) .. stripped
        stack[#stack + 1] = beginning
        if verbatim_set[beginning] then
          verbatim = beginning
        end
        index = index + 1
      elseif unescaped_comment(raw) then
        output[#output + 1] = raw
        index = index + 1
      elseif stripped:match("^\\item[%s%[]") then
        local label, body = stripped:match("^\\item%s*(%b[])%s*(.*)$")
        if not label then
          body = stripped:match("^\\item%s+(.*)$") or ""
          label = ""
        end
        local parts = { body }
        local next_index = index + 1
        while next_index <= #lines and not is_barrier(lines[next_index]) do
          parts[#parts + 1] = trim(lines[next_index])
          next_index = next_index + 1
        end
        local environment_prefix = string.rep(" ", stack_width(stack, options))
        local item_prefix = environment_prefix .. string.rep(" ", options.item_indent) .. "\\item"
        if label ~= "" then
          item_prefix = item_prefix .. label
        end
        if table.concat(parts, " "):match("%S") then
          item_prefix = item_prefix .. " "
        end
        local continuation
        if options.item_continuation.style == "align_content" then
          continuation = string.rep(" ", #item_prefix)
        else
          continuation = environment_prefix .. string.rep(" ", options.item_indent)
        end
        append_wrapped(table.concat(parts, " "), item_prefix, continuation)
        if body == "" and #parts == 1 then
          output[#output + 1] = item_prefix
        end
        index = next_index
      elseif stripped:match("^\\[%a@]+%*?%s*[%[{]") then
        output[#output + 1] = string.rep(" ", stack_width(stack, options)) .. stripped
        index = index + 1
      else
        local parts = { stripped }
        local next_index = index + 1
        while next_index <= #lines and not is_barrier(lines[next_index]) do
          parts[#parts + 1] = trim(lines[next_index])
          next_index = next_index + 1
        end
        local prefix = string.rep(" ", stack_width(stack, options))
        append_wrapped(table.concat(parts, " "), prefix, prefix)
        index = next_index
      end
    end
  end
  return output
end

return M
