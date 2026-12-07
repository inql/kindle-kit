-- Every KOReader setup: start in the file manager with the home folder locked,
-- one ZenOS, no quickstart, ZenOS night mode from 21:00.
local S = require("kk.settings")

return {
    reader = {
        start_with = "filemanager",
        lock_home_folder = true,
        ignore_hold_corners = true,
        full_refresh_count = 6,
        quickstart_shown_version = 209912310000,
        -- ZenOS's night schedule replaces "Auto warmth and night mode"; disabled here so
        -- ZenOS does not disable it and ask for a restart on first start.
        plugins_disabled = S.replace({ autowarmth = true }),
        -- A second plugin path (or a symlinked KO_HOME) loads ZenOS twice.
        extra_plugin_paths = S.replace({}),
    },
    zenos = {
        features = { night_mode_schedule = true },
        night_mode_schedule = { night_on_h = 21 },
    },
}
