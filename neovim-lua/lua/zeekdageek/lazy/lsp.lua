return {

    -- language server providers
    "onsails/lspkind-nvim", -- vscode-like pictograms
    "hrsh7th/cmp-buffer", -- nvim-cmp source for buffer words
    "hrsh7th/cmp-path", -- nvim-cmp source for file paths
    "hrsh7th/cmp-nvim-lsp", -- nvim-cmp source for neovim's built-in LSP
    "hrsh7th/nvim-cmp", -- Completion
    "neovim/nvim-lspconfig", -- LSP
    "nvimtools/none-ls.nvim", -- to inject LSP diagnostics, code actions, and more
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

    "nvimdev/lspsaga.nvim", -- LSP UIs
    "L3MON4D3/LuaSnip",
    "saadparwaiz1/cmp_luasnip",
}
