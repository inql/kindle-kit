-- News downloader into dev.news (feeds: news_feeds in config/local.lua, written
-- by the profile's install step) and a News tab in ZenOS that opens that folder.
-- dev.news lies outside the library, so the all-books view does not list it.
local dev = ...

return {
    news = { custom_dl_dir = dev.news .. "/" },
    zenos = {
        additional_home_dirs = { dev.news },   -- a home dir for ZenOS (folder lock)
        navbar = {
            show_tabs = { news = true },
            news_action = "folder",
            news_folder = dev.news,
        },
    },
}
