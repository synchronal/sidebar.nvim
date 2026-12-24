local helpers = require('helpers')
local sidebar = require('sidebar')

local api = vim.api
local eq = helpers.eq

---@return integer
local function sidebar_window()
  for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
    if vim.bo[api.nvim_win_get_buf(win)].filetype == 'sidebar' then
      return win
    end
  end
  error('the sidebar is not open')
end

---@return integer
local function sidebar_width()
  return api.nvim_win_get_width(sidebar_window())
end

---@return string[]
local function entries()
  return api.nvim_buf_get_lines(api.nvim_win_get_buf(sidebar_window()), 1, -1, true)
end

---@param line string
local function press_enter_on(line)
  sidebar.focus()
  for index, text in ipairs(entries()) do
    if text == line then
      api.nvim_win_set_cursor(0, { index + 1, 0 })
      api.nvim_feedkeys(vim.keycode('<CR>'), 'xt', false)
      return
    end
  end
  error('no such line: ' .. line)
end

--- Wraps a test so that it starts with one window, in a directory containing `paths`.
---@param paths string[]
---@param test fun(dir: string)
---@param opts? table
---@return fun()
local function with(paths, test, opts)
  return function()
    sidebar.close()
    vim.cmd('silent! tabonly! | silent! only! | enew!')
    local dir = helpers.directory(paths)
    vim.cmd.cd(dir)
    sidebar.setup(opts)
    test(dir)
  end
end

