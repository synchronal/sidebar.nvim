---@class sidebar.Entry
---@field name string
---@field path string
---@field type 'directory'|'file'|'error'
---@field depth integer

local M = {}

---@param path string
---@param type string?
---@return 'directory'|'file'|nil
local function resolve_type(path, type)
  if type == 'link' or type == 'unknown' then
    local stat = vim.uv.fs_stat(path)
    -- A dangling link has no target to stat, but is still worth listing.
    type = stat and stat.type or 'file'
  end
  if type == 'directory' or type == 'file' then
    return type
  end
end

---@param name string
---@param path string
---@param opts sidebar.FilesConfig
---@return boolean
local function is_visible(name, path, opts)
  if not opts.show_hidden and vim.startswith(name, '.') then
    return false
  end
  for _, pattern in ipairs(opts.ignored_paths) do
    if path:find(pattern) then
      return false
    end
  end
  return true
end

--- Lists `dir`, descending into the directories present in `expanded`.
--- Directories sort before files; both sort by name.
---@param dir string
---@param expanded table<string, true>
---@param opts sidebar.FilesConfig
---@param depth? integer
---@return sidebar.Entry[]
function M.list(dir, expanded, opts, depth)
  depth = depth or 0
  local entries = {} ---@type sidebar.Entry[]

  for name, type, err in vim.fs.dir(dir, { plain = true, err = true }) do
    if err then
      return { { name = err, path = dir, type = 'error', depth = depth } }
    end
    local path = vim.fs.joinpath(dir, name)
    local entry_type = resolve_type(path, type)
    if entry_type and is_visible(name, path, opts) then
      table.insert(entries, { name = name, path = path, type = entry_type, depth = depth })
    end
  end

  table.sort(entries, function(a, b)
    if a.type ~= b.type then
      return a.type == 'directory'
    end
    return a.name < b.name
  end)

  local result = {} ---@type sidebar.Entry[]
  for _, entry in ipairs(entries) do
    table.insert(result, entry)
    if entry.type == 'directory' and expanded[entry.path] then
      vim.list_extend(result, M.list(entry.path, expanded, opts, depth + 1))
    end
  end
  return result
end

return M
