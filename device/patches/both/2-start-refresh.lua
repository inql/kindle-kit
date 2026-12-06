-- Kindle: KOReader sometimes starts (from the library or after a restart) with
-- an empty white page, only the status bar visible, until a menu is opened and
-- closed. ZenOS builds its home page only while it is the top window; otherwise
-- it waits for the next UIManager.close, which closing a menu provides.
-- After start: repaint everything once (the Kindle UI may still paint over us),
-- then resume the ZenOS home page as soon as it is on top. The "kk-start" log
-- lines in crash.log show the state for debugging.
local UIManager = require("ui/uimanager")
local logger = require("logger")

local FIRST_S, RETRY_S, GIVE_UP_S = 3, 2, 20

local function zen_home()
    local fm = require("apps/filemanager/filemanager").instance
    local plugin = fm and fm.zenos
    if not plugin then return nil end
    local ok, SharedState = pcall(require, "common/shared_state")
    return ok and SharedState.get(plugin, "home") or nil
end

local function window_names()
    local names = {}
    for _, w in ipairs(UIManager._window_stack or {}) do
        local widget = w.widget or {}
        names[#names + 1] = tostring(widget.name or widget.title or widget.text or "?"):sub(1, 30)
    end
    return table.concat(names, " | ")
end

local function check(waited)
    local home = zen_home()
    local menu = home and home.getActiveWidgets and home.getActiveWidgets()[1]
    if not menu then
        logger.info("kk-start: no home page, windows:", window_names())
        return
    end
    local stale = menu._zen_home_needs_repaint or menu._zen_home_needs_rebuild
    local ok, how = true, "fresh"
    if stale then ok, how = home.resumeActive("full") end
    logger.info("kk-start:", waited .. "s", "resume", tostring(ok), tostring(how), "windows:", window_names())
    if not ok and how == "not_top" and waited < GIVE_UP_S then
        UIManager:scheduleIn(RETRY_S, function() check(waited + RETRY_S) end)
    end
end

UIManager:scheduleIn(FIRST_S, function()
    UIManager:setDirty("all", "full")
    check(FIRST_S)
end)
