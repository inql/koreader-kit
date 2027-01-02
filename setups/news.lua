-- News downloader into dev.news (feeds: news_feeds in config/local.lua, written
-- by the profile's install step).
local dev = ...

return {
    news = { custom_dl_dir = dev.news .. "/" },
}
