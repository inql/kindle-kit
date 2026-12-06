local S = require("kk.settings")
local apply = require("apply")

local PROFILE = "profiles/kindle-pw3"
require("kk.private").file = PROFILE .. "/tests/fixtures/private.lua"   -- not the developer's own
local files = dofile(PROFILE .. "/profile.lua").files
local common = dofile(PROFILE .. "/config/common.lua")
local plugins = require("plugins")
local catalog = dofile(PROFILE .. "/plugins.lua")
local function load_mode(name, picked)
    local mode = apply.load_mode(PROFILE, name, catalog, picked or plugins.resolve(catalog, nil))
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

    it("adult: snapshot matches the config except News tab and battery settings", function()
        local mode, current = load_mode("adult")
        local w = apply.wanted(current, common, mode, files)
        assert.same({ "auto_disable_wifi", "auto_suspend_timeout_seconds", "device_status_battery_alarm",
            "device_status_battery_threshold", "exporter.markdown.enabled" }, S.diff(current.reader, w.reader))
        assert.same({}, S.diff(current.gestures, w.gestures))
        assert.same({ "additional_home_dirs.1", "browser_flat_view.enabled", "navbar.news_action", "navbar.news_folder", "navbar.show_tabs.news",
            "navbar.tab_order.5", "navbar.tab_order.6", "navbar.tab_order.7", "quick_settings.button_order.6",
            "quick_settings.button_order.7", "quick_settings.button_order.8", "quick_settings.button_order.9",
            "quick_settings.show_buttons.stats_progress" }, S.diff(current.zenos, w.zenos))
    end)

    it("kids: library moves into Books, bedtime and stars are new, Storefront off", function()
        local mode, current = load_mode("kids")
        local w = apply.wanted(current, common, mode, files)
        for kind, t in pairs(w) do
            local want = ({
                reader = { "auto_disable_wifi", "device_status_battery_alarm", "device_status_battery_threshold",
                    "end_document_auto_mark", "home_dir", "kk_bedtime", "lastdir", "plugins_disabled.newsdownloader", "plugins_disabled.storefront" },
                zenos = { "status_bar.center_order.1" },
            })[kind] or {}
            assert.same(want, S.diff(current[kind] or {}, t), kind)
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

describe("kindle-pw3 plugin catalog", function()
    local function has_sudoku_button(mode)
        return table.concat(mode.zenos.quick_settings.button_order, ","):find("cb_sudoku") ~= nil
    end

    it("is valid against vendor.lock", function()
        local zips = apply.lock_zips(PROFILE .. "/vendor.lock")
        assert.same({}, plugins.validate(catalog, zips, dofile(PROFILE .. "/profile.lua").setups))
    end)

    it("defaults: ZenOS, Sudoku+ and Storefront in adult; only ZenOS in kids", function()
        local adult = load_mode("adult")
        assert.same({ autowarmth = true }, adult.reader.plugins_disabled)
        assert.same({ autowarmth = true, newsdownloader = true, sudokuplus = true, storefront = true }, load_mode("kids").reader.plugins_disabled)
        assert.is_true(has_sudoku_button(adult))
    end)

    it("without Sudoku+: disabled in both setups, no Controls button", function()
        local picked = plugins.resolve(catalog, nil, nil, { "sudokuplus" })
        local adult = load_mode("adult", picked)
        assert.is_true(adult.reader.plugins_disabled.sudokuplus)
        assert.is_false(has_sudoku_button(adult))
        for _, b in ipairs(adult.zenos.quick_settings.custom_buttons) do assert.not_equal("cb_sudoku", b.id) end
        assert.is_true(load_mode("kids", picked).reader.plugins_disabled.sudokuplus)
    end)

    it("Storefront picked is still off in kids", function()
        local picked = plugins.resolve(catalog, { "storefront" })
        assert.is_true(load_mode("kids", picked).reader.plugins_disabled.storefront)
        assert.is_nil(load_mode("adult", picked).reader.plugins_disabled.storefront)
    end)
end)
