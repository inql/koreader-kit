# Sourced by deploy.sh for each KOReader folder with the news setup. The feed list
# lives in the profile's config/local.lua (news_feeds); the News downloader saves
# into the profile's device.news folder (custom_dl_dir in setups/news.lua).
# shellcheck shell=sh
news=$(device_dir news)
mkdir -p "$news"
if luajit "$REPO/setups/news/feeds.lua" "$REPO" "${KK_LOCAL:-$PROFILE/config/local.lua}" "$news/feed_config.lua"; then
    echo "news feeds written"
fi
