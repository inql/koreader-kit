-- The grown-up reader: library at dev.books, frontlight and night mode gestures.
local S = require("kk.settings")
local dev = ...

return {
    reader = {
        home_dir = dev.books,
    },
    gestures = {
        tap_left_bottom_corner = S.replace({ night_mode = true }),
        two_finger_swipe_north = S.replace({ increase_frontlight = 0 }),
        two_finger_swipe_south = S.replace({ decrease_frontlight = 0 }),
        two_finger_tap_top_left_corner = S.DEL,   -- hit the first book cover
        tap_top_left_corner = S.DEL,
        tap_top_right_corner = S.DEL,
        pinch_gesture = S.DEL,
        spread_gesture = S.DEL,
    },
    -- KOReader's gesture menu fails when this key is missing (a fresh KOReader).
    gestures_whole = { custom_multiswipes = {} },
}
