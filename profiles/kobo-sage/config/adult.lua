-- Kobo Sage values, on top of the setups in profile.lua (base, adult, pen).
-- ZenOS values not listed stay at the ZenOS 4.4.2 default.
local S = require("kk.settings")
local dev = ...

local BLACK = { 0, 0, 0 }

return {
    reader = {
        download_dir = dev.books,   -- OPDS downloads go straight into the library
        kobo_plugin = S.DEL,   -- kobo.koplugin is gone (profile.sh)
    },
    zenos = {
        -- No brightness schedule: the kindle-pw3 values (10/3) are on the PW3's 0-24
        -- light scale, the Sage uses 0-100.
        browser_hide_up_folder = { lock_home_folder = "on" },
        -- Zen Mode hides KOReader's own tabs (settings, tools, search) in the top menu.
        features = { zen_mode = false },
        group_view = { display_mode = { collections = "mosaic_image", history = "mosaic_image" } },
        navbar = {
            filled_background_color = BLACK, filled_background_opacity = 100, outlined_color = BLACK,
            show_tabs = { continue = true, favorites = false, folder = true, manga = true },
            tab_order = S.replace({ "books", "authors", "series", "home", "continue", "manga", "folder" }),
            folder_path = "/mnt/onboard", folder_label = "Files",   -- the whole storage
            manga_action = "rakuyomi",
        },
        quick_settings = {
            button_order = S.replace({ "wifi", "night", "restart", "sleep", "zen_settings", "opds", "cb_sudoku" }),
            custom_buttons = S.replace({
                { id = "cb_sudoku", label = "Sudoku", icon = "quick_puzzle", action = { sudokuplus_open = true } },
            }),
        },
        -- Skip ZenOS's first-run tour.
        _meta = { quickstart_completed = true, quickstart_menu_tour_pending = false,
                  quickstart_reader_tour_pending = false, quickstart_shown_for_version = "4.4.2" },
    },
    -- Home screen: the current book, today's stats and recent books, no quote.
    -- ZenOS shows its default rows, with the quote, when no row here is on.
    home = { settings = { rows = { enabled = { featured = true, stats_triplet = true, strip = true, quotes = false } } } },
}
