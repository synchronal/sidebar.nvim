local config = require('sidebar.config')
local tree = require('sidebar.tree')
local watcher = require('sidebar.watcher')

local api = vim.api

local M = {}

local ns = api.nvim_create_namespace('sidebar')

local options ---@type sidebar.Config?
local width ---@type integer
local buf ---@type integer?
local entries = {} ---@type sidebar.Entry[]
local expanded = {} ---@type table<string, true>

--- Buffer lines above the first entry.
local HEADER_LINES = 1

--- Proportion of the `Normal` foreground in icon colors. Lower is more saturated.
local ICON_BLEND = 0.25

local highlights = {
  SidebarTitle = 'Directory',
  SidebarDirectory = 'Directory',
  SidebarError = 'DiagnosticError',
}

local window_options = {
  colorcolumn = '',
  cursorcolumn = false,
  foldcolumn = '0',
  foldenable = false,
  list = false,
  number = false,
  relativenumber = false,
  signcolumn = 'no',
  spell = false,
  statuscolumn = '',
  winfixbuf = true,
  winfixwidth = true,
  wrap = false,
}

---@return sidebar.Config
local function ensure_setup()
  if not options then
    M.setup()
  end
  return assert(options)
end

---@param win integer
---@return boolean
local function is_split(win)
  return api.nvim_win_get_config(win).relative == ''
end

---@return integer[]
local function sidebar_windows()
  return buf and vim.fn.win_findbuf(buf) or {}
end

--- The sidebar window in the current tabpage.
---@return integer?
local function sidebar_window()
  local tab = api.nvim_get_current_tabpage()
  for _, win in ipairs(sidebar_windows()) do
    if api.nvim_win_get_tabpage(win) == tab then
      return win
    end
  end
end

--- Non-floating windows in the current tabpage, other than the sidebar.
---@return integer[]
local function other_windows()
  local sidebar = sidebar_window()
  return vim.tbl_filter(function(win)
    return win ~= sidebar and is_split(win)
  end, api.nvim_tabpage_list_wins(0))
end

--- Copies the highlight group `source`, blending its foreground with that of `Normal`.
--- Saturated icon colors are hard to read.
---@param source string
---@return string name
local function define_blended_highlight(source)
  local highlight = api.nvim_get_hl(0, { name = source, link = false })
  local normal_fg = api.nvim_get_hl(0, { name = 'Normal', link = false }).fg
    or (vim.o.background == 'dark' and 0xffffff or 0x000000)

  if highlight.fg then
    local blended = 0
    for _, shift in ipairs({ 16, 8, 0 }) do
      local source_channel = bit.band(bit.rshift(highlight.fg, shift), 0xff)
      local normal_channel = bit.band(bit.rshift(normal_fg, shift), 0xff)
      local channel = source_channel + (normal_channel - source_channel) * ICON_BLEND
      blended = blended * 256 + math.floor(channel)
    end
    highlight.fg = blended
  end

  local name = 'Sidebar' .. source
  api.nvim_set_hl(0, name, highlight --[[@as vim.api.keyset.highlight]])
  return name
end

---@param entry sidebar.Entry
---@return string text
---@return string? highlight
---@return integer highlight_end
local function format_entry(entry)
  local indent = ('  '):rep(entry.depth)
  -- File names may contain newlines, which are invalid in buffer lines.
  local name = vim.fn.strtrans(entry.name)

  if entry.type == 'directory' then
    local text = indent .. (expanded[entry.path] and '▾ ' or '▸ ') .. name
    return text, 'SidebarDirectory', #text
  elseif entry.type == 'error' then
    local text = indent .. '  ' .. name
    return text, 'SidebarError', #text
  end

  local has_devicons, devicons = pcall(require, 'nvim-web-devicons')
  if has_devicons then
    local icon, highlight = devicons.get_icon(entry.name, nil, { default = true })
    local prefix = indent .. icon .. ' '
    return prefix .. name, highlight and define_blended_highlight(highlight), #prefix
  end
  return indent .. '  ' .. name, nil, 0
