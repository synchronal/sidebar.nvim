local M = {}

local DEBOUNCE_MS = 100

local handles = {} ---@type table<string, uv.uv_fs_event_t>
local pending = false

--- Watches exactly `dirs`, calling `on_change` (debounced) when an entry in one changes.
---@param dirs table<string, true>
---@param on_change fun()
function M.watch(dirs, on_change)
  for dir, handle in pairs(handles) do
    if not dirs[dir] then
      handle:close()
      handles[dir] = nil
    end
  end

  for dir in pairs(dirs) do
    if not handles[dir] then
      local handle = assert(vim.uv.new_fs_event())
      local started = handle:start(dir, {}, function()
        if pending then
          return
        end
        pending = true
        vim.defer_fn(function()
          pending = false
          on_change()
        end, DEBOUNCE_MS)
      end)
      if started then
        handles[dir] = handle
      else
        -- Unreadable directory, or out of inotify watches.
        handle:close()
      end
    end
  end
end

return M
