local S = require("kk.settings")

-- Private values (the OPDS URL) live in config/local.lua, which git ignores.
local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or "."
local private = require("kk.private").load(here)

return {
    dir = "koreader",
    reader = {
        home_dir = "/mnt/us/documents/Books",
        full_refresh_count = -1,   -- chosen on the device: full refresh every chapter
        plugins_disabled = S.replace({ autowarmth = true }),
        -- Highlights export (built-in exporter): Markdown into koreader/clipboard.
        -- Not in documents/, or the files would show up as books in the Library.
        exporter = { markdown = { enabled = true } },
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
    news = { custom_dl_dir = "/mnt/us/documents/News/" },   -- feeds: news_feeds in local.lua
    zenos = {
        -- News: outside Books, so the all-books Library view does not list it.
        -- A home dir for ZenOS (folder lock), opened by the News tab.
        additional_home_dirs = { "/mnt/us/documents/News" },
        night_mode_schedule = { night_on_h = 23 },   -- chosen on the device (kids: 21)
        browser_flat_view = { enabled = true },   -- Library lists all books from all folders
        navbar = {
            show_tabs = { news = true },
            news_action = "folder",
            news_folder = "/mnt/us/documents/News",
            tab_order = { "books", "authors", "series", "home", "news", "continue", "favorites" },
        },
        opds = { default_url = private.opds_url, large_covers = true },
        quick_settings = {
            button_order = { "cb_kids", "wifi", "night", "restart", "sleep", "stats_progress", "zen_settings", "opds" },   -- plugins.lua adds cb_sudoku
            show_buttons = { rotate = false, opds = true, zen_settings = true, stats_progress = true, cb_sudoku = S.DEL },   -- plugins.lua
            custom_buttons = S.replace({
                { id = "cb_kids", label = "Kids", icon = "book_open", action = { ko_mode_kids = true } },
            }),
        },
    },
}
