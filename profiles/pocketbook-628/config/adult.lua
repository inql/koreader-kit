-- PocketBook 628 values, on top of the setups in profile.lua.
-- ZenOS values not listed stay at the ZenOS 4.4.1 default.
local S = require("kk.settings")

return {
    reader = {
        download_dir = "/mnt/ext1/Books",   -- OPDS downloads
    },
    zenos = {
        quick_settings = {
            -- No sleep button: KOReader cannot suspend a PocketBook, so ZenOS would
            -- power it off. The power key still sleeps.
            button_order = S.replace({ "wifi", "night", "restart", "zen_settings", "opds" }),
            show_buttons = { sleep = false },
        },
        -- Skip ZenOS's first-run tour.
        _meta = { quickstart_completed = true, quickstart_menu_tour_pending = false,
                  quickstart_reader_tour_pending = false, quickstart_shown_for_version = "4.4.1" },
    },
}
