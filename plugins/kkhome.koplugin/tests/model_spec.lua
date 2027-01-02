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
        assert.same({ "sudoku", "stats" }, ids(model.available(catalog, function(m) return has[m] end)))
    end)

    it("puts the chosen apps first in the row and fills it up", function()
        local all = model.available(catalog, function() return true end)
        assert.same({ "timer", "sudoku", "minesweeper", "notes" }, ids(model.row(all, { "timer", "gone" }, 4)))
        assert.same({ "sudoku", "minesweeper", "notes", "stats" }, ids(model.row(all, nil, 4)))
    end)

    it("has an icon and one way to open for every app, and no id twice", function()
        local seen = {}
        for _, app in ipairs(catalog) do
            assert.is_nil(seen[app.id])
            seen[app.id] = true
            assert.is_true((app.event ~= nil) ~= (app.method ~= nil), app.id)
            assert(io.open(DIR .. "/icons/" .. app.id .. ".svg")):close()
        end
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
        end)
    end

    it("waits for the next full minute", function()
        assert.equal(60, model.next_minute(120))
        assert.equal(1, model.next_minute(179))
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
