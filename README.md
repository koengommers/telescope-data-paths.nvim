# telescope-data-paths

`telescope-data-paths.nvim` is a Telescope.nvim extension that lets you browse paths inside JSON and YAML files and jump directly to them. Allowing easy navigation for large config files.

For example, given:

```json
{
  "foo": {
    "bar": "someValue",
    "items": [
      { "name": "a" },
      { "name": "b" }
    ]
  }
}
```

The picker will show:

```
foo
foo.bar
foo.items
foo.items[0]
foo.items[0].name
foo.items[1]
foo.items[1].name
```

## Requirements

* Neovim >= 0.9
* Telescope.nvim
* nvim-treesitter
* Tree-sitter parsers for JSON/YAML

Install the required parsers:

```vim
" If you want to use it with JSON
:TSInstall json

" If you want to use it with YAML
:TSInstall yaml
```

## Installation

### lazy.nvim

Add `koengommers/telescope-data-paths.nvim` to the dependencies of Telescope and call `require("telescope").load_extension("data_paths")` in your configuration. Example setup:

```lua
{
  "nvim-telescope/telescope.nvim",
  dependencies = {
    -- other dependencies here
    "koengommers/telescope-data-paths.nvim",
  },
  config = function()
    -- other configuration here
    require("telescope").load_extension("data_paths")
  end,
}
```

## Usage

In a JSON or YAML buffer, run:

```vim
:Telescope data_paths
```

Or with lua:

```lua
require("telescope").extensions.data_paths.data_paths()
```
