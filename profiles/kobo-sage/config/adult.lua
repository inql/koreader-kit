-- Kobo Sage values, on top of the setups in profile.lua (base, adult, pen).
-- ZenOS values not listed stay at the ZenOS 4.4.1 default.
local S = require("kk.settings")

local BLACK = { 0, 0, 0 }

return {
    reader = {
        -- OPDS downloads. A normal folder, so Kobo's own software lists them too.
        download_dir = "/mnt/onboard/Books",
        kobo_plugin = S.DEL,   -- kobo.koplugin is gone (profile.sh)
    },
    zenos = {
        -- No brightness schedule: the kindle-pw3 values (10/3) are on the PW3's 0-24
        -- light scale, the Sage uses 0-100.
        browser_hide_up_folder = { lock_home_folder = "on" },
        group_view = { display_mode = { collections = "mosaic_image", history = "mosaic_image" } },
        navbar = { filled_background_color = BLACK, filled_background_opacity = 100, outlined_color = BLACK },
        quick_settings = {
            button_order = S.replace({ "wifi", "night", "restart", "sleep", "zen_settings", "opds", "cb_sudoku" }),
            custom_buttons = S.replace({
                { id = "cb_sudoku", label = "Sudoku", icon = "quick_puzzle", action = { sudokuplus_open = true } },
            }),
        },
        -- Skip ZenOS's first-run tour.
        _meta = { quickstart_completed = true, quickstart_menu_tour_pending = false,
                  quickstart_reader_tour_pending = false, quickstart_shown_for_version = "4.4.1" },
    },
}
