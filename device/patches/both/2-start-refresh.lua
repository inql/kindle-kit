-- Kindle: when KOReader starts from the library, the Kindle UI is still
-- shutting down (blanket unmaps its screensaver in the same second) and can
-- paint over KOReader's first screen, leaving it empty until a menu is opened.
-- Repaint everything once with a full refresh after the framework is gone.
local UIManager = require("ui/uimanager")

local DELAY_S = 3

UIManager:scheduleIn(DELAY_S, function()
    UIManager:setDirty("all", "full")
end)
