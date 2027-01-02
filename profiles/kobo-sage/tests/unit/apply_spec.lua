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

    it("has the adult setup", function()
        local w = apply.wanted({}, specs)
        assert.equal("/mnt/onboard/Books", w.reader.home_dir)
        assert.same({ night_mode = true }, w.gestures.gesture_fm.tap_left_bottom_corner)
        assert.equal("Readerly R", w.reader.cre_font)
        assert.is_true(w.reader.exporter.markdown.enabled)
        assert.equal(600, w.reader.auto_suspend_timeout_seconds)
    end)

    it("switches ZenOS off and leaves its settings alone", function()
        local used = { features = { zen_mode = true }, navbar = { show_tabs = { favorites = true } } }
        local home = { settings = { goals = { daily_target = 30 } } }
        local w = apply.wanted({ zenos = used, home = home, reader = { end_document_action = "zen_end_book" } }, specs)
        assert.same({ autowarmth = true, zenos = true }, w.reader.plugins_disabled)
        assert.equal("pop-up", w.reader.end_document_action)   -- KOReader does not know ZenOS's value
        assert.same(used, w.zenos)
        assert.same(home, w.home)
        assert.same({}, apply.wanted({}, specs).zenos)   -- no ZenOS settings on a new device
    end)

    it("downloads OPDS books into Books and drops the kobo.koplugin settings", function()
        local w = apply.wanted({ reader = { kobo_plugin = { sync_reading_state = true } } }, specs)
        assert.equal("/mnt/onboard/Books", w.reader.download_dir)
        assert.is_nil(w.reader.kobo_plugin)
    end)

    it("has News and Files as tiles and keeps the tiles picked on the device", function()
        local w = apply.wanted({ reader = { kkhome = { row = { "notes" }, folders = { { id = "old" } } } } }, specs)
        assert.same({ { id = "news", label = "News", path = "/mnt/onboard/News" },
            { id = "files", label = "Files", path = "/mnt/onboard" } }, w.reader.kkhome.folders)
        assert.same({ "notes" }, w.reader.kkhome.row)
        assert.is_nil(apply.wanted({}, specs).reader.kkhome.row)
    end)

    it("changes the light by the clock and turns only between the upright positions", function()
        local w = apply.wanted({}, specs)
        assert.is_false(w.reader.input_ignore_gsensor)
        assert.is_true(w.reader.input_lock_gsensor)
        assert.is_true(w.reader.lock_rotation)
        local light = w.reader.kkhome.light
        assert.is_true(light.night.night_mode)
        assert.is_false(light.day.night_mode)
        assert.is_true(light.day.warmth <= 10 and light.night.warmth <= 10)   -- the Sage's warmth scale
    end)

    it("saves news outside the library", function()
        assert.equal("/mnt/onboard/News/", apply.wanted({}, specs).news.custom_dl_dir)
    end)

    it("applying twice changes nothing more", function()
        local once = apply.wanted({}, specs)
        assert.same(once, apply.wanted(once, specs))
    end)
end)
