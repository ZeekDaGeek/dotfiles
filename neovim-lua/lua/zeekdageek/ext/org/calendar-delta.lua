-- Adds `+`/`-` to the orgmode calendar popup: type an offset from now (e.g. 1h30m).
-- While typing, `+` and `-` switch between adding and subtracting.
-- Load this AFTER require('orgmode').setup().
do
    local Calendar = require("orgmode.objects.calendar")

    local AUTO_SELECT = true -- false: <CR> only moves the calendar, press <CR> again to accept
    local ROW = 9 -- 0-based row in the popup, directly under the time
    local hint_ns = vim.api.nvim_create_namespace("org_calendar_delta_hint")

    local units = {}
    for unit, names in pairs({
        year = "y yr yrs year years",
        month = "mo mos mon month months",
        week = "w wk wks week weeks",
        day = "d day days",
        hour = "h hr hrs hour hours",
        min = "m min mins minute minutes",
    }) do
        for name in names:gmatch("%S+") do
            units[name] = unit
        end
    end

    -- Returns { months, days, minutes, has_time }, or nil if the input is invalid
    local function parse(input, sign)
        local str = vim.trim(input:lower())
        local d = { months = 0, days = 0, minutes = 0, has_time = false }
        local found = false

        while str:find("[^%s,]") do
            local num, name, rest = str:match("^[%s,]*([%d%.]+)%s*(%a+)(.*)$")
            local n, unit = tonumber(num), units[name]
            if not n or not unit then
                return nil
            end
            if unit == "year" or unit == "month" then
                if n % 1 ~= 0 then
                    return nil
                end
                d.months = d.months + sign * n * (unit == "year" and 12 or 1)
            elseif unit == "week" or unit == "day" then
                local days = n * (unit == "week" and 7 or 1)
                local frac = days % 1
                d.days = d.days + sign * (days - frac)
                if frac > 0 then
                    d.minutes = d.minutes + sign * math.floor(frac * 1440 + 0.5)
                    d.has_time = true
                end
            else
                d.minutes = d.minutes + sign * math.floor(n * (unit == "hour" and 60 or 1) + 0.5)
                d.has_time = true
            end
            str, found = rest, true
        end

        return found and d or nil
    end

    -- Apply the offset to the current moment, keeping repeaters etc. of `date`
    local function from_now(date, d)
        local t = os.time()
        if d.months ~= 0 or d.days ~= 0 then
            local now = os.date("*t", t)
            local total = now.year * 12 + now.month - 1 + d.months
            local year, month = math.floor(total / 12), total % 12 + 1
            -- Jan 31 + 1mo = last day of February, not early March
            local last = os.date("*t", os.time({ year = year, month = month + 1, day = 0, hour = 12 })).day
            t = os.time({
                year = year,
                month = month,
                day = math.min(now.day, last) + d.days,
                hour = now.hour,
                min = now.min,
            })
        end
        local r = os.date("*t", t + d.minutes * 60)
        return date:set({
            year = r.year,
            month = r.month,
            day = r.day,
            hour = d.has_time and r.hour or 0,
            min = d.has_time and r.min or 0,
            date_only = not d.has_time,
        })
    end

    local function prompt(cal, op)
        local cal_win = cal.win
        local buf = vim.api.nvim_create_buf(false, true)
        vim.bo[buf].bufhidden = "wipe"
        vim.b[buf].completion = false -- blink.cmp / mini.completion
        local win = vim.api.nvim_open_win(buf, true, {
            relative = "win",
            win = cal_win,
            row = ROW,
            col = 0,
            width = vim.api.nvim_win_get_width(cal_win),
            height = 1,
            style = "minimal",
            zindex = 60,
        })

        local ns = vim.api.nvim_create_namespace("org_calendar_delta")
        local function preview()
            local input = vim.api.nvim_get_current_line()
            local d = parse(input, op == "-" and -1 or 1)
            local text, hl = "e.g. 1h30m, 2w3d", "Comment"
            if d then
                local date = from_now(cal.date, d)
                text = date:format(d.has_time and "%a %d %b %H:%M" or "%a %d %b %Y")
            elseif input ~= "" then
                text, hl = "invalid", "ErrorMsg"
            end
            vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
            vim.api.nvim_buf_set_extmark(buf, ns, 0, 0, {
                virt_text = { { " " .. op .. " ", "Question" } },
                virt_text_pos = "inline",
                right_gravity = false,
            })
            vim.api.nvim_buf_set_extmark(buf, ns, 0, 0, {
                virt_text = { { text .. " ", hl } },
                virt_text_pos = "right_align",
            })
        end

        local function close()
            vim.cmd("stopinsert")
            if vim.api.nvim_win_is_valid(win) then
                vim.api.nvim_win_close(win, true)
            end
            if vim.api.nvim_win_is_valid(cal_win) then
                vim.api.nvim_set_current_win(cal_win)
            end
        end

        local function submit()
            local d = parse(vim.api.nvim_get_current_line(), op == "-" and -1 or 1)
            if not d then
                return -- stay in the prompt so it can be fixed
            end
            close()
            -- wait until insert mode has really ended before touching the org buffer
            vim.schedule(function()
                if not vim.api.nvim_win_is_valid(cal_win) then
                    return
                end
                cal.date = from_now(cal.date, d)
                cal.select_state = 0 -- day selection
                cal:render()
                cal:jump_day()
                if AUTO_SELECT then
                    cal:select()
                end
            end)
        end

        local opts = { buffer = buf, silent = true, nowait = true }
        for _, key in ipairs({ "+", "-" }) do
            vim.keymap.set({ "i", "n" }, key, function()
                op = key
                preview()
            end, opts)
        end
        vim.keymap.set({ "i", "n" }, "<CR>", submit, opts)
        vim.keymap.set({ "i", "n" }, "<Esc>", close, opts)
        vim.keymap.set({ "i", "n" }, "<C-c>", close, opts)
        vim.api.nvim_create_autocmd({ "TextChangedI", "TextChanged" }, { buffer = buf, callback = preview })
        vim.api.nvim_create_autocmd("WinLeave", {
            buffer = buf,
            once = true,
            callback = function()
                vim.schedule(function()
                    if vim.api.nvim_win_is_valid(win) then
                        vim.api.nvim_win_close(win, true)
                    end
                end)
            end,
        })

        preview()
        vim.cmd("startinsert")
    end

    if not Calendar._delta_patched then
        Calendar._delta_patched = true
        local open, render = Calendar.open, Calendar.render

        function Calendar:render()
            render(self)
            vim.bo[self.buf].modifiable = true
            vim.api.nvim_buf_set_lines(self.buf, -1, -1, true, { " [+/-] - offset from now" })
            local last = vim.api.nvim_buf_line_count(self.buf) - 1
            vim.api.nvim_buf_set_extmark(self.buf, hint_ns, last, 0, { end_row = last + 1, hl_group = "Comment" })
            vim.bo[self.buf].modifiable = false
        end

        function Calendar:open()
            local promise = open(self)
            for _, key in ipairs({ "+", "-" }) do
                vim.keymap.set("n", key, function()
                    prompt(self, key)
                end, { buffer = self.buf, silent = true, nowait = true })
            end

            -- one extra row for the hint, also after orgmode resets the size on resize
            local function grow()
                if self.win then
                    vim.api.nvim_win_set_height(self.win, vim.api.nvim_buf_line_count(self.buf))
                end
            end
            grow()
            vim.api.nvim_create_autocmd("VimResized", { buffer = self.buf, callback = grow })
            return promise
        end
    end
end
