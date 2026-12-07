-- The locked kids reader: ZenOS lockdown, books tab only, big covers, no way
-- out but the PIN gesture, bedtime lock and reading stars (the kids patches).
-- The library is dev.books/Kids, inside the adult one, so parents see it.
local S = require("kk.settings")
local dev = ...

local only_books = {}
for _, tab in ipairs({ "archive", "folder", "kindle", "manga", "news", "continue", "history", "favorites",
        "collections", "authors", "series", "languages", "home", "stats", "exit", "page_left", "page_right",
        "menu", "calibre_search", "search", "tags", "to_be_read" }) do
    only_books[tab] = false
end
only_books.books = true

local kids_gestures = S.replace({
    short_diagonal_swipe = { full_refresh = true },
    two_finger_swipe_north = { ko_mode_adult = true },   -- opens the PIN pad
})

return {
    reader = {
        home_dir = dev.books .. "/Kids",
        lastdir = dev.books .. "/Kids",
        screensaver_type = "readingprogress",   -- 2-kids-stars.lua shows the stars there
        kk_bedtime = { from = "21:00", to = "07:00" },   -- 2-kids-bedtime.lua; the PIN unlocks
        default_highlight_action = "nothing",
        end_document_auto_mark = true,   -- the last page marks the book finished: big star (2-kids-stars.lua)
        night_full_refresh_count = 6,
        plugins_disabled = S.replace({ autowarmth = true, newsdownloader = true }),   -- plus plugins.lua: all not made for kids
        show_hidden = false,
        show_unsupported = false,
        tap_to_follow_links = false,
    },
    gestures_whole = { gesture_fm = kids_gestures, gesture_reader = kids_gestures },
    zenos = {
        features = {
            lockdown_mode = true, navbar = false, history = false, favorites = false,
            collections = false, app_launcher = false, search = false,
        },
        lockdown = {
            disable_context_menu = true, disable_bottom_menu_swipe = true, disable_word_selection = true,
            disable_hold_search = true, require_hold_in_qs = true, disable_settings_panel = true,
            magnify_ui = true,
        },
        navbar = { default_tab = "books", show_tabs = only_books, tab_order = { "books" } },
        quick_settings = {
            button_order = { "sleep" },   -- no Night: a kid could invert the screen by accident
            show_buttons = { wifi = false, restart = false, rotate = false, night = false },
        },
        status_bar = { left_order = { "time" }, center_order = S.replace({ "kk_stars" }), right_order = { "battery" } },
    },
}
