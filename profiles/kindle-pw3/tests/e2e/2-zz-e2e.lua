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

-- last: the newest window shown. pad: the newest one with buttons (a PIN pad),
-- so a toast or popup shown after the pad does not hide its buttons from press().
local last, pad
local orig_show = UIManager.show
UIManager.show = function(self, w, ...)
    last = w
    if type(w) == "table" and w.buttons then pad = w end
    return orig_show(self, w, ...)
end
local function shot(name)
    UIManager:forceRePaint()
    Screen:shot(OUT .. "/" .. n .. "-" .. name .. ".png")
    L("shot", name, "dialog", last and tostring(last.title or last.text or last.name) or "none")
end
local function press(text)
    for _, row in ipairs(pad and pad.buttons or {}) do
        for _, b in ipairs(row) do
            if b.text == text then b.callback(); return end
        end
    end
    L("no-button", text)
end
local function pin(p)
    for c in p:gmatch("%d") do press(c) end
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

-- Steps run in order: { wait, fn } waits `wait` seconds after the step before.
-- Add a check as a new step in the flow it belongs to.
local function run(steps, i)
    i = i or 1
    local s = steps[i]
    if s then later(s[1], function() s[2](); run(steps, i + 1) end) end
end
local Geom = require("ui/geometry")
local function tap(x, y)
    UIManager:sendEvent(Event:new("Gesture", { ges = "tap", time = require("ui/time").now(),
        pos = Geom:new{ x = x, y = y, w = 0, h = 0 } }))
end
local function home_dir() return G_reader_settings:readSetting("home_dir") end
local function storefront() L("storefront-loaded", kids and "kids" or "adult", tostring(fm().storefront ~= nil)) end

-- Kids, first start: one star, the exit PIN, then a wrong and the right PIN to adult.
local kids_first = {
    { 8, function()
        storefront()
        local stars = package.loaded["kk/stars"]
        local seen = stars.read_seconds()
        stars.read_seconds = function() return seen + 900 end
        stars.check()
        L("stars-run1-total", stars.total())
        shot("kids-home")
        UIManager:broadcastEvent(Event:new("Exit"))
    end },
    { 1, function() shot("exit-pin"); press("Cancel"); L("exit-cancelled") end },
    { 1, function() fm():handleEvent(Event:new("KoModeAdult")) end },
    { 1, function() pin("0000") end },
    { 0.5, function() shot("wrong-pin"); pin(os.getenv("KK_E2E_PIN")); L("pin-sent") end },
}

