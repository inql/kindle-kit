local plugins = require("plugins")

local catalog = {
    { id = "core", zip = "core.zip", required = true, owner = "pinned", modes = { "a", "b" } },
    { id = "game", zip = "game.zip", default = true, owner = "pinned", modes = { "a" },
      config = { a = function(m) m.games = true end } },
    { id = "store", zip = "store.zip", owner = "device", modes = { "a" } },
}
local zips = { ["core.zip"] = true, ["game.zip"] = true, ["store.zip"] = true }

describe("plugin catalog", function()
    it("a good catalog has no errors", function()
        assert.same({}, plugins.validate(catalog, zips, { "a", "b" }))
    end)

    it("finds unknown zip, bad mode, unknown owner", function()
        local bad = {
            { id = "x", zip = "nope.zip", owner = "pinned", modes = { "a" } },
            { id = "y", zip = "core.zip", owner = "pinned", modes = { "c" } },
            { id = "z", zip = "core.zip", owner = "someone", modes = { "a" } },
        }
        assert.same({ "x: zip not in vendor.lock: nope.zip", "y: unknown mode: c", "z: unknown owner: someone" },
            plugins.validate(bad, zips, { "a", "b" }))
    end)
end)

describe("picking", function()
    it("no saved choice: required + defaults", function()
        assert.same({ core = true, game = true }, plugins.resolve(catalog, nil))
    end)

    it("a saved choice wins over defaults, required stays", function()
        assert.same({ core = true, store = true }, plugins.resolve(catalog, { "store" }))
    end)

    it("--with and --without go on top", function()
        assert.same({ core = true, store = true }, plugins.resolve(catalog, nil, { "store" }, { "game" }))
    end)

    it("refuses unknown and required plugins", function()
        assert.has_error(function() plugins.resolve(catalog, nil, { "nope" }) end, "unknown plugin: nope")
        assert.has_error(function() plugins.resolve(catalog, nil, nil, { "core" }) end, "core is required")
    end)
end)

describe("per setup", function()
    it("disables what is not picked or not made for the setup", function()
        local picked = plugins.resolve(catalog, nil)
        assert.same({ store = true }, plugins.disabled(catalog, picked, "a"))
        assert.same({ game = true, store = true }, plugins.disabled(catalog, picked, "b"))
    end)

    it("applies a plugin's config only when picked", function()
        assert.is_true(plugins.configure(catalog, { game = true }, "a", {}).games)
        assert.is_nil(plugins.configure(catalog, {}, "a", {}).games)
        assert.is_nil(plugins.configure(catalog, { game = true }, "b", {}).games)
    end)
end)

describe("saving the choice in local.lua", function()
    it("adds a plugins line and keeps the rest", function()
        local src = '-- note\nreturn {\n    opds_url = "x",   -- keep me\n}\n'
        local out = plugins.with_plugins_line(src, { "core", "store" })
        assert.equal('-- note\nreturn {\n    plugins = { "core", "store" },   -- ./deploy.sh --pick\n'
            .. '    opds_url = "x",   -- keep me\n}\n', out)
        local again = plugins.with_plugins_line(out, { "core", "game" })
        assert.equal((out:gsub('"store"', '"game"')), again)
    end)

    it("creates the file when there is none", function()
        local compile = loadstring or load   -- CI busted runs Lua 5.1
        assert.same({ "core" }, compile(plugins.with_plugins_line(nil, { "core" }))().plugins)
    end)
end)
