-- Adult setup only: a "‹ Library" button at the top left while reading. A tap
-- closes the book and opens the library (KOReader's Home action). Before this
-- the only way back was the Library tab in the top menu.
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local ReaderUI = require("apps/reader/readerui")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")

local Screen = Device.screen
local LABEL = "\xE2\x80\xB9 Library"   -- ‹ Library
local FONT_SIZE = 18
local MARGIN = Screen:scaleBySize(6)

local orig_init = ReaderUI.init
function ReaderUI:init(...)
    orig_init(self, ...)
    if not Device:isTouchDevice() then return end
    local frame = FrameContainer:new{
        background = Blitbuffer.COLOR_WHITE,
        bordersize = Size.border.button,
        radius = Size.radius.button,
        padding = Size.padding.button,
        padding_left = Size.padding.large, padding_right = Size.padding.large,
        TextWidget:new{ text = LABEL, face = Font:getFace("cfont", FONT_SIZE) },
    }
    local size = frame:getSize()
    self.view:registerViewModule("kk_back", {
        paintTo = function(_, bb, x, y) frame:paintTo(bb, x + MARGIN, y + MARGIN) end,
    })
    self:registerTouchZones({ {
        id = "kk_back",
        ges = "tap",
        screen_zone = {
            ratio_x = 0, ratio_y = 0,
            ratio_w = (size.w + 2 * MARGIN) / Screen:getWidth(),
            ratio_h = (size.h + 2 * MARGIN) / Screen:getHeight(),
        },
        overrides = { "readermenu_tap", "readermenu_ext_tap", "tap_forward", "tap_backward",
            "tap_top_left_corner", "readerfooter_tap", "readerhighlight_tap" },
        handler = function()
            UIManager:nextTick(function() self:onHome() end)
            return true
        end,
    } })
end
