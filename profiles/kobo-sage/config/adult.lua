-- Kobo Sage values, on top of the setups in profile.lua.
local S = require("kk.settings")
local dev = ...

return {
    reader = {
        download_dir = dev.books,   -- OPDS downloads go straight into the library
        -- The screen turns by itself between the two upright positions, so the page buttons can
        -- be on the left or on the right. Settings > Screen > Rotation turns it sideways by hand.
        input_ignore_gsensor = false,
        input_lock_gsensor = true,
        lock_rotation = true,   -- or opening and closing a book turns it back
        kobo_plugin = S.DEL,   -- kobo.koplugin is gone (profile.sh)
        -- Asleep: the cover of the book, over the whole screen. Much narrower covers keep their shape.
        screensaver_type = "cover",
        screensaver_show_message = false,
        screensaver_img_background = "white",
        screensaver_stretch_images = true,
        screensaver_stretch_limit_percentage = 8,
        -- The Sage has no light sensor. Brightness is 0-100, warmth 0-10.
        kkhome = { light = {
            day = { at = "07:00", brightness = 12, warmth = 0, night_mode = false },
            night = { at = "21:00", brightness = 6, warmth = 6, night_mode = true },
        } },
    },
}
