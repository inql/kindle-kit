-- Kobo Sage values, on top of the setups in profile.lua (base, adult, pen).
-- ZenOS values not listed stay at the ZenOS 4.4.1 default.
local S = require("kk.settings")

local BLACK = { 0, 0, 0 }

return {
    reader = {
        -- kobo.koplugin: the Kobo's own books (.kobo/kepub) as a "Kobo Library" folder.
        -- The plugin uses no defaults once this table exists, so list every key.
        -- Sync values follow its Komga/Calibre-Web guide: 1 prompt, 2 silent, 3 never.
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
