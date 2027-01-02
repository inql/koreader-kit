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

-- Columns and row height for `n` apps on the apps page, with `h` left below its heading.
function M.apps_grid(l, h, n)
    local cols = n > 12 and 4 or 3
    return cols, math.min(l.grid_cell, math.floor(h / math.max(1, math.ceil(n / cols))))
end

-- The apps in the home screen row, `n` at most: the ids in `wanted` that are
-- available, or the first ones when nothing was chosen yet.
function M.row(apps, wanted, n)
    local by_id, out = {}, {}
    for _, app in ipairs(apps) do by_id[app.id] = by_id[app.id] or app end
    if not wanted then
        wanted = {}
        for _, app in ipairs(apps) do if not app.fact then wanted[#wanted + 1] = app.id end end
    end
    for _, id in ipairs(wanted) do
        if #out < n and by_id[id] then
            out[#out + 1] = by_id[id]
            by_id[id] = nil
        end
    end
    return out
end

function M.duration(seconds)
    local minutes = math.floor(seconds / 60)
    if minutes < 60 then return minutes .. " min" end
    return ("%d h %02d"):format(math.floor(minutes / 60), minutes % 60)
end

-- The start of the day `time` is in, or of the day `back` days before.
function M.midnight(time, back)
    local d = os.date("*t", time)
    return os.time{ year = d.year, month = d.month, day = d.day - back, hour = 0 }
end

-- Days in a row with reading, up to today, or up to yesterday while today has none yet.
-- `last_before` gives the last time something was read before a time.
function M.streak(now, last_before)
    local days, last, first = 0, last_before(now + 1), M.midnight(now, 1)
    while last and last >= first do
        days = days + 1
        first = M.midnight(last, 1)
        last = last_before(M.midnight(last, 0))
    end
    return days
end

-- The apps that are not in `row`.
function M.without(apps, row)
    local used, out = {}, {}
    for _, app in ipairs(row) do used[app.id] = true end
    for _, app in ipairs(apps) do if not used[app.id] then out[#out + 1] = app end end
    return out
end

-- The ids of the tiles in `row`, with `id` added at the end or taken out.
function M.toggle(row, id)
    local ids, found = {}, false
    for _, app in ipairs(row) do
        if app.id == id then found = true else ids[#ids + 1] = app.id end
    end
    if not found then ids[#ids + 1] = id end
    return ids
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
    return ((file:match("([^/]+)/*$") or file):gsub("%.[^.]+$", ""))
end

function M.count(n) return n == 1 and "1 book" or n .. " books" end

-- The text under a cover in the library.
function M.label(book)
    if book.status == "new" then return book.title end
    if book.status == "complete" then return "\u{2713} " .. book.title end
    return M.progress({ percent_finished = book.percent }) .. " " .. book.title
end

-- The lines under the title on a book's page. `info` and `status` are from KOReader's BookList.
function M.facts(props, info, status)
    local out = {}
    if props.authors then out[#out + 1] = (props.authors:gsub("\n", ", ")) end
    if props.series then
        out[#out + 1] = props.series .. (props.series_index and " " .. props.series_index or "")
    end
    local pages = info.pages or props.pages
    out[#out + 1] = (status == "new" and "Not started" or M.progress(info))
        .. (pages and " \u{00B7} " .. pages .. (pages == 1 and " page" or " pages") or "")
    return out
end

function M.read_label(status)
    return status == "new" and "Read" or status == "complete" and "Read again" or "Continue"
end

-- Names that differ only in upper and lower case can be equal for `less`.
local function differ(a, b, less) return less(a, b) or less(b, a) end

local function by_title(a, b, less)
    if differ(a.title, b.title, less) then return less(a.title, b.title) end
    return a.file < b.file
end

local function by_series(a, b, less)
    local sa, sb = a.series or "", b.series or ""
    if differ(sa, sb, less) then return less(sa, sb) end
    local ia, ib = a.series_index or 0, b.series_index or 0
    if ia ~= ib then return ia < ib end
    return by_title(a, b, less)
end

-- The highest number first, books without one last.
local function newest(key)
    return function(a, b, less)
        local na, nb = a[key] or 0, b[key] or 0
        if na ~= nb then return na > nb end
        return by_title(a, b, less)
    end
end

-- The choices in the library. The first one is the default.
M.sorts = {
    { id = "title", label = "Title", before = by_title },
    { id = "author", label = "Author", before = function(a, b, less)
        local na, nb = a.authors or "", b.authors or ""
        if not differ(na, nb, less) then return by_series(a, b, less) end
        if na == "" or nb == "" then return nb == "" end
        return less(na, nb)
    end },
    { id = "read", label = "Last read", before = newest("read") },
    { id = "new", label = "Newest", before = newest("added") },
}
M.filters = {   -- the ids are KOReader's names for a book's status
    { id = "all", label = "All books" },
    { id = "reading", label = "Reading" },
    { id = "new", label = "Not started" },
    { id = "abandoned", label = "On hold" },
    { id = "complete", label = "Finished" },
}

-- A new list with the books of one status.
function M.filter(books, status)
    local out = {}
    for _, book in ipairs(books) do
        if not status or status == "all" or book.status == status then out[#out + 1] = book end
    end
    return out
end

-- Sorts the list and returns it. `less` compares two names.
function M.sort(books, id, less)
    local before = by_title
    for _, sort in ipairs(M.sorts) do if sort.id == id then before = sort.before end end
    table.sort(books, function(a, b) return before(a, b, less) end)
    return books
end

-- The nearest page number that exists, the number of pages, and the first item on the page.
function M.page(number, items, per_page)
    local pages = math.max(1, math.ceil(items / per_page))
    number = math.max(1, math.min(pages, number))
    return number, pages, (number - 1) * per_page + 1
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
        table.sort(group.books, function(a, b) return by_series(a, b, less) end)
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
        label = px(4.5), label_font = px(2.7), text_font = px(3), title_font = px(4.6), button = px(9),
        icon = px(9), cell = px(17), grid_cell = px(24), bar = px(7),
    }
    l.width = math.floor(100 * u) - 2 * l.margin
    l.cover_w = math.floor((l.width - 2 * l.gap) / 3)
    l.cover_h = math.floor(l.cover_w * 1.5)
    -- The library: as many rows of four covers as fit between the bars.
    l.tiles, l.tile_gap = 4, px(2)
    l.tile_w = math.floor((l.width - (l.tiles - 1) * l.gap) / l.tiles)
    l.tile_h = math.floor(l.tile_w * 1.5)
    local rows = math.floor((h - l.status - 3 * l.head - l.tile_gap) / (l.tile_h + l.label + l.tile_gap))
    l.per_page = l.tiles * math.max(1, rows)
    l.clock = px(19)
    l.date = px(5)
    l.apps_h = l.cell + 2 * px(1.5)
    local used = l.status + l.clock + l.date + 2 * l.head + l.cover_h + l.label + l.apps_h + l.margin
    -- What is left goes above the clock, under the date and between the sections.
    l.space = math.max(0, math.floor((h - used) / 3))
    l.used = used
    return l
end

-- The size of a cover of w x h that fills a box without changing its shape.
function M.cover_size(w, h, max_w, max_h)
    local scale = math.min(max_w / w, max_h / h)
    return math.max(1, math.floor(w * scale + 0.5)), math.max(1, math.floor(h * scale + 0.5))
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
