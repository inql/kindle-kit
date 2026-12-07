local apply = require("apply")

local PROFILE = "profiles/kobo-sage"
require("kk.private").file = "/nonexistent"   -- not the developer's own local.lua
local specs = apply.specs(PROFILE, "adult")

describe("kobo-sage config", function()
    it("turns on Ink Away palm rejection on a fresh KOReader", function()
        local w = apply.wanted({}, specs)
        assert.is_true(w.reader.inkaway_palm_reject)
        assert.equal("navigate", w.reader.inkaway_finger_mode)
    end)

    it("keeps the reader's other settings", function()
        local w = apply.wanted({ reader = { inkaway_stabilizer = 60, inkaway_palm_reject = false } }, specs)
        assert.equal(60, w.reader.inkaway_stabilizer)
        assert.is_true(w.reader.inkaway_palm_reject)
    end)

    it("has the adult ZenOS setup without the kids parts", function()
        local w = apply.wanted({}, specs)
        local qs = w.zenos.quick_settings
        assert.same({ "wifi", "night", "restart", "sleep", "zen_settings", "opds", "cb_sudoku" }, qs.button_order)
        assert.equal(1, #qs.custom_buttons)
        assert.equal("cb_sudoku", qs.custom_buttons[1].id)
        assert.is_nil(w.zenos.features.lockdown_mode)
        assert.is_nil(w.zenos.features.brightness_schedule)   -- Kindle values are on a 0-24 scale
        assert.equal("/mnt/onboard", w.reader.home_dir)
        assert.same({ night_mode = true }, w.gestures.gesture_fm.tap_left_bottom_corner)
        assert.is_nil(w.reader.cre_font)   -- the Kindle-only setups (font, battery, owner) are not used
    end)

    it("applying twice changes nothing more", function()
        local once = apply.wanted({}, specs)
        assert.same(once, apply.wanted(once, specs))
    end)
end)
