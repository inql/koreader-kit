#!/bin/sh
# Back up, install and check a profile (profiles/<name>/) on a reader connected over USB.
# profile.sh sources its platform (platforms/<name>/platform.sh); profile.lua
# lists the setups (setups/) per KOReader folder: settings merged by tools/apply.lua,
# patches and install steps by install_setups below.
# Close KOReader on the reader first.
#   ./deploy.sh kindle-pw3            deploy to the mounted reader, then eject
#   ./deploy.sh kindle-pw3 --check    only show what would change
#   KK_ROOT=/some/dir ./deploy.sh kindle-pw3 --no-eject   deploy to a test copy
# Profiles with a plugins.lua catalog also take (the choice is saved in config/local.lua):
#   --pick              choose the optional plugins from a list
#   --with a,b          also install these
#   --without c         do not install this (disabled in all setups, folder kept)
set -eu
REPO=$(cd "$(dirname "$0")" && pwd)
NAME=${1:-}
[ -n "$NAME" ] && [ -f "$REPO/profiles/$NAME/profile.sh" ] || {
    echo "usage: ./deploy.sh <profile> [--check] [--no-eject] [--pick] [--with a,b] [--without c]   profiles: $(ls "$REPO/profiles" | tr '\n' ' ')" >&2
    exit 2
}
shift
PROFILE=$REPO/profiles/$NAME
CHECK=0; EJECT=1; PICK=0; SAVE=0
while [ $# -gt 0 ]; do
    case $1 in
        --check) CHECK=1 ;;
        --no-eject) EJECT=0 ;;
        --pick) PICK=1; SAVE=1 ;;
        --with) KK_WITH=${2:?--with needs a list}; export KK_WITH; SAVE=1; shift ;;
        --without) KK_WITHOUT=${2:?--without needs a list}; export KK_WITHOUT; SAVE=1; shift ;;
        *) echo "unknown option: $1" >&2; exit 2 ;;
    esac
    shift
done
CATALOG=0; [ -f "$PROFILE/plugins.lua" ] && CATALOG=1
[ "$SAVE" = 0 ] || [ "$CATALOG" = 1 ] || { echo "$NAME has no plugins.lua, so no plugin choice." >&2; exit 2; }
plugins() { luajit "$REPO/tools/plugins.lua" "$PROFILE" "$@"; }

# Numbered list of the optional plugins; a number switches one on or off.
pick_plugins() {
    echo "Optional plugins. Type a number to switch it on or off, Enter when done."
    while :; do
        list=$(plugins optional)
        echo "$list" | awk '{ s = $2 == "on" ? "[x]" : "[ ]"; $1 = ""; $2 = ""; sub(/^ +/, ""); printf "  %d %s %s\n", NR, s, $0 }'
        printf "> "
        read -r ans || ans=""
        [ -n "$ans" ] || break
        KK_PICKED=$(echo "$list" | awk -v n="$ans" '{ on = $2 == "on"; if (NR == n) on = !on; if (on) printf "%s,", $1 }')
        export KK_PICKED
    done
}

# The files of one of our own plugins that go to the device: no tests.
own_files() { (cd "$REPO/plugins/$1.koplugin" && find . -type f ! -path './tests/*' ! -name vendor.lock | LC_ALL=C sort); }

# The stamp of a plugin: the hash of its zip, or of our own files.
plugin_hash() {
    if [ "$3" = own ]; then
        (cd "$REPO/plugins/$1.koplugin" && own_files "$1" | xargs -d '\n' sha256sum) | sha256sum
    else
        sha256sum "$REPO/.cache/$2"
    fi | cut -d' ' -f1
}

