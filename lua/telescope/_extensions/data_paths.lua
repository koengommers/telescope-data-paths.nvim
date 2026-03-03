local telescope = require("telescope")
local conf = require("telescope.config").values
local finders = require("telescope.finders")
local pickers = require("telescope.pickers")

local supported_filetypes = {
  json = true,
  yaml = true,
  javascript = true,
  javascriptreact = true,
  typescript = true,
  typescriptreact = true,
}

local function is_supported(filetype)
  return supported_filetypes[filetype] ~= nil
end

local get_start_node = function(bufnr, parser)
  local filetype = vim.bo[bufnr].filetype
  local tree = parser:parse()[1]
  local root = tree:root()

  local function climb_object(node)
    while node and node:type() ~= "object" do
      node = node:parent()
    end
    if not node then
      return nil
    end

    local parent = node:parent()
    while parent and parent:type() == "object" do
      node = parent
      parent = parent:parent()
    end
    return node
  end

  -- root for json and yaml
  if filetype == "json" or filetype == "yaml" then
    return root
  end

  -- find object under cursor
  local cursor_row, cursor_col = unpack(vim.api.nvim_win_get_cursor(0))
  local cursor_node = root:named_descendant_for_range(cursor_row, cursor_col, cursor_row, cursor_col)
  local object_node = climb_object(cursor_node)
  if object_node then
    return object_node
  end

  -- else find next object
  local next_object_node = nil
  local language = vim.treesitter.language.get_lang(filetype)
  if language == nil then
    vim.notify("Language not found", vim.log.levels.WARN)
    return nil
  end
  local query = vim.treesitter.query.parse(language, "(object) @object")
  for _, match in query:iter_matches(root, bufnr, 0, -1) do
    for _, nodes in pairs(match) do
      for _, node in ipairs(nodes) do
        local start_row, start_col = node:range()
        if start_row > cursor_row or (start_row == cursor_row and start_col > cursor_col) then
          next_object_node = node
          break
        end
      end
      if next_object_node then
        break
      end
    end
    if next_object_node then
      break
    end
  end
  return next_object_node
end

local function collect_paths(bufnr, parser)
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

  local start_node = get_start_node(bufnr, parser)
  if not start_node then
    vim.notify("No object found", vim.log.levels.WARN)
    return nil
  end
  walk(start_node, "")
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

  local language = vim.treesitter.language.get_lang(filetype)
  local parser = vim.treesitter.get_parser(bufnr, language, { error = false })
  if not parser then
    vim.notify("Parser not found, run :TSInstall " .. language, vim.log.levels.WARN)
    return {}
  end

  local paths = collect_paths(bufnr, parser)

  if paths == nil then
    return
  end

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
