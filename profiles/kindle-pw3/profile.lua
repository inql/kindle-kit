-- What tools/apply.lua merges for this profile: the setups (config/<name>.lua)
-- and the settings files each setup has under its dir on the device.
return {
    setups = { "adult", "kids" },
    files = {
        reader = { path = "settings.reader.lua", header = "-- we can read Lua syntax here!" },
        gestures = { path = "settings/gestures.lua", header = "-- we can read Lua syntax here!" },
        zenos = { path = "settings/ZenOS/config.lua", header = "-- ./settings/ZenOS/config.lua" },
        news = { path = "settings/news_settings.lua", header = "-- we can read Lua syntax here!" },
    },
}
