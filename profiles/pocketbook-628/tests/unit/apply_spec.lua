local apply = require("apply")

local PROFILE = "profiles/pocketbook-628"
require("kk.private").file = "/nonexistent"   -- not the developer's own local.lua
local specs = apply.specs(PROFILE, "adult")

describe("pocketbook-628 config", function()
    it("has the adult setup on PocketBook paths", function()
        local w = apply.wanted({}, specs)
        assert.equal("/mnt/ext1", w.reader.home_dir)
        assert.equal("/mnt/ext1/Books", w.reader.download_dir)
        assert.equal("Readerly R", w.reader.cre_font)
        assert.same({}, w.reader.kkhome.folders)   -- the library is the whole storage, so no Files tile
        assert.is_nil(w.reader.kkhome.light)
        assert.same({}, w.zenos)
    end)

    it("applying twice changes nothing more", function()
        local once = apply.wanted({}, specs)
        assert.same(once, apply.wanted(once, specs))
    end)
end)
