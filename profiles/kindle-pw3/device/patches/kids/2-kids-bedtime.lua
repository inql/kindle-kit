-- Kids setup only: bedtime lock. Between kk_bedtime.from and kk_bedtime.to
-- (settings.reader.lua, "HH:MM", may cross midnight) a full-screen "Good night"
-- page covers everything and eats every gesture. The Parent button asks for
-- the PIN (pad from 2-mode-switch.lua); the PIN unlocks until this bedtime ends.
local Blitbuffer = require("ffi/blitbuffer")
local Button = require("ui/widget/button")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local InputContainer = require("ui/widget/container/inputcontainer")
local TextBoxWidget = require("ui/widget/textboxwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local logger = require("logger")

local Screen = Device.screen
local CHECK_EVERY_S = 30
local TITLE_SIZE, TEXT_SIZE = 40, 24
local GAP = Screen:scaleBySize(40)
local TEXT_WIDTH = math.floor(Screen:getWidth() * 0.8)

local M = { lock = nil, unlocked_until = nil }

local function minutes(hhmm)
    local h, m = tostring(hhmm or ""):match("^(%d%d?):(%d%d)$")
    return h and tonumber(h) * 60 + tonumber(m) or nil
end

local function config()
    local c = G_reader_settings:readSetting("kk_bedtime")
    if type(c) ~= "table" then return nil end
    local from, to = minutes(c.from), minutes(c.to)
    if not from or not to or from == to then return nil end
    return from, to, c.to
end

-- Minutes since midnight; the e2e test replaces this.
function M.now()
    local t = os.date("*t")
    return t.hour * 60 + t.min
end

-- Minutes left until bedtime ends, or nil outside bedtime.
local function bedtime_left(now, from, to)
    if from < to then
        return (now >= from and now < to) and (to - now) or nil
    end
    if now >= from then return 24 * 60 - now + to end
    if now < to then return to - now end
    return nil
end

local Lock = InputContainer:extend{ name = "kk_bedtime", modal = true, covers_fullscreen = true }

function Lock:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    local text = function(s, size, bold)
        return TextBoxWidget:new{ text = s, face = Font:getFace("cfont", size), bold = bold,
            width = TEXT_WIDTH, alignment = "center" }
    end
    self[1] = FrameContainer:new{
        background = Blitbuffer.COLOR_WHITE, bordersize = 0, padding = 0,
        CenterContainer:new{
            dimen = self.dimen,
            VerticalGroup:new{
                text("Good night!", TITLE_SIZE, true),
                VerticalSpan:new{ width = GAP },
                text("Time to sleep. The books are back at " .. self.wake .. ".", TEXT_SIZE),
                VerticalSpan:new{ width = GAP * 2 },
                Button:new{ text = "Parent", callback = function() self:askPin() end },
            },
        },
    }
end

function Lock.askPin(_)
    local pinpad = package.loaded["kk/pinpad"]
    if not pinpad then return end
    pinpad.ask("Enter PIN to unlock", function() M.unlock() end)
end

-- Children (the Parent button) get the gesture first; nothing passes below.
function Lock:handleEvent(event)
    local handled = InputContainer.handleEvent(self, event)
    if event.handler == "onGesture" then return true end
    return handled
end

function M.unlock()
    local from, to = config()
    local left = from and bedtime_left(M.now(), from, to)
    M.unlocked_until = left and (os.time() + left * 60) or nil
    if M.lock then
        UIManager:close(M.lock, "full")
        M.lock = nil
    end
    logger.info("kk-bedtime: unlocked by PIN")
end

function M.check()
    local from, to, wake = config()
    local locked = from ~= nil and bedtime_left(M.now(), from, to) ~= nil
    if locked and M.unlocked_until and os.time() < M.unlocked_until then locked = false end
    if locked and not M.lock then
        M.lock = Lock:new{ wake = wake }
        UIManager:show(M.lock, "full")
        logger.info("kk-bedtime: locked until", wake)
    elseif not locked and M.lock then
        UIManager:close(M.lock, "full")
        M.lock = nil
        logger.info("kk-bedtime: bedtime over")
    end
end

local function tick()
    M.check()
    UIManager:scheduleIn(CHECK_EVERY_S, tick)
end
UIManager:scheduleIn(1, tick)

package.loaded["kk/bedtime"] = M
