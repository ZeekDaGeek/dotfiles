return {
    "neovim/nvim-lspconfig", -- LSP

    {
        "williamboman/mason.nvim", -- auto install + manage LSPs
        config = function()
            require("mason").setup()

            local registry = require("mason-registry")
            registry.refresh(function()
                local pkg = registry.get_package("tree-sitter-cli")
                if not pkg:is_installed() then
                    pkg:install()
                end
            end)
        end,
    },
    {
        "mason-org/mason-lspconfig.nvim",
        dependencies = { "mason-org/mason.nvim" },
        config = function()
            require("mason-lspconfig").setup({
                automatic_enable = true,
            })
        end,
    },

    "nvimtools/none-ls.nvim", -- to inject LSP diagnostics, code actions, and more
    "nvimdev/lspsaga.nvim", -- LSP UIs
}