# Unpack <zip> from .cache, or copy our own plugin, and put the <id>.koplugin folder in
# place: to a temp folder first, then move. Stamp: .kk-sha256 (pinned, own) or .kk-owner (device).
install_plugin() {
    zip=$1; id=$2; owner=$3
    pdir="$K/$KK_KO_DIR/plugins"; tmp="$pdir/.kk-tmp"
    rm -rf "$tmp"; mkdir -p "$tmp"
    if [ "$owner" = own ]; then
        mkdir "$tmp/$id.koplugin"
        own_files "$id" | tar -C "$REPO/plugins/$id.koplugin" -cf - -T - | tar -C "$tmp/$id.koplugin" --no-same-owner -xf -
    else
        unzip -q "$REPO/.cache/$zip" -d "$tmp"
    fi
    [ -d "$tmp/$id.koplugin" ] || { echo "$zip has no $id.koplugin/ folder" >&2; exit 1; }
    rm -rf "${pdir:?}/$id.koplugin"
    mv "$tmp/$id.koplugin" "$pdir/"
    rm -rf "$tmp"
    if [ "$owner" = device ]; then
        echo "installed by kindle-kit $(date +%F); updates come from the device" > "$pdir/$id.koplugin/.kk-owner"
    else
        plugin_hash "$id" "$zip" "$owner" > "$pdir/$id.koplugin/.kk-sha256"
    fi
    echo "install $id.koplugin ($owner)"
}

# One line per plugin: id zip owner action (install, update, keep, disable, skip).
# pinned: reinstall when the pinned zip changed. device: install only when missing.
# own: a plugin from this repo (KK_OWN_PLUGINS in profile.sh), reinstall when it changed.
plugin_plan() {
    for p in ${KK_OWN_PLUGINS:-}; do echo "$p - own yes"; done | plugin_acts
    if [ "$CATALOG" = 0 ]; then
        for p in $KK_PLUGINS; do echo "$p $p.koplugin.zip pinned yes"; done
    else
        plugins plan
    fi | plugin_acts
}

plugin_acts() {
    while read -r id zip owner want; do
        dir="$K/$KK_KO_DIR/plugins/$id.koplugin"
        if [ "$want" = no ]; then
            if [ -d "$dir" ]; then act=disable; else act=skip; fi
        elif [ "$owner" = device ]; then
            if [ -d "$dir" ]; then act=keep; else act=install; fi
        elif [ "$(cat "$dir/.kk-sha256" 2>/dev/null)" = "$(plugin_hash "$id" "$zip" "$owner")" ]; then
            act=keep
        elif [ -d "$dir" ]; then act=update; else act=install; fi
        echo "$id $zip $owner $act"
    done
}

