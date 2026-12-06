-- e2e check, installed only into the desktop test KOReader: are ZenOS and Ink Away
-- loaded, with the settings the deploy wrote? Logs, takes a screenshot, then quits.
local Screen = require("device").screen
local UIManager = require("ui/uimanager")

local OUT = os.getenv("KK_E2E_OUT")
local log = io.open(OUT .. "/log.txt", "a")
local function L(...) log:write(table.concat({ ... }, " "), "\n"); log:flush() end

UIManager:scheduleIn(6, function()
    local PL = require("pluginloader")
    L("inkaway-loaded", tostring(PL:getPluginInstance("ink-away") ~= nil))
    L("zenos-loaded", tostring(PL:getPluginInstance("zenos") ~= nil))
    L("kobo-loaded", tostring(PL:getPluginInstance("kobo") ~= nil))
    L("palm", tostring(G_reader_settings:readSetting("inkaway_palm_reject")))
    L("finger", tostring(G_reader_settings:readSetting("inkaway_finger_mode")))
    local FileChooser = require("ui/widget/filechooser")
    for _, d in ipairs({ "My Notebooks", "Exported Annotations", "Exported Notebooks", "fonts", "Aso, Haro" }) do
        L("show-dir", d, tostring(FileChooser:show_dir(d)))
    end
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/home.png")
    UIManager:quit()
end)
