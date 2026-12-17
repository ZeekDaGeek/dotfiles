return {

    -- note taking and organization file type
    {
        "nvim-orgmode/orgmode",
        dependencies = {
            "nvim-orgmode/org-bullets.nvim",
            "williamboman/mason.nvim", -- load after mason for tree-sitter-cli
        },
        event = "VeryLazy",
        ft = { "org" },
        config = function()
            local alarm_config = {
                -- Base directory on Windows where alarm_popup.ps1 lives
                base_dir = "C:\\Users\\ZeekPC\\Dropbox\\code\\dotfiles\\alarm",
                -- PowerShell script filename inside base_dir
                script_name = "alarm_popup.ps1",
                -- Subfolder inside base_dir containing your .wav files (or set a full Windows path)
                sound_dir = "C:\\Windows\\Media",
                -- Fallback sound if no :snd_<name>: tag is present or the tagged file doesn't exist
                default_sound = "C:\\Windows\\Media\\Alarm01.wav",
            }

            ActiveAlarms = {}

            local function stop_all_alarms()
                for job_id, _ in pairs(ActiveAlarms) do
                    vim.fn.jobstop(job_id)
                end
                ActiveAlarms = {}
                vim.notify("Alarms dismissed", vim.log.levels.INFO)
            end

            -- Keymap to silence any ringing or snoozed alarms from inside Neovim
            vim.keymap.set("n", "<leader>as", stop_all_alarms, { desc = "Stop ringing Org alarms" })

            require("orgmode").setup({
                org_agenda_files = { "/Dropbox/Notes/org/**/*" },
                org_default_notes_file = "/Dropbox/Notes/org/notes.org",

                org_hide_leading_stars = true,
                win_split_mode = "float",

                org_startup_folded = "showeverything",

                notifications = {
                    enabled = true,
                    reminder_time = { 0 },
                    notifier = function(tasks)
                        local script_path = alarm_config.base_dir .. "/" .. alarm_config.script_name

                        for _, task in ipairs(tasks) do
                            local chosen_sound = alarm_config.default_sound

                            local is_alarm = false

                            -- Check tags for :snd_<filename>:
                            if task.tags then
                                for _, tag in ipairs(task.tags) do
                                    if string.lower(tag) == "alarm" then
                                        is_alarm = true
                                    end

                                    local sound_name = tag:match("^snd_(.+)$")
                                    if sound_name then
                                        chosen_sound = alarm_config.sound_dir .. "\\" .. sound_name .. ".wav"
                                        is_alarm = true
                                        break
                                    end
                                end
                            end

                            if is_alarm then
                                -- stylua: ignore
                                local args = {
                                    "powershell.exe",
                                    "-NoProfile",
                                    "-ExecutionPolicy", "Bypass",
                                    "-WindowStyle", "Hidden",
                                    "-File", script_path,
                                    "-SoundPath", chosen_sound,
                                    "-Title", task.title,
                                }

                                local job_id = vim.fn.jobstart(args, {
                                    on_exit = function(id)
                                        ActiveAlarms[id] = nil
                                    end,
                                })

                                if job_id > 0 then
                                    ActiveAlarms[job_id] = task.title
                                end

                                vim.notify(string.format("⏰ ALARM: %s", task.title), vim.log.levels.WARN)
                            end
                        end
                    end,
                },
            })

            -- Large blocks of code to extend orgmode
            -- ext/org/calendar-delta.lua
            --   Adds the ability to do +1h30m to quickly add a relative date
            -- ext/org/fold.lua
            --   Adds the ability to set a heading to be folded on load
            require("zeekdageek.ext.org")

            vim.lsp.enable("org")

            require("org-bullets").setup({
                concealcursor = false,
                symbols = {
                    checkboxes = {
                        todo = { "×", "@org.keyword.todo" },
                    },
                },
            })

            -- Fix org-bullets not updating
            vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "InsertLeave" }, {
                group = vim.api.nvim_create_augroup("org_bullets_redraw", { clear = true }),
                callback = function(args)
                    if vim.bo[args.buf].filetype ~= "org" then
                        return
                    end
                    local row = vim.api.nvim_win_get_cursor(0)[1]
                    if vim.b[args.buf].org_bullets_row == row and args.event ~= "InsertLeave" then
                        return
                    end
                    vim.b[args.buf].org_bullets_row = row
                    pcall(vim.api.nvim__redraw, { win = 0, valid = false })
                end,
            })

            -- Rescan newly created agenda files when they're opened/created
            vim.api.nvim_create_autocmd({ "BufWinEnter", "BufWritePost" }, {
                pattern = "*.org",
                group = vim.api.nvim_create_augroup("org_track_new_files", { clear = true }),
                callback = function(ev)
                    require("orgmode").files:load_file(vim.fn.fnamemodify(ev.file, ":p"), { persist = true })
                end,
            })

            -- Command for rescanning all agenda files
            vim.api.nvim_create_user_command("OrgRescan", function()
                require("orgmode").files:load(true)
            end, { desc = "Re-scan org_agenda_files for new files" })

            -- Conceal orgmode links until you're in edit mode
            vim.api.nvim_create_autocmd("FileType", {
                pattern = "org",
                group = vim.api.nvim_create_augroup("org_conceal", { clear = true }),
                callback = function()
                    vim.opt_local.conceallevel = 2
                    vim.opt_local.concealcursor = "nc"
                end,
            })

            -- Format on save
            vim.api.nvim_create_autocmd("BufWritePre", {
                pattern = "*.org",
                group = vim.api.nvim_create_augroup("org_format_on_save", { clear = true }),
                callback = function()
                    local view = vim.fn.winsaveview()
                    vim.cmd("silent! keepjumps normal! gggqG")
                    vim.fn.winrestview(view)
                end,
            })

            -- Fix folding
            --[[
            vim.api.nvim_create_autocmd('BufWinEnter', {
                group = vim.api.nvim_create_augroup('org_fix_folds', { clear = true }),
                pattern = '*.org',
                callback = function(args)
                    vim.schedule(function()
                        if not vim.api.nvim_buf_is_valid(args.buf)
                            or vim.api.nvim_get_current_buf() ~= args.buf then
                            return
                        end
                        if vim.wo.foldmethod ~= 'expr' then
                            -- re-run the org ftplugin so orgmode sets its own fold options
                            vim.bo[args.buf].filetype = 'org'
                        end
                    end)
                end,
            })
            --]]
        end,
    },

    -- orgmode style tables
    "dhruvasagar/vim-table-mode",
}
