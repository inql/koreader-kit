-- What tools/apply.lua merges for this profile: per KOReader folder, the setups
-- (setups/<name>.lua) in order, then config/common.lua and config/<name>.lua.
return {
    device = {   -- paths on the Kindle, for the setups
        books = "/mnt/us/documents/Books",
        news = "/mnt/us/documents/News",
    },
    setups = {
        { name = "adult", dir = "koreader",
          use = { "base", "zenos", "owner", "font", "battery", "adult", "zenos-library",
                  "highlights", "dictionary", "news" } },
        { name = "kids", dir = "koreader-kids", marker = ".kids-mode",   -- touch <dir>/.kids-mode
          use = { "base", "zenos", "owner", "font", "battery", "kids" } },
    },
}
