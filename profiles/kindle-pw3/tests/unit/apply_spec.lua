local S = require("kk.settings")
local apply = require("apply")

local PROFILE = "profiles/kindle-pw3"
local files = dofile(PROFILE .. "/profile.lua").files
local common = dofile(PROFILE .. "/config/common.lua")
local function load_mode(name)
    local mode = dofile(PROFILE .. "/config/" .. name .. ".lua")
    local dir = PROFILE .. "/tests/fixtures/current/" .. mode.dir
    local current = {
        reader = S.load(dir .. "/settings.reader.lua"),
        gestures = S.load(dir .. "/settings/gestures.lua"),
        zenos = S.load(dir .. "/settings/ZenOS/config.lua"),
    }
    return mode, current
end

describe("config applied to the device snapshot", function()
    for _, name in ipairs({ "adult", "kids" }) do
        it(name .. ": applying twice changes nothing more", function()
            local mode, current = load_mode(name)
            local once = apply.wanted(current, common, mode, files)
            assert.same(once, apply.wanted(once, common, mode, files))
        end)
    end

    it("adult: snapshot already matches the config", function()
        local mode, current = load_mode("adult")
        local w = apply.wanted(current, common, mode, files)
        assert.same({}, S.diff(current.reader, w.reader))
        assert.same({}, S.diff(current.gestures, w.gestures))
        local changed = {}
        for _, path in ipairs(S.diff(current.zenos, w.zenos)) do
            if path ~= "opds.default_url" then changed[#changed + 1] = path end   -- from config/local.lua
        end
        assert.same({}, changed)
    end)

    it("kids: library moves into Books, bedtime and stars are new", function()
        local mode, current = load_mode("kids")
        local w = apply.wanted(current, common, mode, files)
        for kind, t in pairs(w) do
            local want = ({
                reader = { "end_document_auto_mark", "home_dir", "kk_bedtime", "lastdir" },
                zenos = { "status_bar.center_order.1" },
            })[kind] or {}
            assert.same(want, S.diff(current[kind], t), kind)
        end
    end)

    it("kids: the only way out is the PIN gesture", function()
        local mode, current = load_mode("kids")
        local w = apply.wanted(current, common, mode, files)
        for _, sec in ipairs({ "gesture_fm", "gesture_reader" }) do
            local actions = {}
            for _, a in pairs(w.gestures[sec]) do for k in pairs(a) do actions[k] = true end end
            assert.same({ full_refresh = true, ko_mode_adult = true }, actions)
        end
        assert.is_true(w.zenos.features.lockdown_mode)
        assert.is_true(w.reader.plugins_disabled.sudokuplus)
    end)

    it("adult: no corner gesture on top of the book grid", function()
        local mode, current = load_mode("adult")
        local w = apply.wanted(current, common, mode, files)
        assert.is_nil(w.gestures.gesture_fm.two_finger_tap_top_left_corner)
        assert.is_nil(w.gestures.gesture_fm.tap_top_left_corner)
    end)
end)
