# Sourced by deploy.sh for each KOReader folder with the dictionary setup: FreeDict
# PL/EN StarDict packs, reinstalled when the pin in vendor.lock changes.
# KOReader reads dictionaries from its own folder, so all its setups see them.
# shellcheck shell=sh
for d in eng-pol pol-eng; do
    pack="$REPO/.cache/freedict-$d.stardict.tar.xz"
    dest="$K/$KK_KO_DIR/data/dict/$d"
    sum=$(sha256sum "$pack" | cut -d' ' -f1)
    if [ "$(cat "$dest/.kk-sha256" 2>/dev/null)" != "$sum" ]; then
        rm -rf "$dest"
        mkdir -p "$K/$KK_KO_DIR/data/dict"
        tar -xJf "$pack" -C "$K/$KK_KO_DIR/data/dict"
        echo "$sum" > "$dest/.kk-sha256"
        echo "install dictionary $d"
    fi
done
