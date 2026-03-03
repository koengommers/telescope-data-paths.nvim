local telescope = require("telescope")
local conf = require("telescope.config").values
local finders = require("telescope.finders")
local pickers = require("telescope.pickers")

local supported_filetypes = {
  json = true,
  yaml = true,
  helm = true,
}

local function is_supported(filetype)
  return supported_filetypes[filetype] ~= nil
end

local function collect_paths(bufnr, parser)
  local tree = parser:parse()[1]
  local root = tree:root()

  local results = {}

  local function walk(node, prefix)
    prefix = prefix or ""

    local type = node:type()

    -- Objects
    if type == "pair" or type == "block_mapping_pair" then
      local key_node = node:field("key")[1]
      local value_node = node:field("value")[1]

      if key_node then
        local key = vim.treesitter.get_node_text(key_node, bufnr)
        key = key:gsub("^[\"']", ""):gsub("[\"']$", "")

        local current = prefix == "" and key or (prefix .. "." .. key)

        local row, col = node:start()

        table.insert(results, {
          path = current,
          lnum = row + 1,
          col = col + 1,
        })

        if value_node then
          walk(value_node, current)
        end
      end

    -- Arrays
    elseif type == "array" or type == "block_sequence" then
      local index = 0
      for child in node:iter_children() do
        local child_type = child:type()

        if child_type ~= "," and child_type ~= "-" then
          local current = prefix .. "[" .. index .. "]"

          local row, col = child:start()
          table.insert(results, {
            path = current,
            lnum = row + 1,
            col = col + 1,
          })

          walk(child, current)
          index = index + 1
        end
      end
    else
      for child in node:iter_children() do
        walk(child, prefix)
      end
    end
  end

  walk(root, "")
  return results
end

local open_picker = function(opts)
  opts = opts or {}

  local bufnr = vim.api.nvim_get_current_buf()

  local filetype = vim.bo[bufnr].filetype
  if not is_supported(filetype) then
    vim.notify("Filetype not supported", vim.log.levels.WARN)
    return {}
  end

  local parser = vim.treesitter.get_parser(bufnr, filetype, { error = false })
  if not parser then
    vim.notify("Parser not found, run :TSInstall " .. filetype, vim.log.levels.WARN)
    return {}
  end

  local paths = collect_paths(bufnr, parser)

  pickers
    .new(opts, {
      prompt_title = "Data Paths",
      finder = finders.new_table({
        results = paths,
        entry_maker = function(entry)
          return {
            value = entry.path,
            display = entry.path,
            ordinal = entry.path,
            filename = vim.api.nvim_buf_get_name(bufnr),
            lnum = entry.lnum,
            col = entry.col,
          }
        end,
      }),
      sorter = conf.generic_sorter(opts),
      previewer = conf.grep_previewer(opts),
    })
    :find()
end

return telescope.register_extension({
  exports = {
    data_paths = open_picker,
  },
})
