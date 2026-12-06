-- Apply config/*.lua to a Kindle root (the USB mount, or a test copy).
-- usage: luajit tools/apply.lua <root> [--check]
--   --check  change nothing; list what would change; exit 1 if anything would.
local here = (arg and arg[0] or ""):match("^(.*)/tools/[^/]*$") or "."
package.path = here .. "/device/koreader/?.lua;" .. here .. "/?.lua;" .. package.path
local S = require("kk.settings")

local M = {}

local FILES = {
    reader = { path = "settings.reader.lua", header = "-- we can read Lua syntax here!" },
    gestures = { path = "settings/gestures.lua", header = "-- we can read Lua syntax here!" },
    zenos = { path = "settings/ZenOS/config.lua", header = "-- ./settings/ZenOS/config.lua" },
}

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

-- Pure: given the current tables, return the wanted ones.
function M.wanted(current, common, mode)
    local result = {}
    for kind in pairs(FILES) do
        local t = current[kind] or {}
        for _, spec in ipairs(specs_for(kind, common, mode)) do t = S.merge(t, spec) end
        result[kind] = t
    end
    return result
end

function M.run(root, modes, check)
    local common = dofile(here .. "/config/common.lua")
    local changed = 0
    for _, name in ipairs(modes) do
        local mode = dofile(here .. "/config/" .. name .. ".lua")
        local dir = root .. "/" .. mode.dir
        local current, headers = {}, {}
        for kind, f in pairs(FILES) do
            current[kind], headers[kind] = S.load(dir .. "/" .. f.path)
        end
        local wanted = M.wanted(current, common, mode)
        for kind, f in pairs(FILES) do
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
        if mode.marker then
            local marker = dir .. "/.kids-mode"
            local fh = io.open(marker, "r")
            if fh then fh:close() else
                changed = changed + 1
                print(mode.dir .. "/.kids-mode: missing")
                if not check then assert(io.open(marker, "w")):close() end
            end
        end
    end
    return changed
end

if arg and arg[0] and arg[0]:match("apply%.lua$") then
    local root, check = arg[1], arg[2] == "--check"
    if not root then
        io.stderr:write("usage: luajit tools/apply.lua <root> [--check]\n")
        os.exit(2)
    end
    local n = M.run(root, { "adult", "kids" }, check)
    print(n == 0 and "up to date" or (check and "would change " or "changed ") .. n .. " file(s)")
    os.exit((check and n > 0) and 1 or 0)
end

return M
