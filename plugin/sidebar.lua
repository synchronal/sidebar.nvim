if vim.g.loaded_sidebar then
  return
end
vim.g.loaded_sidebar = true

if vim.fn.has('nvim-0.13') == 0 then
  vim.notify('sidebar.nvim requires Neovim 0.13 or later', vim.log.levels.ERROR)
  return
end

local command = vim.api.nvim_create_user_command

for name, method in pairs({
  SidebarOpen = 'open',
  SidebarClose = 'close',
  SidebarToggle = 'toggle',
  SidebarUpdate = 'update',
  SidebarFocus = 'focus',
}) do
  command(name, function()
    require('sidebar')[method]()
  end, { desc = 'Sidebar: ' .. method })
end

command('SidebarResize', function(args)
  local size = tonumber(args.args)
  if not size then
    vim.notify('SidebarResize: expected a number of columns', vim.log.levels.ERROR)
    return
  end
  require('sidebar').resize(size)
end, { nargs = 1, desc = 'Sidebar: resize' })
