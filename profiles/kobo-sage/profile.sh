# Sourced by deploy.sh and tools/preview.sh. Kobo Sage (firmware 4.38): the
# adult setup on our own home screen and the Ink Away pen plugin, see profile.lua.
# shellcheck shell=sh
. "$REPO/platforms/kobo/platform.sh"
KK_OWN_PLUGINS="kkhome"   # from plugins/ in this repo
KK_PLUGINS="sudokuplus ink-away rakuyomi updatesmanager appstore"   # <name>.koplugin.zip from vendor.lock

kk_install() {
    # The library (device.books in profile.lua). OPDS downloads go to Books; "Change folder"
    # in the download window picks a language folder.
    mkdir -p "$K/Books/English" "$K/Books/Polish" "$K/Books/Other"
    rm -f "$K/$KK_KO_DIR/patches/2-kk-hide-folders.lua"   # older deploys; the Files tile shows all folders

    # Manga chapters in the statistics as "Series - Ch.1", not "Ch.1" for every series.
    # Rakuyomi writes this file at its first start.
    manga="$K/$KK_KO_DIR/rakuyomi/settings.json"
    [ ! -f "$manga" ] || sed -i 's/"chapter_title_format": *"[a-z_]*"/"chapter_title_format": "series_chapter_number"/' "$manga"

    # Older deploys installed kobo.koplugin and its patches. Notes made on its
    # books stay in koreader/docsettings.
    if [ -d "$K/$KK_KO_DIR/plugins/kobo.koplugin" ]; then
        echo "remove kobo.koplugin"
        rm -rf "$K/$KK_KO_DIR/plugins/kobo.koplugin"
    fi
    for p in 2-kobo-virtual-library-startup 2-filemanager-menu-separator 2-readerrolling-position-fix; do
        rm -f "$K/$KK_KO_DIR/patches/$p.lua"
    done
    rm -f "$K/.adds/kk/kobo-patches.sha256"
}
