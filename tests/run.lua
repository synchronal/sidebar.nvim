-- Runs every `tests/*_test.lua` in its own Neovim process:
--
--   nvim -l tests/run.lua [file...]
--
-- A test file returns a table of test functions, keyed by description.

local script = _G.arg[0]
local root = vim.fs.dirname(vim.fs.dirname(vim.fs.abspath(script)))

---@param file string
---@return integer exit_code
local function run_file(file)
  vim.opt.runtimepath:prepend(root)
  package.path = root .. '/tests/?.lua;' .. package.path
  vim.cmd.runtime('plugin/sidebar-nvim.lua')

  local tests = dofile(file)
  local names = vim.tbl_keys(tests)
  table.sort(names)

  local failures = 0
  for _, name in ipairs(names) do
    local ok, err = xpcall(tests[name], debug.traceback)
    print(('%s %s: %s'):format(ok and 'ok  ' or 'FAIL', vim.fs.basename(file), name))
    if not ok then
      failures = failures + 1
      print(err)
    end
  end
  return failures > 0 and 1 or 0
end

if vim.env.SIDEBAR_TEST_FILE then
  os.exit(run_file(vim.env.SIDEBAR_TEST_FILE))
end

local files = #_G.arg > 0 and _G.arg or vim.fn.glob(root .. '/tests/*_test.lua', true, true)
local exit_code = 0
for _, file in ipairs(files) do
  local result = vim
    .system({ vim.v.progpath, '--clean', '-l', script }, {
      env = { SIDEBAR_TEST_FILE = vim.fs.abspath(file) },
      text = true,
    })
    :wait(60000)
  io.write(result.stdout, result.stderr)
  if result.code ~= 0 then
    exit_code = 1
  end
end
os.exit(exit_code)
