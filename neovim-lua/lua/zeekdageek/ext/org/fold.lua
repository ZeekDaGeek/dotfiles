-- Apply :VISIBILITY: (folded / children / all) from org property drawers when a file is first shown
local fold_property_drawers = true

local function parse_visibility(lines)
    local found = {}
    local n = #lines
    for lnum = 1, n do
        local stars = lines[lnum]:match("^(%*+)%s")
        if stars then
            local i = lnum + 1
            -- an optional planning line may sit between the headline and its drawer
            if lines[i] and lines[i]:match("^%s*[SDC][CEL][HAO][ES]?[EDU]?[%a]*:") then
                i = i + 1
            end
            if lines[i] and lines[i]:match("^%s*:PROPERTIES:%s*$") then
                for j = i + 1, n do
                    if lines[j]:match("^%s*:END:%s*$") then
                        break
                    end
                    local value = lines[j]:match("^%s*:[Vv][Ii][Ss][Ii][Bb][Ii][Ll][Ii][Tt][Yy]:%s+(%S+)")
                    if value then
                        found[#found + 1] = { lnum = lnum, level = #stars, value = value:lower() }
                        break
                    end
                end
            end
        end
    end
    return found
end

local function direct_children(lines, lnum, level)
    local out = {}
    for i = lnum + 1, #lines do
        local stars = lines[i]:match("^(%*+)%s")
        if stars then
            if #stars <= level then
                break
            elseif #stars == level + 1 then
                out[#out + 1] = i
            end
        end
    end
    return out
end

vim.api.nvim_create_autocmd("BufWinEnter", {
    pattern = "*.org",
    group = vim.api.nvim_create_augroup("org_fold_by_visibility", { clear = true }),
    callback = function(args)
        local buf = args.buf
        if vim.b[buf].org_visibility_done then
            return
        end
        vim.b[buf].org_visibility_done = true

        vim.schedule(function() -- let orgmode's ftplugin set up folds first
            local win = vim.fn.bufwinid(buf)
            if win == -1 then
                return
            end
            vim.api.nvim_win_call(win, function()
                local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
                local items = parse_visibility(lines)
                local to_close = {}

                -- pass 1, top to bottom: opens, and collect what to close
                for _, item in ipairs(items) do
                    if item.value == "all" then
                        pcall(vim.cmd, item.lnum .. "foldopen!")
                    elseif item.value == "children" then
                        pcall(vim.cmd, item.lnum .. "foldopen!")
                        vim.list_extend(to_close, direct_children(lines, item.lnum, item.level))
                    elseif item.value == "folded" then
                        to_close[#to_close + 1] = item.lnum
                    end
                end

                if fold_property_drawers then
                    for lnum, line in ipairs(lines) do
                        if line:match("^%s*:PROPERTIES:%s*$") then
                            to_close[#to_close + 1] = lnum
                        end
                    end
                end
                -- pass 2, bottom to top, so closing one fold doesn't affect the next
                table.sort(to_close, function(a, b)
                    return a > b
                end)

                --[[
                for _, lnum in ipairs(to_close) do
                    -- :foldclose on an already closed fold closes its parent instead, so skip those
                    if vim.fn.foldclosed(lnum) == -1 then
                        pcall(vim.cmd, lnum .. "foldclose")
                    end
                end
                --]]
                for _, lnum in ipairs(to_close) do
                    if vim.fn.foldclosed(lnum) == -1 then
                        pcall(vim.cmd, lnum .. "foldclose")
                    end
                end
            end)
        end)
    end,
})
