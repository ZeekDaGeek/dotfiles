local protocol = require("vim.lsp.protocol")

local augroup_format = vim.api.nvim_create_augroup("Format", { clear = true })
---@diagnostic disable-next-line: unused-local, unused-function
local enable_format_on_save = function(_, bufnr)
    vim.api.nvim_clear_autocmds({ group = augroup_format, buffer = bufnr })
    vim.api.nvim_create_autocmd("BufWritePre", {
        group = augroup_format,
        buffer = bufnr,
        callback = function()
            vim.lsp.buf.format({ bufnr = bufnr })
        end,
    })
end

local opts = { noremap = true, silent = true }

-- Diagnostics related keymaps
vim.keymap.set("n", "<leader>e", "<Cmd>Lspsaga show_line_diagnostics<CR>", opts)
vim.keymap.set("n", "<leader>dl", "<Cmd>Telescope diagnostics<CR>", opts) -- pneumonic: dl = diagnostics list

-- Use an on_attach function to only map the following keys
-- after the language server attaches to the current buffer
local on_attach = function(_, bufnr)
    local function buf_set_keymap(...)
        vim.api.nvim_buf_set_keymap(bufnr, ...)
    end

    --Enable completion triggered by <c-x><c-o>
    --local function buf_set_option(...) vim.api.nvim_buf_set_option(bufnr, ...) end
    --buf_set_option('omnifunc', 'v:lua.vim.lsp.omnifunc')

    -- Mappings.
    local bufopts = { noremap = true, silent = true }

    -- See `:help vim.lsp.*` for documentation on any of the below functions
    buf_set_keymap("n", "gD", "<Cmd>lua vim.lsp.buf.declaration()<CR>", bufopts)
    --buf_set_keymap('n', 'gd', '<Cmd>lua vim.lsp.buf.definition()<CR>', opts) -- replaced by lspsaga
    buf_set_keymap("n", "gi", "<Cmd>lua vim.lsp.buf.implementation()<CR>", bufopts)
    --buf_set_keymap('n', 'K', '<Cmd>lua vim.lsp.buf.hover()<CR>', opts) -- replaced by lspsaga
    buf_set_keymap("n", "<leader>ca", "<Cmd>lua vim.lsp.buf.code_action()<CR>", bufopts)

    local group = vim.api.nvim_create_augroup("ShowDiagnosticsOnHover", { clear = false })
    vim.api.nvim_create_autocmd("CursorHold", {
        buffer = bufnr,
        command = "Lspsaga show_line_diagnostics ++unfocus",
        group = group,
    })
end

protocol.CompletionItemKind = {
    "", -- Text
    "", -- Method
    "", -- Function
    "", -- Constructor
    "", -- Field
    "", -- Variable
    "", -- Class
    "ﰮ", -- Interface
    "", -- Module
    "", -- Property
    "", -- Unit
    "", -- Value
    "", -- Enum
    "", -- Keyword
    "", -- Snippet
    "", -- Color
    "", -- File
    "", -- Reference
    "", -- Folder
    "", -- EnumMember
    "", -- Constant
    "", -- Struct
    "", -- Event
    "ﬦ", -- Operator
    "", -- TypeParameter
}

-- Set up completion using nvim_cmp with LSP source
-- Not currently installed?
local capabilities = require("cmp_nvim_lsp").default_capabilities(protocol.make_client_capabilities())

vim.lsp.config("flow", {
    on_attach = on_attach,
    capabilities = capabilities,
})
--vim.lsp.enable('flow')

vim.lsp.config("ts_ls", {
    on_attach = on_attach,
    filetypes = { "typescript", "typescriptreact", "typescript.tsx", "vue" },
    cmd = { "typescript-language-server", "--stdio" },
    capabilities = capabilities,
})
--vim.lsp.enable('ts_ls')

vim.lsp.config("lua_ls", {
    on_init = function(client)
        if client.workspace_folders then
            local path = client.workspace_folders[1].name
            if vim.uv.fs_stat(path .. "/.luarc.json") or vim.uv.fs_stat(path .. "/.luarc.jsonc") then
                return
            end
        end

        client.config.settings.Lua = vim.tbl_deep_extend("force", client.config.settings.Lua, {
            runtime = {
                -- Tell the language server which version of Lua you're using
                -- (most likely LuaJIT in the case of Neovim)
                version = "LuaJIT",
            },
            -- Make the server aware of Neovim runtime files
            workspace = {
                checkThirdParty = false,
                library = {
                    vim.env.VIMRUNTIME,
                    -- Depending on the usage, you might want to add additional paths here.
                    -- "${3rd}/luv/library"
                    -- "${3rd}/busted/library",
                },
                -- or pull in all of 'runtimepath'. NOTE: this is a lot slower
                -- library = vim.api.nvim_get_runtime_file("", true)
            },
        })
    end,
    settings = {
        Lua = {},
    },
})

vim.lsp.config("cssls", {
    on_attach = on_attach,
    capabilities = capabilities,
})

-- Dynamically detect if there's a virtual environment for this python project
local function get_python_path(root)
    root = root or vim.fn.getcwd()

    -- pyenv virtualenv inside the project
    local pyenv_virtualenv = vim.split(vim.fn.glob(root .. "/.pyenv/versions/*/bin/python"), "\n")[1]
    if pyenv_virtualenv ~= "" then
        return pyenv_virtualenv
    end

    -- .venv (common for virtualenv/venv)
    local venv_path = root .. "/.venv/bin/python"
    if vim.fn.executable(venv_path) == 1 then
        return venv_path
    end

    -- Fallback: whatever pyenv resolves for this project (honors .python-version)
    if vim.fn.executable("pyenv") == 1 then
        local res = vim.system({ "pyenv", "which", "python" }, { text = true, cwd = root }):wait(2000)
        if res.code == 0 then
            return vim.trim(res.stdout)
        end
    end

    return nil
end

vim.lsp.config("pyright", {
    -- on_attach = on_attach,
    capabilities = capabilities,
    before_init = function(_, config)
        local python_path = get_python_path(config.root_dir)
        if python_path then
            config.settings = vim.tbl_deep_extend("force", config.settings or {}, {
                python = { pythonPath = python_path },
            })
        end
    end,
    settings = {
        python = {
            analysis = {
                typeCheckingMode = "basic", -- Options: "off", "basic", "strict"
                autoSearchPaths = true,
                useLibraryCodeForTypes = true,
            },
        },
    },
})

--[[
--Causes deprication alerts, lets see if I notice it missing
vim.lsp.handlers["textDocument/publishDiagnostics"] = vim.lsp.with(
    vim.lsp.diagnostic.on_publish_diagnostics, {
        underline = true,
        update_in_insert = false,
        virtual_text = { spacing = 4, prefix = "●" },
        severity_sort = true,
    }
)
--]]

-- Diagnostic symbols in the sign column (gutter)
local signs = { Error = " ", Warn = " ", Hint = " ", Info = " " }
for type, icon in pairs(signs) do
    local hl = "DiagnosticSign" .. type
    vim.fn.sign_define(hl, { text = icon, texthl = hl, numhl = "" })
end

vim.diagnostic.config({
    virtual_text = {
        prefix = "●",
    },
    update_in_insert = true,
    float = {
        source = "always", -- Or "if_many"
    },
})
