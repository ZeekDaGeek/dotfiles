return {

    -- a engine for syntax highlighing
    {
        "nvim-treesitter/nvim-treesitter",
        lazy = false,
        build = ":TSUpdate",
        config = function()
            require("nvim-treesitter").install({
                "lua",
                "vim",
                "php",
                "json",
                "yaml",
                "tsx",
                "typescript",
                "toml",
                "css",
                "html",
                "python",
            })

            vim.api.nvim_create_autocmd("FileType", {
                callback = function(args)
                    -- prevent treesitter from taking over orgmode parser
                    if args.match == "org" then
                        return
                    end
                    -- start highlighting if a parser exists for this filetype
                    if pcall(vim.treesitter.start, args.buf) then
                        vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
                    end
                end,
            })
        end,
    },

    {
        "iamcco/markdown-preview.nvim",
        build = function()
            vim.fn["mkdp#util#install"]()
        end,
    },

    ---- Plugins that are mirrored by a vim-scripts GitHub bot (no longer updated)
    -- Save folds and cursor position on save
    "vim-scripts/restore_view.vim",
}
