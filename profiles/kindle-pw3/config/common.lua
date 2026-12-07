-- Settings both setups share. Helpers: S.DEL removes a key, S.replace(t)
-- writes t as it is instead of merging it into what is on the device.
local S = require("kk.settings")

-- Private values live in config/local.lua, which git ignores.
local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or "."
local owner = require("kk.private").load(here).owner_message   -- sleep screen text, e.g. name and phone

return {
    reader = {
        -- Owner text on the sleep screen, near the bottom, both setups (only when set).
        screensaver_show_message = owner and true or nil,
        screensaver_message = owner,
        screensaver_message_vertical_position = owner and 10 or nil,
        start_with = "filemanager",
        lock_home_folder = true,
        ignore_hold_corners = true,
        extra_plugin_paths = S.replace({}),   -- else a symlinked KO_HOME loads ZenOS twice
        profiles_autoexec = S.replace({}),
        full_refresh_count = 6,
        quickstart_shown_version = 209912310000,
        -- Default font for books not opened yet: ships with KOReader (Bookerly-like,
        -- full Polish). Books already opened keep their own font.
        cre_font = "Readerly R",
        -- Battery warning while reading (built-in device status alarm).
        device_status_battery_alarm = true,
        device_status_battery_threshold = 15,
        -- Battery saver: sleep after 10 idle minutes, Wi-Fi off when idle.
        auto_suspend_timeout_seconds = 600,
        auto_disable_wifi = true,
    },
    zenos = {
        features = { night_mode_schedule = true, brightness_schedule = true },
        night_mode_schedule = { night_on_h = 21 },
        brightness_schedule = { night_h = 21, day_value = 10, night_value = 3, use_mode_values = true },
    },
}
