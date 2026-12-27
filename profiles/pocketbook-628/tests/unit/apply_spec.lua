local apply = require("apply")

local PROFILE = "profiles/pocketbook-628"
require("kk.private").file = "/nonexistent"   -- not the developer's own local.lua
local specs = apply.specs(PROFILE, "adult")

describe("pocketbook-628 config", function()
    it("has the adult ZenOS setup on PocketBook paths", function()
        local w = apply.wanted({}, specs)
        assert.equal("/mnt/ext1", w.reader.home_dir)
        assert.equal("/mnt/ext1/Books", w.reader.download_dir)
        assert.equal("Readerly R", w.reader.cre_font)
        assert.is_nil(w.zenos.features.lockdown_mode)
        assert.is_nil(w.zenos.features.brightness_schedule)   -- Kindle values are on a 0-24 scale
    end)

    it("has no sleep button, which would power the PocketBook off", function()
        local qs = apply.wanted({ zenos = { quick_settings = { show_buttons = { sleep = true } } } }, specs).zenos.quick_settings
        assert.is_false(qs.show_buttons.sleep)
        for _, id in ipairs(qs.button_order) do assert.not_equal("sleep", id) end
    end)

    it("applying twice changes nothing more", function()
        local once = apply.wanted({}, specs)
        assert.same(once, apply.wanted(once, specs))
    end)
end)
