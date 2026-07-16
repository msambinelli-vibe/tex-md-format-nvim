local M = {}

M.defaults = {
  max_width = 80,
  latex = {
    default_environment_indent = 2,
    environment_indents = {
      itemize = 2,
      enumerate = 2,
      description = 2,
      theorem = 4,
    },
    item_indent = 0,
    item_continuation = { style = "align_content" },
    protected_commands = { "url", "href" },
    verbatim_environments = { "verbatim", "lstlisting", "minted" },
  },
  markdown = { preserve_fenced_code_blocks = true },
}

local function copy(value)
  if type(value) ~= "table" then
    return value
  end
  local result = {}
  for key, child in pairs(value) do
    result[key] = copy(child)
  end
  return result
end

local function merge(target, source)
  for key, value in pairs(source or {}) do
    if type(value) == "table" and type(target[key]) == "table" then
      if key == "protected_commands" or key == "verbatim_environments" then
        target[key] = copy(value)
      else
        merge(target[key], value)
      end
    else
      target[key] = copy(value)
    end
  end
  return target
end

local function nonnegative_integer(name, value)
  if type(value) ~= "number" or value < 0 or value % 1 ~= 0 then
    error(name .. " must be a non-negative integer", 3)
  end
end

function M.resolve(options)
  local config = merge(copy(M.defaults), options or {})
  if type(config.max_width) ~= "number" or config.max_width < 1 or config.max_width % 1 ~= 0 then
    error("max_width must be a positive integer", 2)
  end
  nonnegative_integer("latex.default_environment_indent", config.latex.default_environment_indent)
  nonnegative_integer("latex.item_indent", config.latex.item_indent)
  for environment, width in pairs(config.latex.environment_indents) do
    nonnegative_integer("indent for environment " .. tostring(environment), width)
  end
  local style = config.latex.item_continuation.style
  if style ~= "align_content" and style ~= "align_environment" then
    error("latex.item_continuation.style must be 'align_content' or 'align_environment'", 2)
  end
  return config
end

function M.as_set(values)
  local result = {}
  for _, value in ipairs(values or {}) do
    result[value] = true
  end
  return result
end

return M