end

---@param win integer
---@return sidebar.Entry?
local function entry_at_cursor(win)
  return entries[api.nvim_win_get_cursor(win)[1] - HEADER_LINES]
end

---@param win integer
---@param root string
local function render(win, root)
  local selected = entry_at_cursor(win)

  entries = tree.list(root, expanded, ensure_setup())

  local title = vim.fn.strtrans(vim.fn.fnamemodify(root, ':~'))
  local lines = { title }
  local marks = { { highlight = 'SidebarTitle', end_col = #title } }
  for _, entry in ipairs(entries) do
    local text, highlight, end_col = format_entry(entry)
    table.insert(lines, text)
    table.insert(marks, { highlight = highlight, end_col = end_col })
  end

  local buffer = api.nvim_win_get_buf(win)
  vim.bo[buffer].modifiable = true
  api.nvim_buf_set_lines(buffer, 0, -1, true, lines)
  vim.bo[buffer].modifiable = false

  api.nvim_buf_clear_namespace(buffer, ns, 0, -1)
  for row, mark in ipairs(marks) do
    if mark.highlight then
      api.nvim_buf_set_extmark(buffer, ns, row - 1, 0, {
        end_col = mark.end_col,
        hl_group = mark.highlight,
      })
    end
  end

  -- Keep the cursor on the same entry when entries appear or disappear above it.
  if selected then
    for index, entry in ipairs(entries) do
      if entry.path == selected.path then
        api.nvim_win_set_cursor(win, { index + HEADER_LINES, 0 })
        break
      end
    end
  end
end

--- Re-reads the listed directories.
function M.update()
  local win = sidebar_window()
  if not win then
    if not M.is_open({ any_tabpage = true }) then
      watcher.watch({}, M.update)
    end
    return
  end

  -- The current tabpage's directory.
  local root = vim.fn.getcwd(-1, 0)
  render(win, root)

  local dirs = { [root] = true }
  for _, entry in ipairs(entries) do
    if entry.type == 'directory' and expanded[entry.path] then
      dirs[entry.path] = true
    end
  end
  watcher.watch(dirs, M.update)
end

--- Opens and enters a window beside the sidebar `win`, showing a new empty buffer.
---@param win integer
local function open_window_beside(win)
  local split = ensure_setup().side == 'left' and 'right' or 'left'
  local empty = api.nvim_create_buf(true, false)
  api.nvim_open_win(empty, true, { split = split, win = win })
  M.resize(width)
end

---@param path string
local function open_file(path)
  local candidates = vim.tbl_filter(function(win)
    return vim.fn.win_gettype(win) == '' and not vim.wo[win].winfixbuf
  end, other_windows())
  local previous = vim.fn.win_getid(vim.fn.winnr('#'))

  if vim.list_contains(candidates, previous) then
    api.nvim_set_current_win(previous)
  elseif candidates[1] then
    api.nvim_set_current_win(candidates[1])
  else
    open_window_beside(assert(sidebar_window()))
  end
  vim.cmd.edit({ args = { path }, magic = { file = false, bar = false } })
end

--- Opens the file, or expands or collapses the directory, under the cursor.
local function activate()
  local entry = entry_at_cursor(0)
  if not entry then
    return
  end
  if entry.type == 'file' then
    open_file(entry.path)
  elseif entry.type == 'directory' then
    expanded[entry.path] = not expanded[entry.path] or nil
    M.update()
  end
end

---@return integer
local function ensure_buffer()
  if buf and api.nvim_buf_is_loaded(buf) then
    return buf
  end

  buf = api.nvim_create_buf(false, true)
  entries = {}
  vim.bo[buf].modifiable = false
  vim.bo[buf].filetype = 'sidebar'

  vim.keymap.set('n', '<CR>', activate, { buf = buf, nowait = true, desc = 'Open entry' })
  vim.keymap.set('n', 'q', M.close, { buf = buf, nowait = true, desc = 'Close sidebar' })
  return buf
end

--- Whether the sidebar is open in the current tabpage, or in any tabpage.
---@param opts? { any_tabpage?: boolean }
---@return boolean
function M.is_open(opts)
  if opts and opts.any_tabpage then
    return #sidebar_windows() > 0
  end
  return sidebar_window() ~= nil
end

---@param opts? { focus?: boolean }
function M.open(opts)
  local side = ensure_setup().side

  local win = sidebar_window()
  if not win then
    win = api.nvim_open_win(ensure_buffer(), false, { split = side, win = -1, width = width })
    for name, value in pairs(window_options) do
      vim.wo[win][0][name] = value
    end
  end
  M.update()

  if opts and opts.focus then
    api.nvim_set_current_win(win)
  end
end

--- Closes the sidebar in every tabpage.
function M.close()
  for _, win in ipairs(sidebar_windows()) do
    -- Neovim refuses to close its last window.
    if #vim.tbl_filter(is_split, api.nvim_list_wins()) == 1 then
      open_window_beside(win)
    end
    api.nvim_win_close(win, true)
  end
  M.update()
end

---@param opts? { focus?: boolean }
function M.toggle(opts)
  if M.is_open() then
    M.close()
  else
    M.open(opts)
  end
end

--- Enters the sidebar, opening it if necessary.
function M.focus()
  M.open({ focus = true })
end

---@param size integer
function M.resize(size)
  local side = ensure_setup().side
  width = size
  for _, win in ipairs(sidebar_windows()) do
    api.nvim_win_resize(win, size, -1, { anchor = side })
  end
end

--- Closes the sidebar along with the tabpage's last other window, so that `:quit` closes the
--- tabpage or exits Neovim.
local function on_quit_pre()
  local quitting = api.nvim_get_current_win()
  local sidebar = sidebar_window()
  if not sidebar or not vim.deep_equal(other_windows(), { quitting }) then
    return
  end

  api.nvim_win_close(sidebar, true)
  vim.schedule(function()
    -- `:quit` was refused, e.g. because of unsaved changes.
    if api.nvim_win_is_valid(quitting) then
      M.open()
    end
  end)
end

local function create_autocmds()
  local group = api.nvim_create_augroup('sidebar', { clear = true })

  ---@param events vim.api.keyset.events|vim.api.keyset.events[]
  ---@param callback fun()
  local function on(events, callback)
    api.nvim_create_autocmd(events, { group = group, callback = callback })
  end

  on('DirChanged', M.update)
  -- Picks up changes that the watcher missed.
  on({ 'FocusGained', 'VimResume' }, M.update)
  -- Icon colors depend on the colorscheme. Scheduled so that nvim-web-devicons updates first.
  on('ColorScheme', vim.schedule_wrap(M.update))
  api.nvim_create_autocmd('OptionSet', {
    group = group,
    pattern = 'background',
    callback = vim.schedule_wrap(M.update),
  })
  on('QuitPre', on_quit_pre)
  on('TabEnter', function()
    if M.is_open({ any_tabpage = true }) then
      M.open()
    end
  end)

  -- Keeps the sidebar out of session files.
  local reopen = false
  on('SessionWritePre', function()
    reopen = M.is_open()
    M.close()
  end)
  on('SessionWritePost', function()
    if reopen then
      M.open()
    end
  end)
end

---@param opts? table See |sidebar-config|
function M.setup(opts)
  options = config.resolve(opts)
  width = options.initial_width

  for name, link in pairs(highlights) do
    api.nvim_set_hl(0, name, { link = link, default = true })
  end
  create_autocmds()

  if options.open then
    if vim.v.vim_did_enter == 1 then
      M.open()
    else
      api.nvim_create_autocmd('VimEnter', {
        group = 'sidebar',
        once = true,
        callback = function()
          M.open()
        end,
      })
    end
  end
end

return M
