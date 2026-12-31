local apply = require("apply")

local PROFILE = "profiles/kobo-sage"
require("kk.private").file = "/nonexistent"   -- not the developer's own local.lua
local specs = apply.specs(PROFILE, "adult")

describe("kobo-sage config", function()
    it("turns on Ink Away palm rejection on a fresh KOReader", function()
        local w = apply.wanted({}, specs)
        assert.is_true(w.reader.inkaway_palm_reject)
        assert.equal("navigate", w.reader.inkaway_finger_mode)
    end)

    it("keeps the reader's other settings", function()
        local w = apply.wanted({ reader = { inkaway_stabilizer = 60, inkaway_palm_reject = false } }, specs)
        assert.equal(60, w.reader.inkaway_stabilizer)
        assert.is_true(w.reader.inkaway_palm_reject)
    end)

    it("has the adult ZenOS setup without the kids parts", function()
        local w = apply.wanted({}, specs)
        local qs = w.zenos.quick_settings
        assert.same({ "wifi", "night", "restart", "sleep", "zen_settings", "opds", "cb_sudoku" }, qs.button_order)
        assert.equal(1, #qs.custom_buttons)
        assert.equal("cb_sudoku", qs.custom_buttons[1].id)
        assert.is_nil(w.zenos.features.lockdown_mode)
        assert.equal("/mnt/onboard/Books", w.reader.home_dir)
        assert.same({ night_mode = true }, w.gestures.gesture_fm.tap_left_bottom_corner)
        assert.equal("Readerly R", w.reader.cre_font)
        assert.is_true(w.reader.exporter.markdown.enabled)
        assert.equal(600, w.reader.auto_suspend_timeout_seconds)
    end)

    it("downloads OPDS books into Books and drops the kobo.koplugin settings", function()
        local w = apply.wanted({ reader = { kobo_plugin = { sync_reading_state = true } } }, specs)
        assert.equal("/mnt/onboard/Books", w.reader.download_dir)
        assert.is_nil(w.reader.kobo_plugin)
    end)

    it("shows KOReader's menus, Files and Manga tabs, no favourites", function()
        local w = apply.wanted({ zenos = { features = { zen_mode = true }, navbar = { show_tabs = { favorites = true } } } }, specs)
        assert.is_false(w.zenos.features.zen_mode)
        local nav = w.zenos.navbar
        assert.is_false(nav.show_tabs.favorites)
        assert.is_true(nav.show_tabs.folder and nav.show_tabs.manga and nav.show_tabs.news)
        assert.equal("/mnt/onboard", nav.folder_path)
        assert.same({ "books", "authors", "series", "home", "manga", "news", "folder" }, nav.tab_order)
        local shown = 0
        for _, on in pairs(nav.show_tabs) do if on then shown = shown + 1 end end
        assert.is_true(shown <= 7)   -- ZenOS leaves out the rest
    end)

    it("changes the light by the clock and does not rotate by itself", function()
        local w = apply.wanted({}, specs)
        assert.is_true(w.reader.input_ignore_gsensor)
        assert.is_true(w.zenos.features.brightness_schedule and w.zenos.features.warmth_schedule)
        local warmth = w.zenos.warmth_schedule
        assert.is_true(warmth.day_value <= 10 and warmth.night_value <= 10)   -- the Sage's warmth scale
    end)

    it("saves news outside the library", function()
        local w = apply.wanted({}, specs)
        assert.equal("/mnt/onboard/News/", w.news.custom_dl_dir)
        assert.equal("/mnt/onboard/News", w.zenos.navbar.news_folder)
    end)

    it("drops the home screen quote and keeps the reading goals", function()
        local w = apply.wanted({ home = { settings = { goals = { daily_target = 30 },
            rows = { enabled = { quotes = true, strip = true } } } } }, specs)
        assert.same({ goals = { daily_target = 30 },
            rows = { enabled = { featured = true, stats_triplet = true, strip = true, quotes = false } } }, w.home.settings)
    end)

    it("applying twice changes nothing more", function()
        local once = apply.wanted({}, specs)
        assert.same(once, apply.wanted(once, specs))
    end)
end)
