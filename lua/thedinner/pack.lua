-- Plugins, managed by Neovim's builtin package manager (:h vim.pack)
--
--   add a plugin     add a line to the list below and restart
--   update           :PackUpdate   (review the changes, then :w to accept or :q to cancel)
--   remove a plugin  delete its line below, restart, then run :PackClean
--
-- Exact versions are recorded in nvim-pack-lock.json, so keep that file in git.
-- Settings and keymaps for each plugin live in after/plugin/.

local function gh(repo) return "https://github.com/" .. repo end

-- Build steps. This has to be registered before vim.pack.add() so that it also
-- runs on the very first install.
vim.api.nvim_create_autocmd("PackChanged", {
  group = vim.api.nvim_create_augroup("thedinner_pack", { clear = true }),
  callback = function(ev)
    local name, kind = ev.data.spec.name, ev.data.kind
    if kind == "delete" then return end

    if name == "markdown-preview.nvim" then
      -- downloads the prebuilt server, so node/npm/yarn are not needed
      vim.system({ "bash", "app/install.sh" }, { cwd = ev.data.path, text = true }, function(out)
        if out.code ~= 0 then
          vim.schedule(function()
            vim.notify("markdown-preview build failed:\n" .. (out.stderr or ""), vim.log.levels.ERROR)
          end)
        end
      end)
    elseif name == "nvim-treesitter" and kind == "update" then
      -- parsers have to match the plugin version
      if not ev.data.active then vim.cmd.packadd("nvim-treesitter") end
      vim.cmd("TSUpdate")
    end
  end,
})

-- has to be set before markdown-preview loads
vim.g.mkdp_filetypes = { "markdown" }

vim.pack.add({
  gh("nvim-lua/plenary.nvim"), -- needed by telescope, harpoon and lazygit
  { src = gh("nvim-telescope/telescope.nvim"), version = vim.version.range("0.2") },
  { src = gh("rose-pine/neovim"), name = "rose-pine" },
  gh("nvim-treesitter/nvim-treesitter"),
  { src = gh("ThePrimeagen/harpoon"), version = "master" }, -- harpoon 1
  gh("mbbill/undotree"),
  gh("kdheepak/lazygit.nvim"),
  gh("iamcco/markdown-preview.nvim"),

  -- LSP
  gh("neovim/nvim-lspconfig"),
  gh("mason-org/mason.nvim"),
  gh("mason-org/mason-lspconfig.nvim"),

  -- Autocompletion
  gh("hrsh7th/nvim-cmp"),
  gh("hrsh7th/cmp-nvim-lsp"),
  gh("hrsh7th/cmp-buffer"),
  gh("hrsh7th/cmp-path"),
  gh("saadparwaiz1/cmp_luasnip"),
  gh("hrsh7th/cmp-nvim-lua"),

  -- Snippets
  gh("L3MON4D3/LuaSnip"),
  gh("rafamadriz/friendly-snippets"),
}, { confirm = false })

vim.api.nvim_create_user_command("PackUpdate", function(opts)
  vim.pack.update(#opts.fargs > 0 and opts.fargs or nil)
end, {
  nargs = "*",
  desc = "Update all plugins, or only the named ones",
  complete = function(lead)
    return vim.iter(vim.pack.get(nil, { info = false }))
      :map(function(p) return p.spec.name end)
      :filter(function(name) return vim.startswith(name, lead) end)
      :totable()
  end,
})

vim.api.nvim_create_user_command("PackClean", function()
  local unused = vim.iter(vim.pack.get(nil, { info = false }))
    :filter(function(p) return not p.active end)
    :map(function(p) return p.spec.name end)
    :totable()

  if #unused == 0 then
    vim.notify("No unused plugins")
  elseif vim.fn.confirm("Delete from disk?\n" .. table.concat(unused, "\n"), "&Yes\n&No", 2) == 1 then
    vim.pack.del(unused)
  end
end, { desc = "Delete plugins that are no longer in the list" })
