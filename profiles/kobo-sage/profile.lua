-- What tools/apply.lua merges for this profile: one KOReader setup.
return {
    setups = { "main" },
    files = {
        reader = { path = "settings.reader.lua", header = "-- we can read Lua syntax here!" },
        gestures = { path = "settings/gestures.lua", header = "-- we can read Lua syntax here!" },
        zenos = { path = "settings/ZenOS/config.lua", header = "-- ./settings/ZenOS/config.lua" },
    },
}
