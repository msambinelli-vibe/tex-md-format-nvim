if vim.g.loaded_latex_markdown_formatter == 1 then
  return
end
vim.g.loaded_latex_markdown_formatter = 1

require("latex_markdown_formatter").setup()
