local S = require("kk.settings")

describe("settings.merge", function()
    it("merges maps key by key and keeps other keys", function()
        local out = S.merge({ a = 1, m = { x = 1, y = 2 } }, { m = { y = 3 } })
        assert.same({ a = 1, m = { x = 1, y = 3 } }, out)
    end)

    it("overwrites arrays instead of merging them", function()
        local out = S.merge({ order = { "a", "b", "c" } }, { order = { "z" } })
        assert.same({ order = { "z" } }, out)
    end)

    it("removes keys marked DEL", function()
        assert.same({ a = 1 }, S.merge({ a = 1, b = 2 }, { b = S.DEL, c = S.DEL }))
    end)

    it("drops DEL inside a table the target does not have yet", function()
        assert.same({ g = { x = 1 } }, S.merge({}, { g = { x = 1, y = S.DEL } }))
    end)

    it("puts replace() tables in whole", function()
        local out = S.merge({ g = { old = true, keep = 1 } }, { g = S.replace({ new = true }) })
        assert.same({ g = { new = true } }, out)
    end)

    it("does not change its inputs", function()
        local target, spec = { m = { x = 1 } }, { m = { x = 2 } }
        S.merge(target, spec)
        assert.same({ m = { x = 1 } }, target)
        assert.same({ m = { x = 2 } }, spec)
    end)

    it("is idempotent", function()
        local spec = { m = { y = 3 }, b = S.DEL, order = { "z" } }
        local once = S.merge({ a = 1, b = 2, m = { x = 1 } }, spec)
        assert.same(once, S.merge(once, spec))
    end)
end)

describe("settings.serialize", function()
    it("round-trips through load", function()
        local t = { b = true, a = "x\"y", n = 1.5, list = { "p", "q" }, m = { k = {} } }
        local path = os.tmpname()
        S.save(path, t, "-- header")
        local back, header = S.load(path)
        os.remove(path)
        assert.same(t, back)
        assert.equal("-- header", header)
    end)

    it("is stable: sorted keys, numbers first", function()
        assert.equal('{\n    [1] = "a",\n    ["z"] = 1,\n}', S.serialize({ "a", z = 1 }))
    end)
end)

describe("settings.diff", function()
    it("lists changed paths", function()
        assert.same({ "m.y", "z" }, S.diff({ m = { x = 1, y = 2 } }, { m = { x = 1, y = 3 }, z = 1 }))
    end)
end)

describe("settings.load", function()
    it("does not give the file access to globals", function()
        local path = os.tmpname()
        local f = io.open(path, "w")
        f:write("return { ok = (os == nil) }")
        f:close()
        local t = S.load(path)
        os.remove(path)
        assert.is_true(t.ok)
    end)
end)
