# Sourced by deploy.sh and tools/preview.sh. Kobo Sage (firmware 4.38): the
# adult ZenOS setup and the Ink Away pen plugin, see profile.lua.
# shellcheck shell=sh
. "$REPO/platforms/kobo/platform.sh"
KK_PLUGINS="zenos sudokuplus ink-away"   # <name>.koplugin.zip from vendor.lock

kk_install() {
    mkdir -p "$K/$KK_KO_DIR/patches"
    cp "$PROFILE"/device/patches/*.lua "$K/$KK_KO_DIR/patches/"
    mkdir -p "$K/Books"   # OPDS downloads (download_dir in config/adult.lua)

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
