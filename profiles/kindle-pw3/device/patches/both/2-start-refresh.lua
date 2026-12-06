-- Kindle: KOReader sometimes starts with an empty white page (only the status
-- bar visible) until a menu is opened and closed. Two causes:
-- 1. On the first start after USB, the Kindle UI is still shutting down and
--    paints over KOReader. Watch its processes for 30 s and repaint everything
--    1 s after one of them exits. On a restart they are already gone.
-- 2. ZenOS builds its home page only while it is the top window; otherwise it
--    waits for the next UIManager.close. Resume it once it is on top.
-- The "kk-start" log lines in crash.log show what happened.
local UIManager = require("ui/uimanager")
local logger = require("logger")
local lfs = require("libs/libkoreader-lfs")

local FIRST_S, RETRY_S, GIVE_UP_S = 3, 2, 20
local WATCH_S = 30
local KINDLE_UI = { "^KPPMainApp", "^cvm$", "^blanket$", "^awesome$", "^mesquite", "^pillow" }

local function kindle_ui_processes()
    local found = {}
    if lfs.attributes("/proc", "mode") ~= "directory" then return found end
    for pid in lfs.dir("/proc") do
        if pid:match("^%d+$") then
            local f = io.open("/proc/" .. pid .. "/comm")
            local name = f and f:read("*l")
            if f then f:close() end
            for _, pattern in ipairs(KINDLE_UI) do
                if name and name:match(pattern) then found[pid] = name end
            end
        end
    end
    return found
end

local function watch_kindle_ui(prev, waited)
    local now = kindle_ui_processes()
    local gone = {}
    for pid, name in pairs(prev) do
        if not now[pid] then gone[#gone + 1] = name end
    end
    if #gone > 0 then
        logger.info("kk-start:", waited .. "s", "Kindle UI exited:", table.concat(gone, " "), "- repaint")
        UIManager:scheduleIn(1, function() UIManager:setDirty("all", "full") end)
    end
    if next(now) ~= nil and waited < WATCH_S then
        UIManager:scheduleIn(1, function() watch_kindle_ui(now, waited + 1) end)
    end
end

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

local running = kindle_ui_processes()
local names = {}
for _, name in pairs(running) do names[#names + 1] = name end
logger.info("kk-start: Kindle UI running:", #names > 0 and table.concat(names, " ") or "none")
watch_kindle_ui(running, 0)

UIManager:scheduleIn(FIRST_S, function()
    UIManager:setDirty("all", "full")
    check(FIRST_S)
end)
