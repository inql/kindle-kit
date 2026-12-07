-- Kindle PW3 adult values, on top of the setups in profile.lua and common.lua.
local S = require("kk.settings")

return {
    reader = {
        full_refresh_count = -1,   -- chosen on the device: full refresh every chapter
    },
    zenos = {
        night_mode_schedule = { night_on_h = 23 },   -- chosen on the device (kids: 21)
        browser_flat_view = { enabled = true },   -- Library lists all books from all folders
        navbar = {
            tab_order = { "books", "authors", "series", "home", "news", "continue", "favorites" },
        },
        quick_settings = {
            button_order = { "cb_kids", "wifi", "night", "restart", "sleep", "stats_progress", "zen_settings", "opds" },   -- plugins.lua adds cb_sudoku
            show_buttons = { stats_progress = true, cb_sudoku = S.DEL },   -- plugins.lua
            custom_buttons = S.replace({
                { id = "cb_kids", label = "Kids", icon = "book_open", action = { ko_mode_kids = true } },
            }),
        },
    },
}
