-- The grown-up reader: library at dev.books, frontlight and night mode gestures,
-- OPDS (private.opds_url, shown first), a few Controls buttons.
local S = require("kk.settings")
local dev, private = ...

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
    zenos = {
        opds = { default_url = private.opds_url, large_covers = true },
        quick_settings = {
            show_buttons = { rotate = false, opds = true, zen_settings = true },
        },
    },
}
