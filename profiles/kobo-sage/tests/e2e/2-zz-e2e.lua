-- e2e check, installed only into the desktop test KOReader: is Ink Away loaded,
-- with the settings the deploy wrote? Logs, then quits.
local UIManager = require("ui/uimanager")

local log = io.open(os.getenv("KK_E2E_OUT") .. "/log.txt", "a")
local function L(...) log:write(table.concat({ ... }, " "), "\n"); log:flush() end

UIManager:scheduleIn(3, function()
    L("inkaway-loaded", tostring(require("pluginloader"):getPluginInstance("ink-away") ~= nil))
    L("palm", tostring(G_reader_settings:readSetting("inkaway_palm_reject")))
    L("finger", tostring(G_reader_settings:readSetting("inkaway_finger_mode")))
    UIManager:quit()
end)
