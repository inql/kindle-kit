-- Kindle PW3 values both setups share, on top of the setups in profile.lua.
-- Helpers: S.DEL removes a key, S.replace(t) writes t as it is instead of
-- merging it into what is on the device.
local S = require("kk.settings")

return {
    reader = {
        profiles_autoexec = S.replace({}),
    },
    zenos = {
        -- Frontlight values are on the PW3's 0-24 scale.
        features = { brightness_schedule = true },
        brightness_schedule = { night_h = 21, day_value = 10, night_value = 3, use_mode_values = true },
    },
}
