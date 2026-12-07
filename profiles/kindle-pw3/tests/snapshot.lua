-- Refresh the device snapshot (tests/fixtures/current) from a Kindle backup,
-- best right after a deploy. Copies only the 6 files the unit spec reads, puts
-- the placeholder OPDS URL back and points lastfile/lastdir at test books.
-- Writes nothing when any other URL is left.
-- usage: luajit profiles/kindle-pw3/tests/snapshot.lua ~/kindle-backups/<date>.tgz
package.path = "lib/?.lua;" .. package.path
local S = require("kk.settings")
local backup = assert(arg[1], "usage: luajit profiles/kindle-pw3/tests/snapshot.lua <backup.tgz>")
local FX = "profiles/kindle-pw3/tests/fixtures"
local placeholder = dofile(FX .. "/private.lua").opds_url
local books = { koreader = "/mnt/us/documents/Books", ["koreader-kids"] = "/mnt/us/documents/Books/Kids" }
local last = { koreader = "/Fiction/Adult Test Book - Tester.epub", ["koreader-kids"] = "/Kids Book One - Tester.epub" }

local files = {}
for dir in pairs(books) do
    for _, f in ipairs({ "settings.reader.lua", "settings/gestures.lua", "settings/ZenOS/config.lua" }) do
        files[#files + 1] = { dir = dir, path = dir .. "/" .. f }
    end
end

local tmp = os.tmpname(); os.remove(tmp)
local function sh(cmd) local r = os.execute(cmd); assert(r == 0 or r == true, cmd) end
sh(("mkdir -p %q"):format(tmp))
local names = {}
for _, f in ipairs(files) do names[#names + 1] = ("%q"):format(f.path) end
sh(("tar -xzf %q -C %q %s"):format(backup, tmp, table.concat(names, " ")))

local out = {}
for _, f in ipairs(files) do
    local t, header = S.load(tmp .. "/" .. f.path)
    if t.opds and t.opds.default_url and t.opds.default_url ~= "" then t.opds.default_url = placeholder end
    if t.lastfile then t.lastfile = books[f.dir] .. last[f.dir] end
    if t.lastdir then t.lastdir = books[f.dir] end
    S.save(tmp .. "/" .. f.path, t, header)
    local text = io.open(tmp .. "/" .. f.path):read("*a")
    for url in text:gmatch("https?://[^\"]*") do
        if url ~= placeholder then error(f.path .. ": URL left in the snapshot, nothing written", 0) end
    end
    out[f.path] = text
end
for path, text in pairs(out) do
    local fh = assert(io.open(FX .. "/current/" .. path, "w")); fh:write(text); fh:close()
end
sh(("rm -rf %q"):format(tmp))
print("snapshot refreshed from " .. backup .. "; check git diff before committing")
