-- What tools/apply.lua merges for this profile: per KOReader folder, the setups
-- (setups/<name>.lua) in order, then config/common.lua and config/<name>.lua.
return {
    device = {   -- paths on the Kobo, for the setups
        books = "/mnt/onboard/Books",
        news = "/mnt/onboard/News",
        files = "/mnt/onboard",   -- the whole storage
    },
    setups = {
        { name = "adult", dir = ".adds/koreader",
          use = { "base", "home", "font", "battery", "adult", "highlights", "dictionary", "news", "pen" } },
    },
}
