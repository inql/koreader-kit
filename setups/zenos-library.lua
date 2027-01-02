-- ZenOS for the grown-up reader: private.opds_url shown first in OPDS, a few
-- Controls buttons, and a News tab when the profile has dev.news.
-- dev.news lies outside the library, so the all-books view does not list it.
-- The tab shows once the profile's config puts "news" into navbar.tab_order.
local dev, private = ...

return {
    zenos = {
        opds = { default_url = private.opds_url, large_covers = true },
        quick_settings = {
            show_buttons = { rotate = false, opds = true, zen_settings = true },
        },
        additional_home_dirs = dev.news and { dev.news },   -- a home dir for ZenOS (folder lock)
        navbar = dev.news and {
            show_tabs = { news = true },
            news_action = "folder",
            news_folder = dev.news,
        },
    },
}
