#!/bin/sh
# The Rust --check must print the same as ./deploy.sh --check: for each profile on a new
# reader, after a deploy, and after files on the reader changed. Needs: cargo, luajit, unzip, xz.
set -eu
REPO=$(cd "$(dirname "$0")/../.." && pwd)
cd "$REPO"
cargo build --quiet --release --manifest-path installer/Cargo.toml
BIN=$REPO/installer/target/release/koreader-kit
E=$REPO/.cache/compare
rm -rf "$E"; mkdir -p "$E"
export KK_LOCAL=$E/none.lua   # not the developer's own local.lua
fail=0

same() {   # same <profile> <what>
    a=0; b=0
    KK_ROOT=$ROOT ./deploy.sh "$1" --check >"$E/sh.txt" 2>"$E/sh.err" || a=$?
    KK_ROOT=$ROOT "$BIN" "$1" --check >"$E/rust.txt" 2>"$E/rust.err" || b=$?
    if [ "$a" = "$b" ] && diff "$E/sh.txt" "$E/rust.txt" >"$E/diff.txt"; then
        echo "ok   $1: $2 ($(wc -l <"$E/sh.txt") lines)"
    else
        echo "FAIL $1: $2 (exit $a and $b)"; cat "$E/diff.txt" "$E/rust.err"; fail=1
    fi
}

for p in kobo-sage pocketbook-628 kindle-pw3; do
    ROOT=$E/$p
    mkdir -p "$ROOT"
    same "$p" "a folder that is not this reader"
    case $p in
        kobo-sage) mkdir -p "$ROOT/.kobo/Kobo"; echo '[ApplicationPreferences]' > "$ROOT/.kobo/Kobo/Kobo eReader.conf" ;;
        pocketbook-628) mkdir -p "$ROOT/system" "$ROOT/applications" ;;
        kindle-pw3) mkdir -p "$ROOT/koreader" "$ROOT/koreader-kids" "$ROOT/documents"; echo 1234 > "$ROOT/koreader/kids-pin.txt" ;;
    esac
    same "$p" "new reader"
    KK_ROOT=$ROOT KK_BACKUP_DIR=$E/backup ./deploy.sh "$p" --no-eject >"$E/deploy.txt" 2>&1 || { echo "FAIL $p: deploy"; tail -5 "$E/deploy.txt"; fail=1; }
    same "$p" "after a deploy"
    KO=$(find "$ROOT" -type d -path '*koreader/plugins' | head -1)
    for plugin in "$KO"/*.koplugin; do [ ! -f "$plugin/.kk-sha256" ] || echo old > "$plugin/.kk-sha256"; done
    echo 'return { ["start_with"] = "last" }' > "$KO/../settings.reader.lua"
    same "$p" "an old plugin and changed settings"
done
KK_ROOT='' ; export KK_ROOT; ROOT=
same pocketbook-628 "no USB label"
exit "$fail"
