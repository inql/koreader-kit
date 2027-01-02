local DIR = "plugins/kkhome.koplugin"
local model = dofile(DIR .. "/model.lua")
local catalog = dofile(DIR .. "/apps.lua")

local function ids(apps)
    local out = {}
    for i, app in ipairs(apps) do out[i] = app.id end
    return out
end

describe("kkhome apps", function()
    it("shows only apps whose plugin is loaded", function()
        local has = { statistics = true, sudokuplus = true }
        assert.same({ "sudoku", "stats", "today", "streak" }, ids(model.available(catalog, function(m) return has[m] end)))
    end)

    it("shows the chosen apps in the row, or the first ones", function()
        local all = model.available(catalog, function() return true end)
        assert.same({ "timer", "sudoku" }, ids(model.row(all, { "timer", "gone", "sudoku", "timer" }, 4)))
        assert.same({ "timer" }, ids(model.row(all, { "timer", "sudoku" }, 1)))
        assert.same({}, model.row(all, {}, 4))
        assert.same({ "sudoku", "minesweeper", "notes", "stats" }, ids(model.row(all, nil, 4)))
    end)

    it("fits any number of apps on the apps page", function()
        for _, screen in ipairs({ { 1440, 1920 }, { 1072, 1448 }, { 758, 1024 } }) do
            local l = model.layout(screen[1], screen[2])
            local h = screen[2] - l.status - l.head - l.gap
            for n = 0, 24 do
                local cols, cell = model.apps_grid(l, h, n)
                assert.is_true(math.ceil(n / cols) * cell <= h)
                assert.is_true(cell >= l.icon + l.label, n .. " apps")
            end
        end
    end)

    it("adds a tile at the end, or takes it out", function()
        local row = { { id = "a" }, { id = "b" } }
        assert.same({ "a", "b", "c" }, model.toggle(row, "c"))
        assert.same({ "b" }, model.toggle(row, "a"))
        assert.same({ "a" }, model.toggle({}, "a"))
        assert.same({ { id = "c" } }, model.without({ { id = "a" }, { id = "c" } }, row))
    end)

    it("has an icon and one way to open for every app, and no id twice", function()
        local seen = {}
        for _, app in ipairs(catalog) do
            assert.is_nil(seen[app.id])
            seen[app.id] = true
            assert.is_true((app.event ~= nil) ~= (app.method ~= nil), app.id)
            if not app.fact then assert(io.open(DIR .. "/icons/" .. app.id .. ".svg")):close() end
        end
    end)
end)

describe("kkhome statistics", function()
    -- 2026-03-29 and 2026-10-25 have 23 and 25 hours in Europe.
    local function at(month, day, hour) return os.time{ year = 2026, month = month, day = day, hour = hour } end
    local function streak(now, times)
        return model.streak(now, function(time)
            local last
            for _, t in ipairs(times) do if t < time and (not last or t > last) then last = t end end
            return last
        end)
    end

    it("count the days in a row", function()
        local now = at(3, 30, 20)
        assert.equal(0, streak(now, {}))
        assert.equal(0, streak(now, { at(3, 28, 23) }))
        assert.equal(1, streak(now, { at(3, 30, 8), at(3, 30, 9) }))
        assert.equal(2, streak(now, { at(3, 28, 23), at(3, 29, 1) }))
        assert.equal(3, streak(now, { at(3, 26, 12), at(3, 28, 0), at(3, 29, 23), at(3, 30, 0) }))
        assert.equal(3, streak(at(10, 26, 0), { at(10, 24, 23), at(10, 25, 0), at(10, 26, 0) }))
    end)

    it("show minutes, then hours", function()
        assert.equal("0 min", model.duration(59))
        assert.equal("59 min", model.duration(3599))
        assert.equal("2 h 05", model.duration(7500))
    end)

    it("are in the row only when chosen", function()
        local all = { { id = "a" }, { id = "today", fact = true } }
        assert.same({ "a" }, ids(model.row(all, nil, 4)))
        assert.same({ "today" }, ids(model.row(all, { "today" }, 4)))
    end)
end)

