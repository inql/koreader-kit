-- Kobo Sage values, on top of the setups in profile.lua.
local S = require("kk.settings")
local dev = ...

return {
    reader = {
        download_dir = dev.books,   -- OPDS downloads go straight into the library
        input_ignore_gsensor = true,   -- no auto rotation; Settings > Screen > Rotation turns it by hand
        kobo_plugin = S.DEL,   -- kobo.koplugin is gone (profile.sh)
        -- The Sage has no light sensor. Brightness is 0-100, warmth 0-10.
        kkhome = { light = {
            day = { at = "07:00", brightness = 12, warmth = 0, night_mode = false },
            night = { at = "21:00", brightness = 6, warmth = 6, night_mode = true },
        } },
    },
}
