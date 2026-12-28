local ts = require("nvim-treesitter")

-- parsers that should always be installed
local ensure_installed = { "c", "lua", "vim" }

-- Parsers are compiled with the tree-sitter CLI. If it's missing, mason installs it
-- (see the bottom of this file) and this becomes true once it's done.
local can_install = vim.fn.executable("tree-sitter") == 1

local function start(buf, lang)
  if vim.api.nvim_buf_is_loaded(buf) and vim.treesitter.language.add(lang) then
    pcall(vim.treesitter.start, buf, lang)
  end
end

-- Highlight the buffer, installing its parser first if there isn't one yet
local function attach(buf)
  if not vim.api.nvim_buf_is_loaded(buf) then return end

  local lang = vim.treesitter.language.get_lang(vim.bo[buf].filetype)
  if not lang then return end

  if vim.list_contains(ts.get_installed(), lang)
    or not can_install
    or not vim.list_contains(ts.get_available(), lang)
  then
    start(buf, lang)
    return
  end

  ts.install(lang):await(vim.schedule_wrap(function() start(buf, lang) end))
end

vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("thedinner_treesitter", { clear = true }),
  callback = function(ev) attach(ev.buf) end,
})

if can_install then
  ts.install(ensure_installed)
else
  require("mason") -- set up in lsp.lua, which is loaded before this file
  local registry = require("mason-registry")
  registry.refresh(vim.schedule_wrap(function()
    local ok, pkg = pcall(registry.get_package, "tree-sitter-cli")
    if not ok or pkg:is_installing() then return end

    vim.notify("Installing the tree-sitter CLI")
    pkg:install({}, vim.schedule_wrap(function(success, err)
      if not success then
        vim.notify("Could not install the tree-sitter CLI: " .. tostring(err), vim.log.levels.ERROR)
        return
      end
      can_install = true
      ts.install(ensure_installed)
      -- catch up on files that were opened in the meantime
      for _, buf in ipairs(vim.api.nvim_list_bufs()) do attach(buf) end
    end))
  end))
end
