# Sourced by deploy.sh and tools/preview.sh. PocketBook Touch Lux 5 (PB628):
# the adult ZenOS setup, see profile.lua.
# shellcheck shell=sh
. "$REPO/platforms/pocketbook/platform.sh"
KK_PLUGINS="zenos"   # <name>.koplugin.zip from vendor.lock

kk_install() {
    mkdir -p "$K/$KK_KO_DIR/patches"
    cp "$PROFILE"/device/patches/*.lua "$K/$KK_KO_DIR/patches/"
    mkdir -p "$K/Books"   # OPDS downloads (download_dir in config/adult.lua)
}
