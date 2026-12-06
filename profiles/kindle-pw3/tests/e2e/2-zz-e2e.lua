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

-- Reading stars: fake the seconds read (the stats DB part), see 2-kids-stars.lua.
local function stars_steps(done)
    local stars = package.loaded["kk/stars"]
    local secs = 0
    stars.read_seconds = function() return secs end
    stars.check()   -- baseline 0
    local base = stars.total()
    secs = 899; L("stars-at-899", stars.check())
    secs = 900; L("stars-at-900", stars.check(), "toast", tostring(last and last.text))
    secs = 100; L("stars-db-reset", stars.check(), "total", stars.total() - base)
    secs = 1900; L("stars-after-reset", stars.check())
    local item = rawget(_G, "__ZEN_UI_STATUS_ITEMS").kk_stars
    local _, label = item.fetch()
    L("stars-bar", label == "\xE2\x98\x85 " .. stars.total() and "ok" or tostring(label))
    local book = G_reader_settings:readSetting("home_dir") .. "/Kids Book One - Tester.epub"
    local before = stars.total()
    require("ui/widget/booklist").setBookInfoCacheProperty(book, "status", "complete")
    later(2, function()
        shot("big-star")
        L("stars-finished", stars.total() - before, "big", tostring(stars.big ~= nil))
        require("ui/widget/booklist").setBookInfoCacheProperty(book, "status", "complete")
        L("stars-finished-again", stars.total() - before)
        stars.big:onTapClose()
        L("stars-big-closed", tostring(stars.big == nil))
        done()
    end)
end

later(8, function()
    L("storefront-loaded", kids and "kids" or "adult", tostring(fm().storefront ~= nil))
    if kids and n == 1 then
        local stars = package.loaded["kk/stars"]
        local seen = stars.read_seconds()
        stars.read_seconds = function() return seen + 900 end
        stars.check()
        L("stars-run1-total", stars.total())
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
        local seen = {}
        for _, item in ipairs(fc:genItemTableFromPath(G_reader_settings:readSetting("home_dir")) or {}) do
            if item.path and item.path:match("/Books/Kids/?$") then L("adult-sees-kids") end
            for _, name in ipairs({ "Adult Test Book", "Kids Book One", "News Item" }) do
                if item.path and item.path:find(name, 1, true) then seen[name] = true end
            end
        end
        L("library-all-books", tostring(seen["Adult Test Book"] and seen["Kids Book One"] and not seen["News Item"]))
        local news = G_reader_settings:readSetting("home_dir"):gsub("/Books$", "/News")
        fc:changeToPath(news)
        L("news-folder-opens", tostring(fc.path == news))
        require("ui/trapper"):wrap(function()
            local _, res = fm().dictionary:rawSdcv({ "apteka" })
            L("dict-lookup", tostring(res ~= nil and require("rapidjson").encode(res):find("pharmacy") ~= nil))
        end)
        local ex = G_reader_settings:readSetting("exporter") or {}
        L("export-markdown", tostring(fm().exporter ~= nil and ex.markdown ~= nil and ex.markdown.enabled == true))
        -- What the ZenOS "Progress" button sends: the stats screen (or "no data") opens.
        UIManager:broadcastEvent(Event:new("ShowReaderProgress"))
        local top = UIManager._window_stack[#UIManager._window_stack].widget
        L("stats-opens", tostring(top.dates ~= nil or (top.text or ""):find("Reading progress") ~= nil))
        UIManager:close(top)
        -- Reader: the "Library" button at the top left closes the book.
        local ReaderUI = require("apps/reader/readerui")
        ReaderUI:showReader(G_reader_settings:readSetting("home_dir") .. "/Fiction/Adult Test Book - Tester.epub")
        later(4, function()
            local ui = ReaderUI.instance
            L("reader-back-shown", tostring(ui ~= nil and ui.view.view_modules.kk_back ~= nil))
            shot("reader")
            local Geom = require("ui/geometry")
            UIManager:sendEvent(Event:new("Gesture", { ges = "tap", time = require("ui/time").now(),
                pos = Geom:new{ x = Screen:scaleBySize(20), y = Screen:scaleBySize(14), w = 0, h = 0 } }))
            later(3, function()
                L("reader-back-closes", tostring(ReaderUI.instance == nil and fm() ~= nil))
                fm():handleEvent(Event:new("KoModeKids")); L("asked-kids")
            end)
        end)
    else
        shot("kids-again")
        L("kids-home", G_reader_settings:readSetting("home_dir"))
        L("stars-kept", tostring(package.loaded["kk/stars"].total() >= 1))
        stars_steps(function()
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
                local stack = UIManager._window_stack
                L("bedtime-pin-on-top", tostring(stack[#stack].widget ~= bedtime.lock))
                shot("bedtime-pin")
                pin(os.getenv("KK_E2E_PIN"))
                later(1, function()
                    bedtime.check()
                    L("bedtime-after-pin", tostring(locked()))
                    later(1, function() UIManager:quit() end)
                end)
            end)
            end)
        end)
        end)
    end
end)
