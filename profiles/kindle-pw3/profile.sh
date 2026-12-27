# Sourced by deploy.sh and tools/preview.sh. Jailbroken Kindle Paperwhite 3:
# adult and kids KOReader setups on ZenOS (profile.lua), switched with a PIN.
# deploy.sh sets $REPO, $PROFILE and $K (device root).
# shellcheck shell=sh
. "$REPO/platforms/kindle/platform.sh"
# Plugins: plugins.lua (catalog and picker, see tools/plugins.lua).

kk_preflight() {
    [ -s "$K/koreader/kids-pin.txt" ] || { echo "Missing koreader/kids-pin.txt. Put the PIN digits in it first." >&2; exit 1; }
}

# Files to back up, relative to $K.
kk_backup_files() {
    (cd "$K" && find koreader koreader-kids documents -maxdepth 3 \
        \( -name '*.lua' -o -name '*.sh' -o -name '*.txt' -o -name .kids-mode \) \
        -not -path '*/plugins/*' -not -name '*.sdr')
}

kk_install() {
    # Mode switch and statistics fix, in both KOReader folders.
    for d in koreader koreader-kids; do
        mkdir -p "$K/$d/patches"
        cp "$PROFILE"/device/patches/*.lua "$K/$d/patches/"
    done
    mkdir -p "$K/koreader/kk"
    cp "$REPO"/lib/kk/*.lua "$K/koreader/kk/"
    cp "$PROFILE"/device/documents/*.sh "$K/documents/"

    # The kids library lives inside the adult one (Books/Kids), so the adult home
    # shows it. Move it once from the old place, documents/Kids.
    if [ -d "$K/documents/Kids" ] && [ ! -e "$K/documents/Books/Kids" ]; then
        mkdir -p "$K/documents/Books"
        mv "$K/documents/Kids" "$K/documents/Books/Kids"
        echo "moved documents/Kids to documents/Books/Kids"
    elif [ -d "$K/documents/Kids" ]; then
        echo "WARNING: both documents/Kids and documents/Books/Kids exist. Move the books by hand." >&2
    fi
    # Help card (adult library), rewritten on every deploy.
    mkdir -p "$K/documents/Books"
    cp "$PROFILE"/device/documents/Books/*.html "$K/documents/Books/"
    mkdir -p "$K/documents/Books/Kids"
}
