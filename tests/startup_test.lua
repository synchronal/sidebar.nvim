local helpers = require('helpers')

local root = vim.fs.dirname(vim.fs.dirname(vim.fs.abspath(vim.env.SIDEBAR_TEST_FILE)))

--- Starts Neovim with `open = true`, then runs `commands`.
---@param commands string[]
---@return vim.SystemCompleted
local function start(commands)
  local args = { vim.v.progpath, '--clean', '--headless' }
  vim.list_extend(args, { '--cmd', 'set runtimepath^=' .. vim.fn.fnameescape(root) })
  vim.list_extend(args, { '--cmd', 'lua require("sidebar-nvim").setup({ open = true })' })
  for _, command in ipairs(commands) do
    -- Autocommands run in the order they were created, so the sidebar is open by then.
    vim.list_extend(args, { '-c', ('autocmd VimEnter * ++nested %s'):format(command) })
  end
  return vim.system(args, { cwd = helpers.directory({}), text = true }):wait(10000)
end

return {
  ['opens at startup when configured'] = function()
    local result = start({
      'lua io.stdout:write(tostring(require("sidebar-nvim").is_open()))',
      'qall',
    })
    helpers.eq({ 0, 'true' }, { result.code, result.stdout })
  end,

  [':quit in the only file window exits Neovim'] = function()
    local result = start({ 'quit' })
    helpers.eq({ 0, 0 }, { result.code, result.signal })
  end,
}
