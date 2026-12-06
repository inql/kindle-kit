-- Write the News downloader feed list from news_feeds in a local.lua.
-- usage: luajit profiles/kindle-pw3/news.lua <repo> <local.lua> <feed_config.lua>
-- Exits 1 (and writes nothing) when local.lua has no news_feeds.
local repo, local_lua, out = arg[1], arg[2], arg[3]
package.path = repo .. "/lib/?.lua;" .. package.path
local S = require("kk.settings")

local ok, l = pcall(dofile, local_lua)
local feeds = ok and type(l) == "table" and l.news_feeds
if type(feeds) ~= "table" or #feeds == 0 then os.exit(1) end
S.save(out, feeds, "-- written by deploy.sh from news_feeds in config/local.lua; edit it there")