return {
  ['opens on the configured side without taking focus'] = with({ 'a' }, function()
    local win = api.nvim_get_current_win()
    sidebar.open()
    eq(win, api.nvim_get_current_win())
    eq({ win, sidebar_window() }, api.nvim_tabpage_list_wins(0))
    eq(20, sidebar_width())
  end, { side = 'right', initial_width = 20 }),

  ['opens immediately when configured after startup'] = with({}, function()
    eq(true, sidebar.is_open())
  end, { open = true }),

  ['keeps its width when other windows are split'] = with({}, function()
    vim.cmd('vsplit | vsplit')
    sidebar.open()
    eq(25, sidebar_width())
    vim.cmd('vsplit | wincmd =')
    eq(25, sidebar_width())
  end, { initial_width = 25 }),

  ['commands open, resize, focus, toggle and close'] = with({}, function()
    vim.cmd.SidebarOpen()
    eq(true, sidebar.is_open())
    vim.cmd.SidebarResize('15')
    eq(15, sidebar_width())
    vim.cmd.SidebarFocus()
    eq(sidebar_window(), api.nvim_get_current_win())
    vim.cmd.SidebarToggle()
    eq(false, sidebar.is_open())
    vim.cmd.SidebarToggle()
    eq(15, sidebar_width())
    vim.cmd.SidebarClose()
    eq(false, sidebar.is_open())
  end),

  ['shows the working directory as a title'] = with({}, function(dir)
    sidebar.open()
    eq(
      { vim.fn.fnamemodify(dir, ':~') },
      api.nvim_buf_get_lines(api.nvim_win_get_buf(sidebar_window()), 0, -1, true)
    )
  end),

  ['expands and collapses directories'] = with({ 'dir/file', 'top' }, function()
    sidebar.open()
    eq({ '▸ dir', '  top' }, entries())
    press_enter_on('▸ dir')
    eq({ '▾ dir', '    file', '  top' }, entries())
    press_enter_on('▾ dir')
    eq({ '▸ dir', '  top' }, entries())
  end),

  ['opens files in the previous window'] = with({ 'a', 'b' }, function(dir)
    vim.cmd.vsplit()
    vim.cmd.wincmd('l')
    local win = api.nvim_get_current_win()
    press_enter_on('  b')
    eq(win, api.nvim_get_current_win())
    eq(dir .. '/b', api.nvim_buf_get_name(0))
  end),

  ['opens files with special characters in their names'] = with({ '% #|$HOME' }, function(dir)
    press_enter_on('  % #|$HOME')
    eq(dir .. '/% #|$HOME', api.nvim_buf_get_name(0))
  end),

  ['lists names containing newlines'] = with({ 'a\nb' }, function()
    sidebar.open()
    eq({ '  a^@b' }, entries())
  end),

  ['opens files in a new window when the sidebar is the only one'] = with({ 'a' }, function(dir)
    vim.go.number = true
    local win = api.nvim_get_current_win()
    sidebar.focus()
    api.nvim_win_close(win, true)

    press_enter_on('  a')
    eq(dir .. '/a', api.nvim_buf_get_name(0))
    eq(2, #api.nvim_tabpage_list_wins(0))
    eq(35, sidebar_width())
    eq(false, vim.wo.winfixbuf)
    eq(false, vim.wo.winfixwidth)
    eq(true, vim.wo.number)

    vim.go.number = false
  end),

  ['closes when it is the only window'] = with({}, function()
    local win = api.nvim_get_current_win()
    sidebar.focus()
    api.nvim_win_close(win, true)
    sidebar.close()
    eq(false, sidebar.is_open())
    eq(1, #api.nvim_list_wins())
  end),

  ['follows changes on disk, keeping the cursor on its entry'] = with({ 'b' }, function(dir)
    sidebar.focus()
    api.nvim_win_set_cursor(0, { 2, 0 })
    helpers.create(dir .. '/a')
    assert(vim.wait(5000, function()
      return vim.deep_equal(entries(), { '  a', '  b' })
    end))
    eq(3, api.nvim_win_get_cursor(0)[1])
  end),

  ['follows changes in expanded directories'] = with({ 'dir/a' }, function(dir)
    press_enter_on('▸ dir')
    helpers.create(dir .. '/dir/b')
    assert(vim.wait(5000, function()
      return vim.deep_equal(entries(), { '▾ dir', '    a', '    b' })
    end))
  end),

  ['follows the working directory, but not :lcd'] = with({ 'one/a', 'two/b' }, function(dir)
    sidebar.open()
    vim.cmd.lcd(dir .. '/one')
    eq({ '▸ one', '▸ two' }, entries())
    vim.cmd.tcd(dir .. '/two')
    eq({ '  b' }, entries())
    vim.cmd.cd(dir)
  end),

  ['opens in other tabpages, and closes in all of them'] = with({}, function()
    sidebar.open()
    vim.cmd.tabnew()
    eq(true, sidebar.is_open())
    sidebar.close()
    eq(false, sidebar.is_open({ any_tabpage = true }))
  end),

  ['refuses to display other buffers'] = with({ 'a' }, function(dir)
    sidebar.focus()
    eq(false, pcall(vim.cmd.edit, dir .. '/a'))
    eq('sidebar', vim.bo.filetype)
  end),

  ['closes with the last other window in a tabpage'] = with({}, function()
    vim.cmd.tabnew()
    sidebar.open()
    vim.cmd.quit()
    eq(1, #api.nvim_list_tabpages())
  end),

  ['stays open when :quit is refused'] = with({}, function()
    vim.bo.bufhidden = 'wipe'
    vim.bo.modified = true
    sidebar.open()
    eq(false, pcall(vim.cmd.quit))
    assert(vim.wait(1000, sidebar.is_open))
    vim.bo.modified = false
  end),

  ['is left out of sessions'] = with({ 'a' }, function(dir)
    vim.cmd.edit(dir .. '/a')
    sidebar.open()
    local session = vim.fn.tempname()
    vim.cmd.mksession(session)
    eq(true, sidebar.is_open())
    sidebar.close()
    vim.cmd('silent source ' .. session)
    eq(1, #api.nvim_list_wins())
    eq(dir .. '/a', api.nvim_buf_get_name(0))
  end),

  ['keeps its highlights when the colorscheme changes'] = with({}, function()
    vim.cmd.colorscheme('habamax')
    eq('Directory', api.nvim_get_hl(0, { name = 'SidebarTitle' }).link)
  end),

  ['blends icon colors with the foreground, following the colorscheme'] = with({ 'a' }, function()
    local function define_icon()
      api.nvim_set_hl(0, 'DevIconA', { fg = 0xff0000, ctermfg = 9 })
    end
    local function icon_highlight()
      return api.nvim_get_hl(0, { name = 'SidebarDevIconA' })
    end
    package.loaded['nvim-web-devicons'] = {
      get_icon = function()
        return 'x', 'DevIconA'
      end,
    }

    define_icon()
    api.nvim_set_hl(0, 'Normal', { fg = 0xe0e0e0 })
    sidebar.open()
    eq({ fg = 0xf73838, ctermfg = 9 }, icon_highlight())

    local autocmd = api.nvim_create_autocmd('ColorScheme', {
      callback = function()
        define_icon()
        api.nvim_set_hl(0, 'Normal', { fg = 0x202020 })
      end,
    })
    vim.cmd.colorscheme('habamax')
    local updated = vim.wait(1000, function()
      return icon_highlight().fg == 0xc70808
    end)
    api.nvim_del_autocmd(autocmd)
    package.loaded['nvim-web-devicons'] = nil
    assert(updated, 'the icon color did not follow the colorscheme')
  end),

  ['rejects invalid configuration'] = with({}, function()
    eq(false, pcall(sidebar.setup, { side = 'top' }))
  end),
}
