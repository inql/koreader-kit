# Sourced by tools/preview.sh: pocketbook-628 in the desktop KOReader.
# shellcheck shell=sh
PV_MODES="adult"
PV_SIZE="758 1024 212"
PV_DEVROOT=/mnt/ext1
PV_BOOKS=Books
PV_SEED="applications/koreader/settings.reader.lua applications/koreader/history.lua applications/koreader/settings/*"
PV_PREPARE="applications/koreader"

pv_root() {
    mkdir -p "$ROOT/system/config"
}

pv_books() {
    [ -z "${KK_PREVIEW_BOOKS:-}" ] || return 0
    for b in "Adult Test Book" "Second Adult Book"; do
        sh profiles/kindle-pw3/tests/e2e/make_epub.sh "$ROOT/Books/$b - Tester.epub" "$b" 10
    done
}

pv_home() {
    echo "$KK_KO_DIR"
}
