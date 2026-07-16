local config_module = require("latex_markdown_formatter.config")
local core = require("latex_markdown_formatter.core")

local M = { config = config_module.resolve() }

local function current_buffer(buffer)
  return buffer and buffer ~= 0 and buffer or vim.api.nvim_get_current_buf()
end

local function text_position(lines, row, column)
  local count = 0
  for index = 1, math.min(row - 1, #lines) do
    count = count + select(2, lines[index]:gsub("%S", ""))
  end
  local current = lines[row] or ""
  count = count + select(2, current:sub(1, column):gsub("%S", ""))
  return count
end

local function position_for_text(lines, target)
  local seen = 0
  for row, line in ipairs(lines) do
    for column = 1, #line do
      if line:sub(column, column):match("%S") then
        if seen == target then
          return row, column - 1
        end
        seen = seen + 1
      end
    end
  end
  return math.max(1, #lines), #(lines[#lines] or "")
end

function M.format_range(buffer, first, last)
  buffer = current_buffer(buffer)
  local all_lines = vim.api.nvim_buf_get_lines(buffer, 0, -1, false)
  first = math.max(1, first)
  last = math.min(#all_lines, last)
  if first > last then
    return
  end
  local filetype = vim.bo[buffer].filetype
  if not core.language(filetype) then
    vim.notify("latex_markdown_formatter: unsupported filetype " .. filetype, vim.log.levels.WARN)
    return
  end
  local window = vim.fn.bufwinid(buffer)
  local view = window ~= -1 and vim.api.nvim_win_call(window, vim.fn.winsaveview) or nil
  local cursor = window ~= -1 and vim.api.nvim_win_get_cursor(window) or nil
  local selected = {}
  for index = first, last do
    selected[#selected + 1] = all_lines[index]
  end
  local initial = core.context(all_lines, first - 1, filetype, M.config)
  local formatted = core.format(selected, filetype, M.config, initial)
  local target
  if cursor and cursor[1] >= first and cursor[1] <= last then
    target = text_position(selected, cursor[1] - first + 1, cursor[2])
  end
  vim.api.nvim_buf_set_lines(buffer, first - 1, last, false, formatted)
  if window ~= -1 then
    if target then
      local row, column = position_for_text(formatted, target)
      vim.api.nvim_win_set_cursor(window, { first + row - 1, column })
    elseif cursor and cursor[1] > last then
      vim.api.nvim_win_set_cursor(window, { cursor[1] + #formatted - #selected, cursor[2] })
    end
    if view then
      view.lnum = vim.api.nvim_win_get_cursor(window)[1]
      pcall(vim.api.nvim_win_call, window, function()
        vim.fn.winrestview(view)
      end)
    end
  end
end

function M.format_buffer(buffer)
  buffer = current_buffer(buffer)
  M.format_range(buffer, 1, vim.api.nvim_buf_line_count(buffer))
end

function M.format_paragraph(buffer)
  buffer = current_buffer(buffer)
  local window = vim.fn.bufwinid(buffer)
  if window == -1 then
    return
  end
  local lines = vim.api.nvim_buf_get_lines(buffer, 0, -1, false)
  local row = vim.api.nvim_win_get_cursor(window)[1]
  local first, last = core.paragraph_range(lines, row, vim.bo[buffer].filetype)
  M.format_range(buffer, first, last)
end

function M.format_visual(buffer)
  buffer = current_buffer(buffer)
  local first = vim.api.nvim_buf_get_mark(buffer, "<")[1]
  local last = vim.api.nvim_buf_get_mark(buffer, ">")[1]
  if first > 0 and last > 0 then
    M.format_range(buffer, math.min(first, last), math.max(first, last))
  end
end

function M.setup(options)
  M.config = config_module.resolve(options)
  vim.api.nvim_create_user_command("LatexMarkdownFormatBuffer", function()
    M.format_buffer(0)
  end, { desc = "Format the current LaTeX or Markdown buffer", force = true })
  vim.api.nvim_create_user_command("LatexMarkdownFormatParagraph", function()
    M.format_paragraph(0)
  end, { desc = "Format the paragraph under the cursor", force = true })
  vim.api.nvim_create_user_command("LatexMarkdownFormatVisual", function(command)
    M.format_range(0, command.line1, command.line2)
  end, { desc = "Format the selected lines", range = true, force = true })
end

M.core = core

return M
