-- Statistics: when settings say the stats DB exists (statistics.convert_to_db)
-- but the file is missing or empty (a setup copied without its DB), the plugin
-- opens it anyway, shows "Cannot open database" and fails to migrate the empty
-- file ("no such table: page_stat"). Clear the flag and the empty files so the
-- plugin creates a fresh DB itself.
local DataStorage = require("datastorage")
local lfs = require("libs/libkoreader-lfs")
local LuaSettings = require("luasettings")
local logger = require("logger")

-- Runs early, before KOReader loads its settings, so edit the file directly.
local settings = LuaSettings:open(DataStorage:getDataDir() .. "/settings.reader.lua")
local db = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
local stats = settings:readSetting("statistics")

if type(stats) == "table" and stats.convert_to_db and (lfs.attributes(db, "size") or 0) == 0 then
    logger.info("kk-statistics: no stats DB, letting the plugin create one")
    os.remove(db)
    for file in lfs.dir(DataStorage:getSettingsDir()) do
        local path = DataStorage:getSettingsDir() .. "/" .. file
        if file:match("^statistics%.sqlite3%.bkp%.") and lfs.attributes(path, "size") == 0 then os.remove(path) end
    end
    stats.convert_to_db = nil
    settings:saveSetting("statistics", stats)
    settings:flush()
end
