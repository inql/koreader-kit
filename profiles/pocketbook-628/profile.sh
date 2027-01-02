# Sourced by deploy.sh and tools/preview.sh. PocketBook Touch Lux 5 (PB628):
# the adult setup on our own home screen, see profile.lua.
# shellcheck shell=sh
. "$REPO/platforms/pocketbook/platform.sh"
KK_OWN_PLUGINS="kkhome"   # from plugins/ in this repo
KK_PLUGINS=""

kk_install() {
    mkdir -p "$K/$KK_KO_DIR/patches"
    cp "$PROFILE"/device/patches/*.lua "$K/$KK_KO_DIR/patches/"
    mkdir -p "$K/Books"   # OPDS downloads (download_dir in config/adult.lua)
}