# Lua files that must still compile after the deploy, one per line: each
# setup's settings, patches and kk/ library, and the main.lua of each plugin.
check_files() {
    luajit "$REPO/tools/apply.lua" "$PROFILE" --dirs | while IFS= read -r d; do
        for f in settings.reader.lua settings/gestures.lua; do echo "$K/$d/$f"; done
        for f in "$K/$d"/patches/*.lua "$K/$d"/kk/*.lua "$K/$d"/settings/ZenOS/*.lua; do [ ! -f "$f" ] || echo "$f"; done
    done
    echo "$PLAN" | while read -r id _ _ act; do
        case $act in install|update|keep) echo "$K/$KK_KO_DIR/plugins/$id.koplugin/main.lua" ;; esac
    done
}

# For a platform that installs archives: install a pinned one only when its hash
# changed. stamp_ok <name> <file>, stamp <name> <file>; $KK_STAMPS is the folder.
stamp_ok() {
    [ "$(cat "$K/$KK_STAMPS/$1.sha256" 2>/dev/null)" = "$(sha256sum "$2" | cut -d' ' -f1)" ]
}
stamp() {
    mkdir -p "$K/$KK_STAMPS"
    sha256sum "$2" | cut -d' ' -f1 > "$K/$KK_STAMPS/$1.sha256"
}

# The mounted folder of a path in profile.lua's device table: device_dir news.
device_dir() {
    path=$(luajit "$REPO/tools/apply.lua" "$PROFILE" --device "$1")
    echo "$K${path#"$KK_DEVROOT"}"
}

# What the setups bring besides settings: setups/<use>/patches/*.lua go into the
# KOReader folder $D (relative to $K), setups/<use>/install.sh is sourced for it.
install_setups() {
    echo "$SETUPS" | while read -r D use; do
        rm -f "$K/$D/patches/2-reader-back.lua"   # older deploys: "Library" button while reading
        src=$REPO/setups/$use
        if [ -d "$src/patches" ]; then
            mkdir -p "$K/$D/patches"
            cp "$src"/patches/*.lua "$K/$D/patches/"
        fi
        # shellcheck source=/dev/null
        [ ! -f "$src/install.sh" ] || . "$src/install.sh" </dev/null
    done
}

# A profile.sh may define kk_preflight and kk_install; its platform defines
# kk_platform_preflight and kk_platform_install, and one of them kk_backup_files.
kk_preflight() { :; }
kk_install() { :; }
DEV=""
K=${KK_ROOT:-}
. "$PROFILE/profile.sh"
if [ -z "$K" ]; then
    [ -n "$KK_LABEL" ] || { echo "The USB label of $NAME is not known. Mount the reader and set KK_ROOT=<its folder>." >&2; exit 1; }
    DEV=$(lsblk -prno NAME,LABEL | awk -v l="$KK_LABEL" '$2==l{print $1; exit}')
    [ -n "$DEV" ] || { echo "No $KK_LABEL disk found. Plug the reader in over USB." >&2; exit 1; }
    K=$(lsblk -no MOUNTPOINT "$DEV")
    [ -n "$K" ] || { udisksctl mount -b "$DEV" >/dev/null; K=$(lsblk -no MOUNTPOINT "$DEV"); }
fi
REQ=${KK_REQUIRE_DIR:-$KK_KO_DIR}   # a profile that installs KOReader names another folder
[ -d "$K/$REQ" ] || { echo "$K has no $REQ/ folder." >&2; exit 1; }
echo "$NAME: $K"

[ "$PICK" = 0 ] || pick_plugins
[ "$CATALOG" = 0 ] || plugins plan >/dev/null   # unknown or required plugin in --with/--without
"$REPO/tools/fetch.sh" "$PROFILE/vendor.lock" >/dev/null
SETUPS=$(luajit "$REPO/tools/apply.lua" "$PROFILE" --setups)
for l in $(echo "$SETUPS" | while read -r _ use; do echo "setups/$use/vendor.lock"; done | sort -u); do
    [ ! -f "$REPO/$l" ] || "$REPO/tools/fetch.sh" "$l" >/dev/null
done
PLAN=$(plugin_plan)

if [ "$CHECK" = 1 ]; then
    echo "$PLAN" | while read -r id _ owner act; do echo "plugin $id ($owner): $act"; done
    luajit "$REPO/tools/apply.lua" "$PROFILE" "$K" --check || true
    exit 0
fi

kk_platform_preflight
kk_preflight

BACKUP_DIR=${KK_BACKUP_DIR:-$HOME/$KK_BACKUP_SUBDIR}
mkdir -p "$BACKUP_DIR"
B="$BACKUP_DIR/$(date +%Y%m%d-%H%M%S).tgz"
kk_backup_files | (cd "$K" && tar -czf "$B.incomplete" -T -)   # the cable can drop halfway
mv "$B.incomplete" "$B"
echo "Backup: $B"

kk_platform_install
kk_install
install_setups

# Plugins. A plugin that is not picked stays on disk and is disabled by apply.lua.
echo "$PLAN" | while read -r id zip owner act; do
    case $act in install|update) install_plugin "$zip" "$id" "$owner" ;; esac
done

luajit "$REPO/tools/apply.lua" "$PROFILE" "$K"
sync

echo "Checking..."
fail=0
bad=$(check_files | while IFS= read -r f; do luajit -bl "$f" >/dev/null 2>&1 || echo "BAD: $f"; done)
[ -z "$bad" ] || { echo "$bad"; fail=1; }
luajit "$REPO/tools/apply.lua" "$PROFILE" "$K" --check >/dev/null || { echo "Settings still differ after apply."; fail=1; }
[ "$fail" = 0 ] && echo "All files OK."
[ "$SAVE" = 0 ] || [ "$fail" = 1 ] || plugins save

if [ "$EJECT" = 1 ] && [ -n "$DEV" ]; then
    sleep 2
    udisksctl unmount -b "$DEV" && udisksctl power-off -b "$DEV" && echo "Ejected. You can unplug the reader."
fi
exit "$fail"
