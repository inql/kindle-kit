-- e2e scenario, installed only into test roots. Runs once per KOReader start.
local DataStorage = require("datastorage")
local Event = require("ui/event")
local Screen = require("device").screen
local UIManager = require("ui/uimanager")
local lfs = require("libs/libkoreader-lfs")

local OUT = os.getenv("KK_E2E_OUT")
local kids = lfs.attributes(DataStorage:getDataDir() .. "/.kids-mode", "mode") == "file"

local f = io.open(OUT .. "/runs")
local n = f and tonumber(f:read("*l")) or 0
if f then f:close() end
n = n + 1
f = io.open(OUT .. "/runs", "w"); f:write(n); f:close()

local log = io.open(OUT .. "/log.txt", "a")
local function L(...) log:write(table.concat({ ... }, " "), "\n"); log:flush() end
L("run", n, "mode", kids and "kids" or "adult")

local last
local orig_show = UIManager.show
UIManager.show = function(self, w, ...) last = w; return orig_show(self, w, ...) end
local function shot(name)
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/" .. n .. "-" .. name .. ".png")
    L("shot", name, "dialog", last and tostring(last.title or last.text) or "none")
end
local function press(text)
    for _, row in ipairs(last and last.buttons or {}) do
        for _, b in ipairs(row) do
            if b.text == text then b.callback(); return end
        end
    end
    L("no-button", text)
end
local function pin(p)
    local d = last
    for c in p:gmatch("%d") do last = d; press(c) end
end
local function fm() return require("apps/filemanager/filemanager").instance end
local function later(s, fn) UIManager:scheduleIn(s, fn) end

if n > 3 then later(1, function() UIManager:quit() end) return end

-- Bedtime depends on the clock; keep it daytime unless a step says otherwise.
if package.loaded["kk/bedtime"] then package.loaded["kk/bedtime"].now = function() return 12 * 60 end end

-- Adult: leave the ZenOS home page on top but not redrawn (the white start
-- screen: a window was on top while it built). 2-start-refresh must fix it.
if not kids then
    later(2.5, function()
        local stack = UIManager._window_stack
        while #stack > 0 and stack[#stack].widget.name ~= "home" do
            L("dropped", tostring(table.remove(stack).widget.text or "?"):sub(1, 20))
        end
        local home = require("common/shared_state").get(fm().zenos, "home")
        local menu = home and home.getActiveWidgets()[1]
        if menu then menu._zen_home_needs_repaint = true; L("home-stale") end
    end)
end

later(8, function()
    if kids and n == 1 then
        shot("kids-home")
        UIManager:broadcastEvent(Event:new("Exit"))
        later(1, function()
            shot("exit-pin"); press("Cancel"); L("exit-cancelled")
            later(1, function()
                fm():handleEvent(Event:new("KoModeAdult"))
                later(1, function()
                    local d = last
                    pin("0000")
                    later(0.5, function()
                        shot("wrong-pin"); last = d; pin(os.getenv("KK_E2E_PIN")); L("pin-sent")
                    end)
                end)
            end)
        end)
    elseif not kids then
        shot("adult-home")
        local fc = fm().file_chooser
        for _, item in ipairs(fc:genItemTableFromPath(G_reader_settings:readSetting("home_dir")) or {}) do
            if item.path and item.path:match("/Books/Kids/?$") then L("adult-sees-kids") end
        end
        fm():handleEvent(Event:new("KoModeKids")); L("asked-kids")
    else
        shot("kids-again")
        L("kids-home", G_reader_settings:readSetting("home_dir"))
        local bedtime = package.loaded["kk/bedtime"]
        local function locked() return bedtime.lock ~= nil end
        bedtime.now = function() return 21 * 60 + 30 end
        bedtime.check()
        later(1, function()
            shot("bedtime"); L("bedtime-locked", tostring(locked()))
            -- Tap where the first book cover is; the lock must eat it.
            local Geom = require("ui/geometry")
            UIManager:sendEvent(Event:new("Gesture", { ges = "tap", time = require("ui/time").now(),
                pos = Geom:new{ x = math.floor(Screen:getWidth() / 4), y = math.floor(Screen:getHeight() / 5), w = 0, h = 0 } }))
            later(2, function()
            L("bedtime-tap-opened-book", tostring(require("apps/reader/readerui").instance ~= nil))
            bedtime.lock:askPin()
            later(1, function()
                pin(os.getenv("KK_E2E_PIN"))
                later(1, function()
                    bedtime.check()
                    L("bedtime-after-pin", tostring(locked()))
                    later(1, function() UIManager:quit() end)
                end)
            end)
            end)
        end)
    end
end)
