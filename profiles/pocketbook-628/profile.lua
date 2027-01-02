-- What tools/apply.lua merges for this profile: per KOReader folder, the setups
-- (setups/<name>.lua) in order, then config/common.lua and config/<name>.lua.
return {
    device = {   -- paths on the PocketBook, for the setups
        books = "/mnt/ext1",   -- books can be in any folder of the storage
    },
    setups = {
        { name = "adult", dir = "applications/koreader",
          use = { "base", "zenos", "font", "battery", "adult", "zenos-library", "highlights" } },
    },
}
