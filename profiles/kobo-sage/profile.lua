-- What tools/apply.lua merges for this profile: per KOReader folder, the setups
-- (setups/<name>.lua) in order, then config/common.lua and config/<name>.lua.
return {
    device = {   -- paths on the Kobo, for the setups
        books = "/mnt/onboard",   -- Kobo keeps books in the storage root
    },
    setups = {
        { name = "adult", dir = ".adds/koreader", use = { "base", "adult", "pen" } },
    },
}
