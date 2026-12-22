if vim.g.loaded_sidebar_nvim then
  return
end
vim.g.loaded_sidebar_nvim = true

if vim.fn.has('nvim-0.13') == 0 then
  vim.notify('sidebar.nvim requires Neovim 0.13 or later', vim.log.levels.ERROR)
  return
end

local command = vim.api.nvim_create_user_command

for name, method in pairs({
  SidebarNvimOpen = 'open',
  SidebarNvimClose = 'close',
  SidebarNvimToggle = 'toggle',
  SidebarNvimUpdate = 'update',
  SidebarNvimFocus = 'focus',
}) do
  command(name, function()
    require('sidebar-nvim')[method]()
  end, { desc = 'Sidebar: ' .. method })
end

command('SidebarNvimResize', function(args)
  local size = tonumber(args.args)
  if not size then
    vim.notify('SidebarNvimResize: expected a number of columns', vim.log.levels.ERROR)
    return
  end
  require('sidebar-nvim').resize(size)
end, { nargs = 1, desc = 'Sidebar: resize' })
