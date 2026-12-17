return {
    -- use qcalc cli in neovim
    "Apeiros-46B/qalc.nvim",

    -- adds :DirDiff for comparing folders
    "will133/vim-dirdiff",

    {
        "iamcco/markdown-preview.nvim",
        build = function()
            vim.fn["mkdp#util#install"]()
        end,
    },
}
