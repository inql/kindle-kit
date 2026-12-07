-- Point settings at a test root instead of the device root and turn off
-- desktop-only noise. Used by tools/preview.sh and the kindle-pw3 e2e.
-- usage: luajit tools/preview_prepare.lua <root> <device root> <KOReader folder>...
--   luajit tools/preview_prepare.lua .cache/preview/root /mnt/us koreader koreader-kids
package.path = "lib/?.lua;" .. package.path
local S = require("kk.settings")
local root, devroot = arg[1], arg[2]
local prefix = "^" .. devroot:gsub("%p", "%%%0")

local function fix(v)
    if type(v) == "string" then return (v:gsub(prefix, root)) end
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = fix(x) end
    return out
end

for i = 3, #arg do
    for _, f in ipairs({ "settings.reader.lua", "settings/ZenOS/config.lua" }) do
        local path = root .. "/" .. arg[i] .. "/" .. f
        local fh = io.open(path)
        if fh then
            fh:close()
            local t, header = S.load(path)
            t = fix(t)
            if f == "settings.reader.lua" then
                t.color_rendering = false
                t.kk_stars = nil   -- the snapshot holds real progress; the star checks start at zero
            end
            S.save(path, t, header)
        end
    end
end
