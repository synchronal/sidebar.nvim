local helpers = require('helpers')
local tree = require('sidebar-nvim.tree')

local eq = helpers.eq

---@param overrides? table
---@return sidebar.FilesConfig
local function options(overrides)
  return vim.tbl_extend('force', { show_hidden = false, ignored_paths = {} }, overrides or {})
end

---@param entries sidebar.Entry[]
---@return string[]
local function summarize(entries)
  return vim.tbl_map(function(entry)
    return ('%d %s %s'):format(entry.depth, entry.type, entry.name)
  end, entries)
end

return {
  ['sorts directories before files, then by name'] = function()
    local dir = helpers.directory({ 'b.txt', 'a.txt', 'z/', 'y/' })
    eq(
      { '0 directory y', '0 directory z', '0 file a.txt', '0 file b.txt' },
      summarize(tree.list(dir, {}, options()))
    )
  end,

  ['descends only into expanded directories'] = function()
    local dir = helpers.directory({ 'a/b/c.txt', 'd/e.txt' })
    eq(
      { '0 directory a', '1 directory b', '0 directory d' },
      summarize(tree.list(dir, { [dir .. '/a'] = true }, options()))
    )
  end,

  ['lists hidden entries only when asked'] = function()
    local dir = helpers.directory({ '.hidden', 'shown' })
    eq({ '0 file shown' }, summarize(tree.list(dir, {}, options())))
    eq(
      { '0 file .hidden', '0 file shown' },
      summarize(tree.list(dir, {}, options({ show_hidden = true })))
    )
  end,

  ['omits ignored paths'] = function()
    local dir = helpers.directory({ 'node_modules/', 'src/' })
    eq(
      { '0 directory src' },
      summarize(tree.list(dir, {}, options({ ignored_paths = { '/node_modules$' } })))
    )
  end,

  ['resolves symlinks, and lists dangling ones as files'] = function()
    local dir = helpers.directory({ 'target/' })
    assert(vim.uv.fs_symlink(dir .. '/target', dir .. '/link'))
    assert(vim.uv.fs_symlink(dir .. '/missing', dir .. '/dangling'))
    eq(
      { '0 directory link', '0 directory target', '0 file dangling' },
      summarize(tree.list(dir, {}, options()))
    )
  end,

  ['reports a directory that cannot be read'] = function()
    local dir = helpers.directory({})
    local entries = tree.list(dir .. '/missing', {}, options())
    eq(1, #entries)
    eq('error', entries[1].type)
    assert(entries[1].name:find('ENOENT'), entries[1].name)
  end,

  ['does not expand special characters in paths'] = function()
    local dir = helpers.directory({ '$HOME/a' })
    eq(
      { '0 directory $HOME', '1 file a' },
      summarize(tree.list(dir, { [dir .. '/$HOME'] = true }, options()))
    )
  end,
}
