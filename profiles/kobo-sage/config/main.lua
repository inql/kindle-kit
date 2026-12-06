-- KOReader on the Kobo Sage: the Kindle's adult ZenOS setup (profiles/kindle-pw3,
-- config/common.lua + adult.lua) without the kids parts, plus Ink Away for the pen.
-- The ZenOS values below are the ones that differ on the Kindle from a fresh ZenOS
-- 4.4.1 (diffed on desktop KOReader, 2026-12-06); the rest stays ZenOS default.
local S = require("kk.settings")

-- Private values (homelab URLs) live in config/local.lua, which git ignores.
local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or "."
local ok, private = pcall(dofile, here .. "/local.lua")
if not ok then private = {} end

local BLACK = { 0, 0, 0 }

return {
    dir = ".adds/koreader",
    reader = {
        home_dir = "/mnt/onboard",   -- Kobo keeps books in the storage root
        start_with = "filemanager",
        lock_home_folder = true,
        ignore_hold_corners = true,
        full_refresh_count = 6,
        quickstart_shown_version = 209912310000,
        -- As on the Kindle: ZenOS disables "Auto warmth and night mode" on first start
        -- (its night schedule replaces it) and asks for a restart; and a second plugin
        -- path made ZenOS warn that it was found more than once.
        plugins_disabled = S.replace({ autowarmth = true }),
        extra_plugin_paths = S.replace({}),
        -- Ink Away: palm rejection is off by default on Kobo; on, a resting hand does not draw.
        inkaway_palm_reject = true,
        -- With palm rejection on, a finger scrolls and turns pages ("nothing": a finger does nothing).
        inkaway_finger_mode = "navigate",
        -- kobo.koplugin: the Kobo's own books (synced from Komga/Calibre-Web into
        -- .kobo/kepub) as a "Kobo Library" folder. Once this table exists the plugin
        -- no longer falls back to its defaults, so it lists them all (v0.4.1 main.lua);
        -- only the sync values follow its Komga/Calibre-Web guide. 1 prompt, 2 silent, 3 never.
        kobo_plugin = {
            enable_virtual_library = true,
            sync_reading_state = true,
            enable_auto_sync = true,
            enable_sync_from_kobo = true,
            enable_sync_to_kobo = true,
            sync_from_kobo_newer = 2,
            sync_from_kobo_older = 3,
            sync_to_kobo_newer = 2,
            sync_to_kobo_older = 3,
            paired_devices = {},
            enable_bluetooth_auto_resume = false,
            enable_auto_detection_polling = false,
            disable_auto_detection_after_connect = true,
            enable_auto_connect_polling = false,
            disable_auto_connect_after_connect = true,
            dismiss_widgets_on_button = true,
            show_device_ready_notifications = true,
            enable_drm_decryption = false,
            drm_cache_dir = "/tmp/kobo.koplugin.cache",
            virtual_library_cover_path = "",
        },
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
        -- Not the Kindle's brightness schedule: its values (10/3) are on the PW3's
        -- 0-24 light scale, the Kobo's is 0-100.
        features = { night_mode_schedule = true },
        night_mode_schedule = { night_on_h = 21 },
        browser_hide_up_folder = { lock_home_folder = "on" },
        group_view = { display_mode = { collections = "mosaic_image", history = "mosaic_image" } },
        navbar = { filled_background_color = BLACK, filled_background_opacity = 100, outlined_color = BLACK },
        opds = { default_url = private.opds_url, large_covers = true },
        quick_settings = {
            button_order = S.replace({ "wifi", "night", "restart", "sleep", "zen_settings", "opds", "cb_sudoku" }),
            show_buttons = { rotate = false, opds = true, zen_settings = true },
            custom_buttons = S.replace({
                { id = "cb_sudoku", label = "Sudoku", icon = "quick_puzzle", action = { sudokuplus_open = true } },
            }),
        },
        -- The Kindle went through ZenOS's first-run tour already; skip it here too.
        _meta = { quickstart_completed = true, quickstart_menu_tour_pending = false,
                  quickstart_reader_tour_pending = false, quickstart_shown_for_version = "4.4.1" },
    },
}
