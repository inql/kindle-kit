-- Kids setup only: reading stars. One star per 15 minutes of reading (time from
-- the statistics DB), five stars and a full-screen big star per finished book.
-- No daily cap, never reset. The total shows as "★ N" in the ZenOS status bar
-- (item "kk_stars"). State lives in settings.reader.lua as kk_stars.
local BookList = require("ui/widget/booklist")
local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local DataStorage = require("datastorage")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local GestureRange = require("ui/gesturerange")
local Geom = require("ui/geometry")
local InputContainer = require("ui/widget/container/inputcontainer")
local Notification = require("ui/widget/notification")
local TextBoxWidget = require("ui/widget/textboxwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")

local Screen = Device.screen
local STAR = "\xE2\x98\x85"   -- ★
local SECONDS_PER_STAR = 15 * 60
local STARS_PER_BOOK = 5
local CHECK_EVERY_S = 60
local TOAST_S = 2
local BIG_STAR_SIZE, TITLE_SIZE, TEXT_SIZE = 220, 40, 28
local GAP = Screen:scaleBySize(30)
local TEXT_WIDTH = math.floor(Screen:getWidth() * 0.8)

local M = { big = nil }

local function state()
    local s = G_reader_settings:readSetting("kk_stars")
    if type(s) ~= "table" then s = {} end
    s.stars = tonumber(s.stars) or 0     -- total earned
    s.secs = tonumber(s.secs) or 0       -- reading seconds not yet turned into a star
    s.seen = tonumber(s.seen) or 0       -- read_seconds() at the last check
    if type(s.books) ~= "table" then s.books = {} end   -- finished book paths
    return s
end

local function save(s)
    G_reader_settings:saveSetting("kk_stars", s)
    G_reader_settings:flush()
end

function M.total() return state().stars end

-- Seconds read in this setup: the statistics DB plus what the open book has
-- not written to it yet. The e2e test replaces this.
function M.read_seconds()
    local total = 0
    local db = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    if (lfs.attributes(db, "size") or 0) > 0 then
        local ok, err = pcall(function()
            local conn = require("lua-ljsqlite3/init").open(db)
            total = tonumber(conn:rowexec("SELECT COALESCE(SUM(duration), 0) FROM page_stat_data")) or 0
            conn:close()
        end)
        if not ok then logger.warn("kk-stars: cannot read stats DB", err) end
    end
    local ReaderUI = package.loaded["apps/reader/readerui"]
    local stats = ReaderUI and ReaderUI.instance and ReaderUI.instance.statistics
    return total + (stats and tonumber(stats.mem_read_time) or 0)
end

local function refresh_bar()
    local register = rawget(_G, "__ZENOS_REGISTER_STATUS_ITEM")
    if register then
        register("kk_stars", function() return nil, STAR .. " " .. M.total() end, { side = "center", label = "Stars" })
    end
end

local function toast(text)
    UIManager:show(Notification:new{ text = text, timeout = TOAST_S })
end

-- Turn new reading time into stars. A smaller DB total (stats deleted, fresh
-- DB) only moves the baseline; stars are never taken away.
function M.check()
    local s = state()
    local now = M.read_seconds()
    if now > s.seen then s.secs = s.secs + now - s.seen end
    s.seen = now
    local earned = math.floor(s.secs / SECONDS_PER_STAR)
    s.secs = s.secs - earned * SECONDS_PER_STAR
    s.stars = s.stars + earned
    save(s)
    if earned > 0 then
        logger.info("kk-stars: +" .. earned, "total", s.stars)
        toast(STAR .. " You earned a star! (" .. s.stars .. " total)")
        refresh_bar()
    end
    return earned
end

-- A white full-screen page: big star, a bold title, then text lines.
local function star_page(title, line, extra)
    local text = function(s, size, bold)
        return TextBoxWidget:new{ text = s, face = Font:getFace("cfont", size), bold = bold,
            width = TEXT_WIDTH, alignment = "center" }
    end
    local group = VerticalGroup:new{
        text(STAR, BIG_STAR_SIZE),
        text(title, TITLE_SIZE, true),
        VerticalSpan:new{ width = GAP },
        text(line, TEXT_SIZE),
    }
    if extra then
        table.insert(group, VerticalSpan:new{ width = GAP * 2 })
        table.insert(group, text(extra, TEXT_SIZE))
    end
    return FrameContainer:new{
        background = Blitbuffer.COLOR_WHITE, bordersize = 0, padding = 0,
        CenterContainer:new{ dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }, group },
    }
end

local BigStar = InputContainer:extend{ name = "kk_big_star", modal = true, covers_fullscreen = true }

function BigStar:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.ges_events.TapClose = { GestureRange:new{ ges = "tap", range = self.dimen } }
    self[1] = star_page("You finished a book!",
        "+" .. STARS_PER_BOOK .. " stars (" .. self.total .. " total)", "Tap to close")
end

function BigStar:onTapClose()
    UIManager:close(self, "full")
    M.big = nil
    return true
end

-- Called when a book gets status "complete". Each book pays once.
function M.finished(path)
    local s = state()
    if not path or s.books[path] then return false end
    s.books[path] = true
    s.stars = s.stars + STARS_PER_BOOK
    save(s)
    logger.info("kk-stars: finished", path, "total", s.stars)
    refresh_bar()
    -- After the end-of-book page, which opens right after the mark.
    UIManager:scheduleIn(1, function()
        if M.big then UIManager:close(M.big) end
        M.big = BigStar:new{ total = s.stars }
        UIManager:show(M.big, "full")
    end)
    return true
end

-- Every way to mark a book finished (end of book, book status, file browser)
-- ends in this call.
local orig_set = BookList.setBookInfoCacheProperty
BookList.setBookInfoCacheProperty = function(file, prop, value, ...)
    local r = orig_set(file, prop, value, ...)
    if prop == "status" and value == "complete" then M.finished(file) end
    return r
end

-- Sleep screen: config/kids.lua sets screensaver_type "readingprogress", for
-- which the core asks the statistics plugin for a widget. Answer with the stars.
function M.sleep_page()
    local n = state().stars
    local page = star_page(n .. (n == 1 and " star" or " stars"), "Good night!")
    page.name = "kk_sleep_stars"
    return page
end
local Screensaver = require("ui/screensaver")
local orig_show = Screensaver.show
Screensaver.show = function(self, ...)
    local stats = self.ui and self.ui.statistics
    if not stats or self.screensaver_type ~= "readingprogress" then return orig_show(self, ...) end
    local own = rawget(stats, "onShowReaderProgress")
    stats.onShowReaderProgress = function() return M.sleep_page() end
    local ok, err = pcall(orig_show, self, ...)
    stats.onShowReaderProgress = own
    if not ok then error(err, 0) end
end

local function tick()
    M.check()
    UIManager:scheduleIn(CHECK_EVERY_S, tick)
end
UIManager:scheduleIn(1, function()
    refresh_bar()   -- ZenOS sets up its status bar after the patches ran
    tick()
end)

package.loaded["kk/stars"] = M
