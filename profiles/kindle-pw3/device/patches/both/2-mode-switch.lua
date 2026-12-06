-- Adult/kids mode switch for a Kindle with two KOReader setups.
-- The launchers in documents/ point KO_HOME at a symlink. Switching writes the
-- wanted mode to a file and restarts KOReader; 9-mode-switch-exit.lua re-points
-- the symlink after KOReader has saved its settings, so nothing is written into
-- the wrong setup. Kids -> adult and Exit in kids mode ask for a PIN on a
-- shuffled number pad. The PIN lives in <adult setup>/kids-pin.txt.
local ButtonDialog = require("ui/widget/buttondialog")
local DataStorage = require("datastorage")
local DeviceListener = require("device/devicelistener")
local Dispatcher = require("dispatcher")
local Event = require("ui/event")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local lfs = require("libs/libkoreader-lfs")

local ROOT = os.getenv("KO_MODE_ROOT") or "/mnt/us"
local LINK = os.getenv("KO_MODE_LINK") or "/var/tmp/ko-active"
local NEXT_FILE = LINK .. ".next"
local PIN_FILE = ROOT .. "/koreader/kids-pin.txt"
local KIDS_MARKER = DataStorage:getDataDir() .. "/.kids-mode"
local LABELS = { adult = "Adult", kids = "Kids" }

local function is_kids()
    return lfs.attributes(KIDS_MARKER, "mode") == "file"
end

local function read_pin()
    local f = io.open(PIN_FILE, "r")
    if not f then return nil end
    local pin = (f:read("*l") or ""):match("^%s*(%d+)%s*$")
    f:close()
    return pin
end

local function ask_pin(title, on_success)
    local pin = read_pin()
    if not pin then
        UIManager:show(InfoMessage:new{ text = "No PIN set (kids-pin.txt is missing).", timeout = 3 })
        return
    end
    local digits = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }
    math.randomseed(os.time() + math.floor(os.clock() * 1000))
    for i = #digits, 2, -1 do
        local j = math.random(i)
        digits[i], digits[j] = digits[j], digits[i]
    end
    local entered, dialog = ""
    local function dots()
        local s = {}
        for i = 1, #pin do s[i] = i <= #entered and "●" or "○" end
        return table.concat(s, "  ")
    end
    local function refresh()
        local display = dialog.buttontable:getButtonById("display")
        display:setText(dots(), display.width)
        UIManager:setDirty(dialog, "ui")
    end
    local function digit(d)
        return { text = d, callback = function()
            if #entered < #pin then
                entered = entered .. d
                refresh()
            end
            if #entered == #pin then
                if entered == pin then
                    UIManager:close(dialog)
                    on_success()
                else
                    entered = ""
                    refresh()
                    UIManager:show(InfoMessage:new{ text = "Wrong PIN", timeout = 1.5, modal = true })
                end
            end
        end }
    end
    -- modal: UIManager puts a non-modal window under modal ones, so without it
    -- the pad would open hidden behind the bedtime lock.
    dialog = ButtonDialog:new{
        modal = true,
        title = title,
        title_align = "center",
        width_factor = 0.7,
        buttons = {
            { { text = dots(), id = "display", callback = function() end } },
            { digit(digits[1]), digit(digits[2]), digit(digits[3]) },
            { digit(digits[4]), digit(digits[5]), digit(digits[6]) },
            { digit(digits[7]), digit(digits[8]), digit(digits[9]) },
            { { text = "⌫", callback = function()
                    entered = entered:sub(1, -2)
                    refresh()
                end },
              digit(digits[10]),
              { text = "Cancel", callback = function() UIManager:close(dialog) end } },
        },
    }
    UIManager:show(dialog)
end

local function switch_to(mode)
    if os.getenv("KO_HOME") ~= LINK then
        UIManager:show(InfoMessage:new{
            text = "Open KOReader from 'Books' or 'Kids Books' in the Kindle library to switch modes.",
        })
        return
    end
    local f = io.open(NEXT_FILE, "w")
    if not f then
        UIManager:show(InfoMessage:new{ text = "Could not switch mode.", timeout = 3 })
        return
    end
    f:write(mode)
    f:close()
    UIManager:show(InfoMessage:new{ text = "Switching to " .. LABELS[mode] .. " mode…" })
    UIManager:forceRePaint()
    UIManager:scheduleIn(0.5, function()
        UIManager:broadcastEvent(Event:new("Restart"))
    end)
end

Dispatcher:registerAction("ko_mode_kids", {
    category = "none", event = "KoModeKids", title = "Switch to Kids mode", general = true,
})
Dispatcher:registerAction("ko_mode_adult", {
    category = "none", event = "KoModeAdult", title = "Switch to Adult mode", general = true,
})

for _, path in ipairs({ "apps/filemanager/filemanager", "apps/reader/readerui" }) do
    local UI = require(path)
    UI.onKoModeKids = function()
        if not is_kids() then switch_to("kids") end
        return true
    end
    UI.onKoModeAdult = function()
        if is_kids() then
            ask_pin("Enter PIN for Adult mode", function() switch_to("adult") end)
        end
        return true
    end
end

-- Exit (ZenOS Controls, navbar, KOReader menu) all end in DeviceListener:onExit.
local orig_onExit = DeviceListener.onExit
DeviceListener.onExit = function(self, callback)
    if is_kids() then
        ask_pin("Enter PIN to exit", function() orig_onExit(self, callback) end)
        return true
    end
    return orig_onExit(self, callback)
end

-- Other patches (2-kids-bedtime.lua) reuse the PIN pad.
package.loaded["kk/pinpad"] = { ask = ask_pin }
