-- Point settings at the test root instead of /mnt/us and turn off desktop-only noise.
-- usage: luajit profiles/kindle-pw3/tests/e2e/prepare.lua <root>
package.path = "lib/?.lua;" .. package.path
local S = require("kk.settings")
local root = arg[1]

local function fix(v)
    if type(v) == "string" then return (v:gsub("^/mnt/us", root)) end
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = fix(x) end
    return out
end

for _, dir in ipairs({ "koreader", "koreader-kids" }) do
    for _, f in ipairs({ "settings.reader.lua", "settings/ZenOS/config.lua" }) do
        local path = root .. "/" .. dir .. "/" .. f
        local t, header = S.load(path)
        t = fix(t)
        if f == "settings.reader.lua" then
            t.color_rendering = false
            t.kk_stars = nil   -- the snapshot holds real progress; the star checks start at zero
        end
        S.save(path, t, header)
    end
end