-- Adult: library, news, dictionary, export, stats, reader, then back to kids.
local ReaderUI = require("apps/reader/readerui")
local adult = {
    { 8, function() storefront(); shot("adult-home") end },
    { 0, function()
        local seen = {}
        for _, item in ipairs(fm().file_chooser:genItemTableFromPath(home_dir()) or {}) do
            if item.path and item.path:match("/Books/Kids/?$") then L("adult-sees-kids") end
            for _, name in ipairs({ "Adult Test Book", "Kids Book One", "News Item", "Pomoc - Help" }) do
                if item.path and item.path:find(name, 1, true) then seen[name] = true end
            end
        end
        L("library-all-books", tostring(seen["Adult Test Book"] and seen["Kids Book One"] and not seen["News Item"]))
        L("help-in-library", tostring(seen["Pomoc - Help"] == true))
    end },
    { 0, function()
        local fc, news = fm().file_chooser, home_dir():gsub("/Books$", "/News")
        fc:changeToPath(news)
        L("news-folder-opens", tostring(fc.path == news))
    end },
    { 0, function()
        require("ui/trapper"):wrap(function()
            local _, res = fm().dictionary:rawSdcv({ "apteka" })
            L("dict-lookup", tostring(res ~= nil and require("rapidjson").encode(res):find("pharmacy") ~= nil))
        end)
    end },
    { 0, function()
        local ex = G_reader_settings:readSetting("exporter") or {}
        L("export-markdown", tostring(fm().exporter ~= nil and ex.markdown ~= nil and ex.markdown.enabled == true))
    end },
    { 0, function()
        -- What the ZenOS "Progress" button sends: the stats screen (or "no data") opens.
        UIManager:broadcastEvent(Event:new("ShowReaderProgress"))
        local top = UIManager._window_stack[#UIManager._window_stack].widget
        L("stats-opens", tostring(top.dates ~= nil or (top.text or ""):find("Reading progress") ~= nil))
        UIManager:close(top)
    end },
    -- Reader: the "Library" button at the top left closes the book.
    { 0, function() ReaderUI:showReader(home_dir() .. "/Fiction/Adult Test Book - Tester.epub") end },
    { 4, function()
        local ui = ReaderUI.instance
        L("reader-back-shown", tostring(ui ~= nil and ui.view.view_modules.kk_back ~= nil))
        L("reader-font", tostring(ui and ui.font and ui.font.font_face))
        shot("reader")
        tap(Screen:scaleBySize(20), Screen:scaleBySize(14))
    end },
    { 3, function()
        L("reader-back-closes", tostring(ReaderUI.instance == nil and fm() ~= nil))
        fm():handleEvent(Event:new("KoModeKids")); L("asked-kids")
    end },
}

-- Kids again: stars (fake seconds read, see 2-kids-stars.lua), then bedtime.
local stars, bedtime = package.loaded["kk/stars"], package.loaded["kk/bedtime"]
local book, before
local function locked() return bedtime.lock ~= nil end
local kids_again = {
    { 8, function()
        storefront()
        shot("kids-again")
        L("kids-home", home_dir())
        L("stars-kept", tostring(stars.total() >= 1))
    end },
    { 0, function()
        local secs = 0
        stars.read_seconds = function() return secs end
        stars.check()   -- baseline 0
        local base = stars.total()
        secs = 899; L("stars-at-899", stars.check())
        secs = 900; L("stars-at-900", stars.check(), "toast", tostring(last and last.text))
        secs = 100; L("stars-db-reset", stars.check(), "total", stars.total() - base)
        secs = 1900; L("stars-after-reset", stars.check())
        local _, label = rawget(_G, "__ZEN_UI_STATUS_ITEMS").kk_stars.fetch()
        L("stars-bar", label == "\xE2\x98\x85 " .. stars.total() and "ok" or tostring(label))
        book, before = home_dir() .. "/Kids Book One - Tester.epub", stars.total()
        require("ui/widget/booklist").setBookInfoCacheProperty(book, "status", "complete")
    end },
    { 2, function()
        shot("big-star")
        L("stars-finished", stars.total() - before, "big", tostring(stars.big ~= nil))
        require("ui/widget/booklist").setBookInfoCacheProperty(book, "status", "complete")
        L("stars-finished-again", stars.total() - before)
        stars.big:onTapClose()
        L("stars-big-closed", tostring(stars.big == nil))
    end },
    { 0, function()
        local Screensaver = require("ui/screensaver")
        Screensaver:setup()
        Screensaver:show()
        local function has(w, name)   -- the core wraps the page when it adds the owner message
            if type(w) ~= "table" then return false end
            if w.name == name then return true end
            for _, c in ipairs(w) do if has(c, name) then return true end end
            return has(w.widget, name)
        end
        L("sleep-stars", tostring(has(Screensaver.screensaver_widget, "kk_sleep_stars")))
        shot("sleep-stars")
        Screensaver:close_widget(); Screensaver:cleanup()
    end },
    { 1, function() bedtime.now = function() return 21 * 60 + 30 end; bedtime.check() end },
    { 1, function()
        shot("bedtime"); L("bedtime-locked", tostring(locked()))
        tap(math.floor(Screen:getWidth() / 4), math.floor(Screen:getHeight() / 5))   -- first cover; the lock must eat it
    end },
    { 2, function()
        L("bedtime-tap-opened-book", tostring(ReaderUI.instance ~= nil))
        bedtime.lock:askPin()
    end },
    { 1, function()
        local stack = UIManager._window_stack
        L("bedtime-pin-on-top", tostring(stack[#stack].widget ~= bedtime.lock))
        shot("bedtime-pin")
        pin(os.getenv("KK_E2E_PIN"))
    end },
    { 1, function() bedtime.check(); L("bedtime-after-pin", tostring(locked())) end },
    { 1, function() UIManager:quit() end },
}

if kids and n == 1 then run(kids_first) elseif kids then run(kids_again) else run(adult) end
