# sidebar.nvim

A sidebar for Neovim that lists the files in the working directory.

## Installation

With `vim.pack`:

```lua
vim.pack.add({ 'https://github.com/synchronal/sidebar.nvim' })
require('sidebar-nvim').setup()
```

File icons appear if [nvim-web-devicons] is installed.

## Usage

`:SidebarNvimToggle` opens and closes the sidebar. In it, `<CR>` or `e` opens
the file, or expands the directory, under the cursor, and `q` closes the
sidebar.

Default options:

```lua
require('sidebar-nvim').setup({
  open = false, -- open when Neovim starts
  side = 'left', -- or 'right'
  initial_width = 35,
  files = {
    show_hidden = false, -- list names starting with "."
    ignored_paths = { '%.git$' }, -- Lua patterns, matched against absolute paths
  },
})
```

See [`:help sidebar-nvim`] for all commands and functions.

## Development

Development uses [medic]://github.com/synchronal/medic-rs):

```shell
brew install synchronal/tap/medic

medic doctor # set up a workstation
medic test   # run tests
medic audit  # check formatting, types, and lints
medic shipit # audit, update, test, and push
```

`nvim -l tests/run.lua tests/tree_test.lua` runs a single test file.


## References

- [sidebar-nvim/sidebar.nvim] - Archived project that inspired this.
  
[medic]: https://github.com/synchronal/medic-rs)
[nvim-web-devicons]: https://github.com/nvim-tree/nvim-web-devicons
[sidebar-nvim/sidebar.nvim]: https://github.com/sidebar-nvim/sidebar.nvim
[`:help sidebar-nvim`]: doc/sidebar-nvim.txt