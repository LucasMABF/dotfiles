local options = {
  formatters_by_ft = {
    lua = { "stylua" },
    css = { "prettier" },
    html = { "prettier" },
    vue = { "prettier" },
    typescript = { "prettier" },
    yaml = { "prettier" },
    cpp = { "clang-format" },
    python = { "ruff_format" },
    nix = { "nixfmt" },
  },
}

return options