describe("kkhome books", function()
    it("takes the last three that still exist", function()
        local hist = { { file = "a" }, { file = "b", dim = true }, { file = "c" }, { file = "d" }, { file = "e" } }
        assert.same({ "a", "c", "d" }, model.recent(hist, 3))
        assert.same({}, model.recent({}, 3))
    end)

    it("says how much is read", function()
        assert.equal("0%", model.progress({ been_opened = false }))
        assert.equal("43%", model.progress({ percent_finished = 0.428 }))
        assert.equal("Finished", model.progress({ percent_finished = 0.97, status = "complete" }))
    end)

    it("makes a title from a file name", function()
        assert.equal("A Book v1.2", model.title("/books/x/A Book v1.2.epub"))
    end)
end)

describe("kkhome layout", function()
    for name, s in pairs({ ["kobo-sage"] = { 1440, 1920 }, ["kindle-pw3"] = { 1072, 1448 },
            ["pocketbook-628"] = { 758, 1024 }, ["sideways"] = { 1920, 1440 } }) do
        it("fits on " .. name, function()
            local l = model.layout(s[1], s[2])
            assert.is_true(l.used + 2.5 * l.space <= s[2])
            assert.is_true(3 * l.cover_w + 2 * l.gap <= l.width)
            assert.is_true(4 * l.icon < l.width)
            assert.equal(12, l.per_page)
            assert.is_true(l.tiles * l.tile_w + (l.tiles - 1) * l.gap <= l.width)
        end)
    end

    it("waits for the next full minute", function()
        assert.equal(60, model.next_minute(120))
        assert.equal(1, model.next_minute(179))
    end)
end)

describe("kkhome cover", function()
    it("keeps its shape and stays inside the frame", function()
        assert.same({ 396, 571 }, { model.cover_size(444, 640, 396, 596) })   -- a little wide: room above and below
        assert.same({ 368, 596 }, { model.cover_size(183, 296, 396, 596) })   -- narrow: room left and right
    end)
end)

describe("kkhome light bar", function()
    it("turns a place on the bar into a step", function()
        assert.equal(0, model.bar_value(0, 1000, 0, 100))
        assert.equal(12, model.bar_value(118, 1000, 0, 100))
        assert.equal(5, model.bar_value(500, 1000, 0, 10))
        assert.equal(24, model.bar_value(1000, 1000, 0, 24))
    end)

    it("stays inside the bar when the finger leaves it", function()
        assert.equal(0, model.bar_value(-50, 1000, 0, 100))
        assert.equal(100, model.bar_value(1200, 1000, 0, 100))
    end)
end)

describe("kkhome book page", function()
    it("lists author, series and progress", function()
        assert.same({ "Ann Bell, Cy Dunn", "Sky Tales 2", "43% \u{00B7} 100 pages" }, model.facts(
            { authors = "Ann Bell\nCy Dunn", series = "Sky Tales", series_index = 2 },
            { percent_finished = 0.43, pages = 100 }, "reading"))
    end)

    it("leaves out what is not known", function()
        assert.same({ "Not started" }, model.facts({}, {}, "new"))
        assert.same({ "Sky Tales", "Not started \u{00B7} 7 pages" }, model.facts({ series = "Sky Tales", pages = 7 }, {}, "new"))
    end)

    it("names the button after the status", function()
        assert.equal("Read", model.read_label("new"))
        assert.equal("Continue", model.read_label("abandoned"))
        assert.equal("Read again", model.read_label("complete"))
    end)
end)

