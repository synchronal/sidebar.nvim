local M = {}

---@param path string A path ending in "/" creates a directory
function M.create(path)
  if vim.endswith(path, '/') then
    vim.fn.mkdir(path, 'p')
  else
    vim.fn.mkdir(vim.fs.dirname(path), 'p')
    vim.fn.writefile({}, path)
  end
end

--- Creates a temporary directory containing `paths`.
---@param paths string[]
---@return string
function M.directory(paths)
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, 'p')
  -- The temporary directory is behind a symlink on macOS.
  dir = assert(vim.uv.fs_realpath(dir))
  for _, path in ipairs(paths) do
    M.create(dir .. '/' .. path)
  end
  return dir
end

---@param expected any
---@param actual any
function M.eq(expected, actual)
  if not vim.deep_equal(expected, actual) then
    error(('expected %s\n     got %s'):format(vim.inspect(expected), vim.inspect(actual)), 2)
  end
end

return M
