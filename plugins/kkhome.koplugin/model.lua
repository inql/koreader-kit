-- What the home screen shows and where, without any KOReader code, so the unit
-- tests can run it.
local M = {}

-- The apps whose module is loaded, in catalog order.
function M.available(catalog, has)
    local out = {}
    for _, app in ipairs(catalog) do
        if has(app.module) then out[#out + 1] = app end
    end
    return out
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

-- Seconds until the clock shows another minute.
function M.next_minute(now) return 60 - now % 60 end

return M
