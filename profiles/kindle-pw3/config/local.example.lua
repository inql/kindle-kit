-- Copy to config/local.lua (ignored by git) and fill in.
return {
    opds_url = "https://calibre.example.org/opds",   -- shown first in ZenOS OPDS
    -- owner_message = "If found, please call: Name, +48 000 000 000",   -- sleep screen, both modes
    -- News downloader feeds (adult, Tools > News downloader > Sync news feeds):
    -- news_feeds = {
    --     { "https://example.org/feed/", limit = 5, download_full_article = false },
    -- },
    -- plugins = { "zenos", "sudokuplus", "storefront" },   -- ./deploy.sh --pick writes this
}
