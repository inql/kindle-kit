local S = require("kk.settings")

-- Private values (homelab URLs) live in config/local.lua, which git ignores.
-- See config/local.example.lua.
local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or "."
local ok, private = pcall(dofile, here .. "/local.lua")
if not ok then private = {} end

return {
    dir = "koreader",
    reader = {
        home_dir = "/mnt/us/documents/Books",
        plugins_disabled = S.replace({ autowarmth = true }),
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
        additional_home_dirs = { "/mnt/us/documents/Kids" },   -- parents see the kids books too
        opds = { default_url = private.opds_url, large_covers = true },
        quick_settings = {
            button_order = { "cb_kids", "wifi", "night", "restart", "sleep", "zen_settings", "opds", "cb_sudoku" },
            show_buttons = { rotate = false, opds = true, zen_settings = true },
            custom_buttons = S.replace({
                { id = "cb_kids", label = "Kids", icon = "book_open", action = { ko_mode_kids = true } },
                { id = "cb_sudoku", label = "Sudoku", icon = "quick_puzzle", action = { sudokuplus_open = true } },
            }),
        },
    },
}
