local apply = require("apply")

local PROFILE = "profiles/kobo-sage"
local files = dofile(PROFILE .. "/profile.lua").files
local common = dofile(PROFILE .. "/config/common.lua")
local main = dofile(PROFILE .. "/config/main.lua")

describe("kobo-sage config", function()
    it("turns on Ink Away palm rejection on a fresh KOReader", function()
        local w = apply.wanted({}, common, main, files)
        assert.is_true(w.reader.inkaway_palm_reject)
        assert.equal("navigate", w.reader.inkaway_finger_mode)
    end)

    it("keeps the reader's other settings", function()
        local w = apply.wanted({ reader = { inkaway_stabilizer = 60, inkaway_palm_reject = false } }, common, main, files)
        assert.equal(60, w.reader.inkaway_stabilizer)
        assert.is_true(w.reader.inkaway_palm_reject)
    end)

    it("applying twice changes nothing more", function()
        local once = apply.wanted({}, common, main, files)
        assert.same(once, apply.wanted(once, common, main, files))
    end)
end)
