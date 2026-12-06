-- Runs right before KOReader exits, after settings are saved: re-point the
-- KO_HOME symlink if 2-mode-switch.lua asked for another mode.
local ROOT = os.getenv("KO_MODE_ROOT") or "/mnt/us"
local LINK = os.getenv("KO_MODE_LINK") or "/var/tmp/ko-active"
local DIRS = { adult = ROOT .. "/koreader", kids = ROOT .. "/koreader-kids" }

local f = io.open(LINK .. ".next", "r")
if not f then return end
local mode = (f:read("*l") or ""):match("^%s*(%a+)%s*$")
f:close()
os.remove(LINK .. ".next")
if DIRS[mode] then
    os.execute(string.format("rm -f '%s' && ln -s '%s' '%s'", LINK, DIRS[mode], LINK))
end
