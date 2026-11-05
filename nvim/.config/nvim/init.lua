vim.g.base46_cache = vim.fn.stdpath "data" .. "/nvchad/base46/"
vim.g.mapleader = " "

vim.fn.serverstart(vim.fn.stdpath "run" .. "/nvim-" .. vim.fn.getpid() .. ".sock")

vim.api.nvim_create_autocmd("VimLeave", {
  callback = function()
    local socket = vim.fn.stdpath "run" .. "/nvim-" .. vim.fn.getpid() .. ".sock"
    vim.fn.delete(socket)
  end,
})

-- bootstrap lazy and all plugins
local lazypath = vim.fn.stdpath "data" .. "/lazy/lazy.nvim"

if not vim.uv.fs_stat(lazypath) then
  local repo = "https://github.com/folke/lazy.nvim.git"
  vim.fn.system { "git", "clone", "--filter=blob:none", repo, "--branch=stable", lazypath }
end

vim.opt.rtp:prepend(lazypath)

local lazy_config = require "configs.lazy"

-- load plugins
require("lazy").setup({
  {
    "NvChad/NvChad",
    lazy = false,
    branch = "v2.5",
    import = "nvchad.plugins",
  },

  { import = "plugins" },
}, lazy_config)

-- load theme
dofile(vim.g.base46_cache .. "defaults")
dofile(vim.g.base46_cache .. "statusline")

require "snippets"
require "options"
require "autocmds"

vim.schedule(function()
  require "mappings"
end)

---@diagnostic disable-next-line: duplicate-set-field
vim.ui.select = function(...)
  -- Load Telescope and ui-select extension
  require("lazy").load { plugins = { "telescope.nvim" } }

  -- After loading, forward the call to the actual Telescope-powered select
  vim.ui.select(...)
end