describe("kkhome authors and series", function()
    local function less(a, b) return a < b end
    local books = {
        { file = "1", title = "Sea", authors = "Cy Dunn\nAnn Bell", series = "Sky", series_index = 10 },
        { file = "2", title = "Moon", authors = "Ann Bell", series = "Sky", series_index = 2 },
        { file = "3", title = "Hills", authors = "Ann Bell" },
        { file = "4", title = "River" },
    }
    local function show(key)
        local out = {}
        for _, group in ipairs(model.groups(books, key, less)) do
            local titles = {}
            for i, book in ipairs(group.books) do titles[i] = book.title end
            out[#out + 1] = tostring(group.name) .. ": " .. table.concat(titles, " ")
        end
        return out
    end

    it("lists a book under each of its authors, unknown authors last", function()
        assert.same({ "Ann Bell: Hills Moon Sea", "Cy Dunn: Sea", "nil: River" }, show("authors"))
    end)

    it("lists only books in a series, in reading order", function()
        assert.same({ "Sky: Moon Sea" }, show("series"))
    end)
end)

describe("kkhome library", function()
    local function less(a, b) return a < b end
    local books = {
        { file = "1", title = "Sea", authors = "Cy Dunn", status = "reading", percent = 0.428, added = 30, read = 200 },
        { file = "2", title = "Moon", authors = "Ann Bell", series = "Sky", series_index = 10, status = "new", added = 40 },
        { file = "3", title = "Hills", authors = "Ann Bell", series = "Sky", series_index = 9, status = "complete", added = 10, read = 300 },
        { file = "5", title = "River", status = "new", added = 20 },
        { file = "4", title = "River", status = "abandoned", added = 20 },
    }
    local function files(list)
        local out = {}
        for i, book in ipairs(list) do out[i] = book.file end
        return table.concat(out, " ")
    end
    local function sorted(id) return files(model.sort(model.filter(books), id, less)) end

    it("sorts by title, also without a setting", function()
        assert.equal("3 2 4 5 1", sorted("title"))
        assert.equal("3 2 4 5 1", sorted(nil))
    end)

    it("sorts by author, then by series, unknown authors last", function()
        assert.equal("3 2 1 4 5", sorted("author"))
    end)

    it("sorts by last read and by newest", function()
        assert.equal("3 1 2 4 5", sorted("read"))
        assert.equal("2 1 4 5 3", sorted("new"))
    end)

    it("filters by status and leaves the list alone", function()
        assert.equal("2 5", files(model.filter(books, "new")))
        assert.equal("1 2 3 5 4", files(model.filter(books, "all")))
        assert.equal("1 2 3 5 4", files(books))
    end)

    it("marks started and finished books", function()
        assert.equal("43% Sea", model.label(books[1]))
        assert.equal("Moon", model.label(books[2]))
        assert.equal("\u{2713} Hills", model.label(books[3]))
    end)

    it("stays on a page that exists", function()
        assert.same({ 2, 3, 13 }, { model.page(2, 30, 12) })
        assert.same({ 3, 3, 25 }, { model.page(9, 30, 12) })
        assert.same({ 1, 1, 1 }, { model.page(0, 0, 12) })
        assert.same({ 1, 1, 1 }, { model.page(2, 12, 12) })
    end)
end)

describe("kkhome folders", function()
    it("come after the apps, when they exist", function()
        local apps = model.available({ { id = "a", module = "a" }, { id = "b", module = "b" } },
            function(module) return module == "b" end,
            { { id = "news", path = "/news" }, { id = "gone", path = "/gone" } },
            function(path) return path == "/news" end)
        assert.same({ "b", "news" }, { apps[1].id, apps[2].id })
        assert.is_nil(apps[3])
    end)

    it("knows what is inside the library", function()
        assert.is_true(model.inside("/mnt/Books", "/mnt/Books/"))
        assert.is_true(model.inside("/mnt/Books/Shelf", "/mnt/Books"))
        assert.is_false(model.inside("/mnt/Books2", "/mnt/Books"))
        assert.is_false(model.inside("/mnt", "/mnt/Books"))
    end)
end)

describe("kkhome light by the clock", function()
    local plan = { day = { at = "07:00" }, night = { at = "21:30" } }
    local function at(day, hour, min) return os.time{ year = 2026, month = 3, day = day, hour = hour, min = min } end
    local function check(now, part, since, next_at)
        local p, s, n = model.light_part(plan, now)
        assert.equal(plan[part], p)
        assert.same({ since, next_at }, { s, n })
    end

    it("finds the part for now and the next switch", function()
        check(at(10, 12, 0), "day", at(10, 7, 0), at(10, 21, 30))
        check(at(10, 23, 0), "night", at(10, 21, 30), at(11, 7, 0))
        check(at(10, 21, 30), "night", at(10, 21, 30), at(11, 7, 0))
    end)

    it("is still the night of the day before in the early morning, also on the first of a month", function()
        check(at(1, 6, 59), "night", at(0, 21, 30), at(1, 7, 0))
    end)
end)

-- The same random values in each run.
describe("kkhome with random values", function()
    local random = math.random
    before_each(function() math.randomseed(42) end)
    local function some(list) return list[random(#list)] end
    -- As in KOReader: upper and lower case are equal.
    local function less(a, b) return a:lower() < b:lower() end

    it("keeps the pages inside the screen", function()
        for _ = 1, 2000 do
            local w = random(480, 2000)
            local h = math.floor(w * (1.25 + random() * 0.75))
            local l = model.layout(w, h)
            local size = w .. "x" .. h
            assert.is_true(l.used + 3 * l.space <= h, size)
            assert.is_true(l.width + 2 * l.margin <= w, size)
            assert.is_true(3 * l.cover_w + 2 * l.gap <= l.width, size)
            assert.is_true(l.tiles * l.tile_w + (l.tiles - 1) * l.gap <= l.width, size)
            local rows = l.per_page / l.tiles
            assert.is_true(l.status + 3 * l.head + l.tile_gap + rows * (l.tile_h + l.label + l.tile_gap) <= h, size)
            local n = random(0, 40)
            local cols, cell = model.apps_grid(l, h / 2, n)
            assert.is_true(cols * cell <= w and math.ceil(n / cols) * cell <= h / 2, size .. " with " .. n .. " apps")
        end
    end)

    it("fits any cover in its box", function()
        for _ = 1, 2000 do
            local max_w, max_h = random(50, 800), random(50, 1200)
            local w, h = model.cover_size(random(1, 9000), random(1, 9000), max_w, max_h)
            assert.is_true(w >= 1 and h >= 1 and w <= max_w and h <= max_h)
            assert.is_true(w == max_w or h == max_h)
        end
    end)

    it("keeps a bar between its ends", function()
        for _ = 1, 2000 do
            local min = random(0, 5)
            local max = min + random(1, 100)
            local value = model.bar_value(random(-500, 2500), random(1, 2000), min, max)
            assert.is_true(value >= min and value <= max and value % 1 == 0)
        end
    end)

    it("sorts and groups books with anything missing or equal", function()
        for _ = 1, 300 do
            local books = {}
            for i = 1, random(0, 60) do
                books[i] = { file = "/" .. i, title = some{ "", "Sea", "sea", "SEA", "Moon", "moon", "كتاب" },
                    authors = some{ false, "", "\n", "Ann", "ann", "Ann\nBob" } or nil, series = some{ false, "", "Sky", "sky" } or nil,
                    series_index = some{ false, 0, 1, 2.5 } or nil, added = some{ false, 5, 9 } or nil, read = some{ false, 5, 9 } or nil }
            end
            for _, sort in ipairs(model.sorts) do
                local function before(a, b) return sort.before(a, b, less) end
                model.sort(books, sort.id, less)
                for i = 1, #books do
                    for j = i + 1, #books do
                        assert.is_true(before(books[i], books[j]) and not before(books[j], books[i]), sort.id)
                    end
                end
            end
            local n = 0
            for _, group in ipairs(model.groups(books, "authors", less)) do n = n + #group.books end
            assert.is_true(n >= #books)
        end
    end)

    it("finds a page that exists", function()
        for _ = 1, 2000 do
            local items, per_page = random(0, 500), random(1, 20)
            local number, pages, first = model.page(random(-5, 600), items, per_page)
            assert.is_true(number >= 1 and number <= pages and first >= 1 and first <= math.max(1, items))
        end
    end)

    it("names any file", function()
        for _ = 1, 2000 do
            local file = {}
            for i = 1, random(1, 12) do file[i] = some{ "/", ".", "a", " ", "%", "é", "-" } end
            assert.is_string(model.title(table.concat(file)))
        end
    end)

    it("knows the part of the light plan at any time of the year", function()
        for _ = 1, 3000 do
            local plan = { day = { at = ("%02d:%02d"):format(random(0, 23), random(0, 59)) },
                night = { at = ("%02d:%02d"):format(random(0, 23), random(0, 59)) } }
            local now = 1767225600 + random(0, 2 * 365 * 86400)
            local part, since, next_at = model.light_part(plan, now)
            assert.is_true(part == plan.day or part == plan.night)
            assert.is_true(since <= now and now < next_at and next_at - since <= 25 * 3600)
        end
    end)

    it("counts the days in a row as a calendar does", function()
        for _ = 1, 500 do
            local now = 1767225600 + random(0, 365 * 86400)
            local times, read = {}, {}
            for back = 0, 30 do
                local d = os.date("*t", now)
                if random(8) > 1 then
                    local time = os.time{ year = d.year, month = d.month, day = d.day - back, hour = random(0, 23), min = random(0, 59) }
                    if time <= now then read[back] = true; times[#times + 1] = time end
                end
            end
            local days = 0
            for back = read[0] and 0 or 1, 30 do
                if not read[back] then break end
                days = days + 1
            end
            assert.equal(days, model.streak(now, function(before)
                local last
                for _, time in ipairs(times) do if time < before and (not last or time > last) then last = time end end
                return last
            end))
        end
    end)
end)
