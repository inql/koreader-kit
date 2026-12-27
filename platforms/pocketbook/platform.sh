# Sourced by a profile.sh: a PocketBook with its own Linux software (not Android).
# Install steps follow the KOReader wiki, "Installation on PocketBook devices":
# unzip applications/ and system/ over the storage root. KOReader then shows
# under Apps. The profile's vendor.lock pins koreader-pocketbook.zip.
# deploy.sh sets $REPO, $PROFILE and $K (device root, /mnt/ext1 on the device).
# shellcheck shell=sh
KK_LABEL=                             # USB disk label, not known yet: set KK_ROOT
KK_KO_DIR=applications/koreader       # KOReader folder on the device; plugins go in its plugins/
KK_DEVROOT=/mnt/ext1                  # where the USB disk is mounted on the device
KK_REQUIRE_DIR=system                 # a PocketBook has it before KOReader is installed
KK_BACKUP_SUBDIR=pocketbook-backups   # ~/pocketbook-backups unless KK_BACKUP_DIR is set
KK_STAMPS=applications/koreader/.kk   # hashes of installed archives (stamp in deploy.sh)

kk_platform_preflight() { :; }

# The two folders a deploy writes into (plus the empty Books/). Relative to $K.
kk_backup_files() {
    (cd "$K" && for d in applications system; do [ ! -d "$d" ] || find "$d" -type f; done)
}

kk_platform_install() {
    # Unzip over the old copy, so settings and books' notes stay.
    ko="$REPO/.cache/koreader-pocketbook.zip"
    if ! stamp_ok koreader "$ko"; then
        echo "install KOReader"
        unzip -q -o "$ko" 'applications/*' 'system/*' -d "$K"
        stamp koreader "$ko"
    fi
}
