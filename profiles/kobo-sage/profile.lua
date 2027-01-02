-- What tools/apply.lua merges for this profile: per KOReader folder, the setups
-- (setups/<name>.lua) in order, then config/common.lua and config/<name>.lua.
return {
    device = {   -- paths on the Kobo, for the setups
        books = "/mnt/onboard/Books",   -- the rest of the storage is in the Files tab
        news = "/mnt/onboard/News",
    },
    setups = {
        { name = "adult", dir = ".adds/koreader",
          use = { "base", "zenos", "font", "battery", "adult", "zenos-library",
                  "highlights", "dictionary", "news", "pen" } },
    },
}
