-- Apply a profile's config/*.lua to a device root (the USB mount, or a test copy).
-- usage: luajit tools/apply.lua <profile dir> <root> [--check]
--   --check  change nothing; list what would change; exit 1 if anything would.
local here = (arg and arg[0] or ""):match("^(.*)/tools/[^/]*$") or "."
package.path = here .. "/lib/?.lua;" .. here .. "/tools/?.lua;" .. here .. "/?.lua;" .. package.path
local S = require("kk.settings")
local plugins = require("plugins")

local M = {}

-- Specs to apply to one file kind, in order (common first).
local function specs_for(kind, common, mode)
    local out = {}
    if common[kind] then out[#out + 1] = common[kind] end
    if kind == "gestures" then
        if mode.gestures then
            out[#out + 1] = { gesture_fm = mode.gestures, gesture_reader = mode.gestures }
        end
        if mode.gestures_whole then out[#out + 1] = mode.gestures_whole end
    elseif mode[kind] then
        out[#out + 1] = mode[kind]
    end
    return out
end

-- Pure: given the current tables, return the wanted ones for each kind in files.
function M.wanted(current, common, mode, files)
    local result = {}
    for kind in pairs(files) do
        local t = current[kind] or {}
        for _, spec in ipairs(specs_for(kind, common, mode)) do t = S.merge(t, spec) end
        result[kind] = t
    end
    return result
end

-- config/<name>.lua with the picked plugins applied (profiles with plugins.lua):
-- their config changes, and every other catalog plugin in plugins_disabled.
function M.load_mode(profile, name, catalog, picked)
    local mode = dofile(profile .. "/config/" .. name .. ".lua")
    if not catalog then return mode end
    plugins.configure(catalog, picked, name, mode)
    mode.reader = mode.reader or {}
    local off = S.copy(mode.reader.plugins_disabled or {})
    for id in pairs(plugins.disabled(catalog, picked, name)) do off[id] = true end
    mode.reader.plugins_disabled = S.replace(off)
    return mode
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
    local common = dofile(profile .. "/config/common.lua")
    local catalog, picked = plugins.load_catalog(profile), nil
    if catalog then
        local errs = plugins.validate(catalog, M.lock_zips(profile .. "/vendor.lock"), p.setups)
        if #errs > 0 then error("plugins.lua: " .. table.concat(errs, "; "), 0) end
        picked = plugins.current(profile, catalog)
    end
    local changed = 0
    for _, name in ipairs(p.setups) do
        local mode = M.load_mode(profile, name, catalog, picked)
        local dir = root .. "/" .. mode.dir
        local current, headers = {}, {}
        for kind, f in pairs(p.files) do
            current[kind], headers[kind] = S.load(dir .. "/" .. f.path)
        end
        local wanted = M.wanted(current, common, mode, p.files)
        for kind, f in pairs(p.files) do
            local paths = S.diff(current[kind] or {}, wanted[kind])
            if #paths > 0 then
                changed = changed + 1
                print(string.format("%s/%s: %d change(s)", mode.dir, f.path, #paths))
                for i = 1, math.min(#paths, 30) do print("  " .. paths[i]) end
                if not check then
                    os.execute("mkdir -p '" .. (dir .. "/" .. f.path):match("^(.*)/") .. "'")
                    S.save(dir .. "/" .. f.path, wanted[kind], headers[kind] or f.header)
                end
            end
        end
        if mode.marker then   -- an empty file that must exist in the setup's dir
            local marker = dir .. "/" .. mode.marker
            local fh = io.open(marker, "r")
            if fh then fh:close() else
                changed = changed + 1
                print(mode.dir .. "/" .. mode.marker .. ": missing")
                if not check then assert(io.open(marker, "w")):close() end
            end
        end
    end
    return changed
end

if arg and arg[0] and arg[0]:match("apply%.lua$") then
    local profile, root, check = arg[1], arg[2], arg[3] == "--check"
    if not root then
        io.stderr:write("usage: luajit tools/apply.lua <profile dir> <root> [--check]\n")
        os.exit(2)
    end
    local n = M.run(profile, root, check)
    print(n == 0 and "up to date" or (check and "would change " or "changed ") .. n .. " file(s)")
    os.exit((check and n > 0) and 1 or 0)
end

return M
