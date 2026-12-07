-- Apply a profile's setups to a device root (the USB mount, or a test copy).
-- usage: luajit tools/apply.lua <profile dir> <root> [--check]
--        luajit tools/apply.lua <profile dir> --dirs
--   --check  change nothing; list what would change; exit 1 if anything would.
--   --dirs   print the KOReader folder of each setup, relative to the root.
-- Per KOReader folder (profile.lua setups), the specs merged in order:
-- setups/<use>.lua, then the profile's config/common.lua and config/<name>.lua.
local here = (arg and arg[0] or ""):match("^(.*)/tools/[^/]*$") or "."
package.path = here .. "/lib/?.lua;" .. here .. "/tools/?.lua;" .. here .. "/?.lua;" .. package.path
local S = require("kk.settings")
local plugins = require("plugins")

local M = {}

-- KOReader settings files a spec can change, relative to a setup's folder.
M.FILES = {
    reader = { path = "settings.reader.lua", header = "-- we can read Lua syntax here!" },
    gestures = { path = "settings/gestures.lua", header = "-- we can read Lua syntax here!" },
    zenos = { path = "settings/ZenOS/config.lua", header = "-- ./settings/ZenOS/config.lua" },
    news = { path = "settings/news_settings.lua", header = "-- we can read Lua syntax here!" },
}

-- Specs to apply to one file kind, in order.
local function specs_for(kind, specs)
    local out = {}
    for _, spec in ipairs(specs) do
        if kind == "gestures" then
            if spec.gestures then
                out[#out + 1] = { gesture_fm = spec.gestures, gesture_reader = spec.gestures }
            end
            if spec.gestures_whole then out[#out + 1] = spec.gestures_whole end
        elseif spec[kind] then
            out[#out + 1] = spec[kind]
        end
    end
    return out
end

-- Pure: given the current tables, return the wanted one for each file kind.
function M.wanted(current, specs)
    local result = {}
    for kind in pairs(M.FILES) do
        local t = current[kind] or {}
        for _, spec in ipairs(specs_for(kind, specs)) do t = S.merge(t, spec) end
        result[kind] = t
    end
    return result
end

-- The entry for one setup in profile.lua.
function M.setup(p, name)
    for _, s in ipairs(p.setups) do
        if s.name == name then return s end
    end
    error("no setup " .. tostring(name), 0)
end

local function exists(path)
    local f = io.open(path)
    if f then f:close() end
    return f ~= nil
end

-- A spec file, called with the profile's device paths and private values.
local function load_spec(path, dev, private)
    return assert(loadfile(path))(dev, private)
end

-- The specs for one setup, in merge order. With a catalog (profiles with
-- plugins.lua) the picked plugins change config/<name>.lua's table, and every
-- other catalog plugin goes into plugins_disabled.
function M.specs(profile, name, catalog, picked)
    local p = dofile(profile .. "/profile.lua")
    local setup = M.setup(p, name)
    local dev, private = p.device or {}, require("kk.private").load(profile .. "/config")
    local specs = {}
    for _, use in ipairs(setup.use) do
        specs[#specs + 1] = load_spec(here .. "/setups/" .. use .. ".lua", dev, private)
    end
    local common = profile .. "/config/common.lua"
    if exists(common) then specs[#specs + 1] = load_spec(common, dev, private) end
    local own = profile .. "/config/" .. name .. ".lua"
    specs[#specs + 1] = exists(own) and load_spec(own, dev, private) or {}
    if not catalog then return specs end
    plugins.configure(catalog, picked, name, specs[#specs])
    local t = {}
    for _, spec in ipairs(specs) do
        local off = spec.reader and spec.reader.plugins_disabled
        if off then t = S.merge(t, { plugins_disabled = off }) end
    end
    local off = S.copy(t.plugins_disabled or {})
    for id in pairs(plugins.disabled(catalog, picked, name)) do off[id] = true end
    specs[#specs + 1] = { reader = { plugins_disabled = S.replace(off) } }
    return specs
end

-- Zip names in a vendor.lock, as a set.
function M.lock_zips(path)
    local out = {}
    for line in io.lines(path) do
        local name = line:match("^([^#%s]+)")
        if name then out[name] = true end
    end
    return out
end

function M.run(profile, root, check)
    local p = dofile(profile .. "/profile.lua")
    local names = {}
    for i, setup in ipairs(p.setups) do names[i] = setup.name end
    local catalog, picked = plugins.load_catalog(profile), nil
    if catalog then
        local errs = plugins.validate(catalog, M.lock_zips(profile .. "/vendor.lock"), names)
        if #errs > 0 then error("plugins.lua: " .. table.concat(errs, "; "), 0) end
        picked = plugins.current(profile, catalog)
    end
    local changed = 0
    for _, setup in ipairs(p.setups) do
        local dir = root .. "/" .. setup.dir
        local current, headers = {}, {}
        for kind, f in pairs(M.FILES) do
            current[kind], headers[kind] = S.load(dir .. "/" .. f.path)
        end
        local wanted = M.wanted(current, M.specs(profile, setup.name, catalog, picked))
        for kind, f in pairs(M.FILES) do
            local paths = S.diff(current[kind] or {}, wanted[kind])
            if #paths > 0 then
                changed = changed + 1
                print(string.format("%s/%s: %d change(s)", setup.dir, f.path, #paths))
                for i = 1, math.min(#paths, 30) do print("  " .. paths[i]) end
                if not check then
                    os.execute("mkdir -p '" .. (dir .. "/" .. f.path):match("^(.*)/") .. "'")
                    S.save(dir .. "/" .. f.path, wanted[kind], headers[kind] or f.header)
                end
            end
        end
        if setup.marker then   -- an empty file that must exist in the setup's dir
            local marker = dir .. "/" .. setup.marker
            if not exists(marker) then
                changed = changed + 1
                print(setup.dir .. "/" .. setup.marker .. ": missing")
                if not check then assert(io.open(marker, "w")):close() end
            end
        end
    end
    return changed
end

if arg and arg[0] and arg[0]:match("apply%.lua$") then
    local profile, root, check = arg[1], arg[2], arg[3] == "--check"
    if profile and root == "--dirs" then
        for _, setup in ipairs(dofile(profile .. "/profile.lua").setups) do print(setup.dir) end
        os.exit(0)
    end
    if not root then
        io.stderr:write("usage: luajit tools/apply.lua <profile dir> <root> [--check] | --dirs\n")
        os.exit(2)
    end
    local n = M.run(profile, root, check)
    print(n == 0 and "up to date" or (check and "would change " or "changed ") .. n .. " file(s)")
    os.exit((check and n > 0) and 1 or 0)
end

return M
