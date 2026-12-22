---@class sidebar.FilesConfig
---@field show_hidden boolean List entries whose name starts with "."
---@field ignored_paths string[] Lua patterns matched against absolute paths

---@class sidebar.Config
---@field open boolean Open the sidebar when Neovim starts
---@field side 'left'|'right'
---@field initial_width integer
---@field files sidebar.FilesConfig

local M = {}

---@type sidebar.Config
local defaults = {
  open = false,
  side = 'left',
  initial_width = 35,
  files = {
    show_hidden = false,
    ignored_paths = { '%.git$' },
  },
}

---@param opts? table
---@return sidebar.Config
function M.resolve(opts)
  local config = vim.tbl_deep_extend('force', defaults, opts or {})

  vim.validate('open', config.open, 'boolean')
  vim.validate('side', config.side, function(side)
    return side == 'left' or side == 'right'
  end, '"left" or "right"')
  vim.validate('initial_width', config.initial_width, 'number')
  vim.validate('files.show_hidden', config.files.show_hidden, 'boolean')
  vim.validate('files.ignored_paths', config.files.ignored_paths, 'table')

  return config
end

return M
