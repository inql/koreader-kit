-- What the home screen shows and where, without any KOReader code, so the unit
-- tests can run it.
local M = {}

-- The apps whose module is loaded, in catalog order, then the folders that exist.
function M.available(catalog, has, folders, exists)
    local out = {}
    for _, app in ipairs(catalog) do
        if has(app.module) then out[#out + 1] = app end
    end
    for _, folder in ipairs(folders or {}) do
        if exists(folder.path) then out[#out + 1] = folder end
    end
    return out
end

-- Is `path` the folder `dir` or inside it?
function M.inside(path, dir)
    dir = dir:gsub("/+$", "")
    return path == dir or path:sub(1, #dir + 1) == dir .. "/"
end

-- The apps in the home screen row: the ids in `wanted` that are available, then
-- other apps until there are `n`.
function M.row(apps, wanted, n)
    local out, used = {}, {}
    local function add(app)
        if #out < n and not used[app.id] then
            out[#out + 1] = app
            used[app.id] = true
        end
    end
    for _, id in ipairs(wanted or {}) do
        for _, app in ipairs(apps) do
            if app.id == id then add(app) end
        end
    end
    for _, app in ipairs(apps) do add(app) end
    return out
end

-- The last `n` opened books that still exist. `hist` is KOReader's history,
-- newest first (dim = file is gone).
function M.recent(hist, n)
    local out = {}
    for _, item in ipairs(hist) do
        if #out == n then break end
        if not item.dim then out[#out + 1] = item.file end
    end
    return out
end

-- The text under a cover.
function M.progress(info)
    if info.status == "complete" then return "Finished" end
    return math.floor((info.percent_finished or 0) * 100 + 0.5) .. "%"
end

-- A file name as a title, for a book without metadata.
function M.title(file)
    return (file:match("([^/]+)$"):gsub("%.[^.]+$", ""))
end

-- The books by author or by series (`key`), sorted by name. A book with more than
-- one author is in each group. Books without an author are in a last group without
-- a name; books without a series are left out. `less` compares two names.
function M.groups(books, key, less)
    local groups, by_name, nameless = {}, {}, { books = {} }
    for _, book in ipairs(books) do
        local value = book[key] or ""
        if value:match("%S") then
            for name in value:gmatch("[^\n]+") do
                local group = by_name[name]
                if not group then
                    group = { name = name, books = {} }
                    by_name[name] = group
                    groups[#groups + 1] = group
                end
                table.insert(group.books, book)
            end
        elseif key == "authors" then
            table.insert(nameless.books, book)
        end
    end
    table.sort(groups, function(a, b) return less(a.name, b.name) end)
    if #nameless.books > 0 then groups[#groups + 1] = nameless end
    for _, group in ipairs(groups) do
        table.sort(group.books, function(a, b)
            local sa, sb = a.series or "", b.series or ""
            if sa ~= sb then return less(sa, sb) end
            local ia, ib = a.series_index or 0, b.series_index or 0
            if ia ~= ib then return ia < ib end
            return less(a.title, b.title)
        end)
    end
    return groups
end

-- Sizes in pixels for a screen. Everything is a share of the width, so all
-- devices look the same; a screen that is wide for its height counts as narrower.
function M.layout(w, h)
    local u = math.min(w, h * 0.76) / 100
    local function px(n) return math.floor(n * u + 0.5) end
    local l = {
        margin = px(6), gap = px(4), line = math.max(1, px(0.2)), radius = px(2),
        status = px(5), status_font = px(2.6),
        clock_font = px(17), date_font = px(3.4),
        head = px(6), head_font = px(3.4),
        label = px(4.5), label_font = px(2.7),
        icon = px(9), cell = px(17), grid_cell = px(24), bar = px(7),
    }
    l.width = math.floor(100 * u) - 2 * l.margin
    l.cover_w = math.floor((l.width - 2 * l.gap) / 3)
    l.cover_h = math.floor(l.cover_w * 1.5)
    l.clock = px(19)
    l.date = px(5)
    l.apps_h = l.cell + 2 * px(1.5)
    local used = l.status + l.clock + l.date + 2 * l.head + l.cover_h + l.label + l.apps_h + l.margin
    -- What is left goes above the clock, under the date and between the sections.
    l.space = math.max(0, math.floor((h - used) / 3))
    l.used = used
    return l
end

-- The value for a tap `x` pixels into a bar that is `width` wide.
function M.bar_value(x, width, min, max)
    local share = math.max(0, math.min(1, x / width))
    return math.floor(min + share * (max - min) + 0.5)
end

-- Light by the clock (see light.lua): the part for now, when it started and when the next one starts.
function M.light_part(plan, now)
    local d = os.date("*t", now)
    local current, since, next_at
    for _, part in pairs(plan) do
        local hour, min = part.at:match("^(%d+):(%d+)$")
        for day = d.day - 1, d.day + 1 do
            local t = os.time{ year = d.year, month = d.month, day = day, hour = tonumber(hour), min = tonumber(min) }
            if t > now then
                next_at = math.min(next_at or t, t)
            elseif not since or t > since then
                current, since = part, t
            end
        end
    end
    return current, since, next_at
end

-- Seconds until the clock shows another minute.
function M.next_minute(now) return 60 - now % 60 end

return M
