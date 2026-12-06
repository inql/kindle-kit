-- Settings both setups share. Helpers: S.DEL removes a key, S.replace(t)
-- writes t as it is instead of merging it into what is on the device.
local S = require("kk.settings")

return {
    reader = {
        start_with = "filemanager",
        lock_home_folder = true,
        ignore_hold_corners = true,
        extra_plugin_paths = S.replace({}),   -- else a symlinked KO_HOME loads ZenOS twice
        profiles_autoexec = S.replace({}),
        full_refresh_count = 6,
        quickstart_shown_version = 209912310000,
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
