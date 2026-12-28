-- LSP, completion and snippets.
-- This does what lsp-zero v1 used to do, using Neovim's own vim.lsp.config / vim.lsp.enable.

---------------------------------------------------------------- keymaps

vim.api.nvim_create_autocmd("LspAttach", {
  group = vim.api.nvim_create_augroup("thedinner_lsp", { clear = true }),
  callback = function(ev)
    local opts = { buffer = ev.buf, remap = false, silent = true }

    vim.keymap.set("n", "gd", function() vim.lsp.buf.definition() end, opts)
    vim.keymap.set("n", "K", function() vim.lsp.buf.hover() end, opts)
    vim.keymap.set("n", "<leader>ls", function() vim.lsp.buf.workspace_symbol() end, opts)
    vim.keymap.set("n", "<leader>ld", function() vim.diagnostic.open_float() end, opts)
    vim.keymap.set("n", "<leader>la", function() vim.lsp.buf.code_action() end, opts)
    vim.keymap.set("n", "<leader>gr", function() vim.lsp.buf.references() end, opts)
    vim.keymap.set("n", "<leader>lr", function() vim.lsp.buf.rename() end, opts)
    vim.keymap.set("i", "<C-h>", function() vim.lsp.buf.signature_help() end, opts)

    -- these came from lsp-zero
    vim.keymap.set("n", "gl", function() vim.diagnostic.open_float() end, opts)
    vim.keymap.set("n", "gD", function() vim.lsp.buf.declaration() end, opts)
    vim.keymap.set("n", "gi", function() vim.lsp.buf.implementation() end, opts)
    vim.keymap.set("n", "go", function() vim.lsp.buf.type_definition() end, opts)
    vim.keymap.set("n", "<F2>", function() vim.lsp.buf.rename() end, opts)
    vim.keymap.set("n", "<F4>", function() vim.lsp.buf.code_action() end, opts)
  end,
})

---------------------------------------------------------------- completion

local cmp = require("cmp")
local luasnip = require("luasnip")
local select_opts = { behavior = cmp.SelectBehavior.Select }

luasnip.config.set_config({
  region_check_events = "InsertEnter",
  delete_check_events = "InsertLeave",
})
require("luasnip.loaders.from_vscode").lazy_load()

vim.opt.completeopt:append({ "menu", "menuone", "noselect" })

local function after_space()
  local col = vim.fn.col(".") - 1
  return col == 0 or vim.fn.getline("."):sub(col, col):match("%s") ~= nil
end

-- jump between snippet placeholders
local function jump(direction)
  return cmp.mapping(function(fallback)
    if luasnip.jumpable(direction) then
      luasnip.jump(direction)
    else
      fallback()
    end
  end, { "i", "s" })
end

local sources = {
  { name = "path" },
  { name = "nvim_lsp" },
  { name = "buffer", keyword_length = 3 },
  { name = "luasnip", keyword_length = 2 },
}

cmp.setup({
  sources = sources,
  preselect = cmp.PreselectMode.Item,
  completion = { completeopt = "menu,menuone,noinsert" },
  snippet = {
    expand = function(args) luasnip.lsp_expand(args.body) end,
  },
  window = {
    documentation = vim.tbl_extend("force", cmp.config.window.bordered(), {
      max_height = 15,
      max_width = 60,
    }),
  },
  formatting = {
    fields = { "abbr", "menu", "kind" },
    format = function(entry, item)
      local labels = { nvim_lsp = "LSP", nvim_lua = "nvim" }
      item.menu = ("[%s]"):format(labels[entry.source.name] or entry.source.name)
      return item
    end,
  },
  mapping = {
    ["<C-Space>"] = cmp.mapping.complete(),

    ["<CR>"] = cmp.mapping.confirm({ select = false }),
    ["<C-y>"] = cmp.mapping.confirm({ select = false }),

    ["<Up>"] = cmp.mapping.select_prev_item(select_opts),
    ["<Down>"] = cmp.mapping.select_next_item(select_opts),
    ["<C-p>"] = cmp.mapping.select_prev_item(select_opts),
    ["<C-n>"] = cmp.mapping.select_next_item(select_opts),

    -- scroll the documentation window
    ["<C-f>"] = cmp.mapping.scroll_docs(5),
    ["<C-u>"] = cmp.mapping.scroll_docs(-5),

    ["<C-d>"] = jump(1),
    ["<C-b>"] = jump(-1),

    -- toggle the menu
    ["<C-e>"] = cmp.mapping(function()
      if cmp.visible() then cmp.abort() else cmp.complete() end
    end),

    ["<Tab>"] = cmp.mapping(function(fallback)
      if cmp.visible() then
        cmp.select_next_item(select_opts)
      elseif after_space() then
        fallback()
      else
        cmp.complete()
      end
    end, { "i", "s" }),

    ["<S-Tab>"] = cmp.mapping(function(fallback)
      if cmp.visible() then
        cmp.select_prev_item(select_opts)
      else
        fallback()
      end
    end, { "i", "s" }),
  },
})

---------------------------------------------------------------- servers

-- use the closest parent folder that contains any of these files
local function closest(is_marker)
  return function(bufnr, on_dir)
    local root = vim.fs.root(bufnr, is_marker)
    if root then on_dir(root) end
  end
end

vim.lsp.config("*", {
  capabilities = require("cmp_nvim_lsp").default_capabilities(),
})

vim.lsp.config("lua_ls", {
  -- complete Neovim's lua api as well
  before_init = function()
    cmp.setup.filetype("lua", {
      sources = vim.list_extend({ { name = "nvim_lua" } }, sources),
    })
  end,
  settings = {
    Lua = {
      telemetry = { enable = false },
      runtime = {
        version = "LuaJIT",
        path = vim.list_extend(vim.split(package.path, ";"), { "lua/?.lua", "lua/?/init.lua" }),
      },
      diagnostics = { globals = { "vim" } },
      workspace = {
        checkThirdParty = false,
        library = {
          vim.fn.expand("$VIMRUNTIME/lua"),
          vim.fn.stdpath("config") .. "/lua",
        },
      },
    },
  },
})

vim.lsp.config("clangd", {
  cmd = {
    "clangd",
    "--background-index",
    "--clang-tidy",
    "--compile-commands-dir=build",
    "--query-driver=/usr/bin/g++,/usr/bin/gcc,/usr/bin/c++",
  },
  filetypes = { "c", "cpp", "objc", "objcpp", "hpp" },
  root_markers = { { "compile_commands.json", ".git" } }, -- whichever is closest
  init_options = {
    clangdFileStatus = true,
    usePlaceholders = true,
    completeUnimported = true,
  },
})

local ocaml_markers = { "dune-project", "dune-workspace", "esy.json", "package.json", ".git" }
vim.lsp.config("ocamllsp", {
  root_dir = closest(function(name)
    return vim.list_contains(ocaml_markers, name) or vim.endswith(name, ".opam")
  end),
})

-- every server installed with :Mason is started automatically
require("mason").setup()
require("mason-lspconfig").setup({ automatic_enable = true })

-- these also work when they were installed outside of mason (apt, opam, ...)
for server, cmd in pairs({ clangd = "clangd", ocamllsp = "ocamllsp" }) do
  if vim.fn.executable(cmd) == 1 then vim.lsp.enable(server) end
end

---------------------------------------------------------------- diagnostics

vim.diagnostic.config({
  virtual_text = true,
  severity_sort = true,
  float = {
    focusable = false,
    style = "minimal",
    border = "rounded",
    header = "",
    prefix = "",
  },
})
