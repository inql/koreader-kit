# Sourced by deploy.sh for each KOReader folder with the home setup: remove ZenOS,
# which older deploys installed. Its fonts stay, because books may use them.
# shellcheck shell=sh
zen="$K/$KK_KO_DIR/plugins/zenos.koplugin"
if [ -d "$zen" ]; then
    echo "remove ZenOS"
    # It copied its icons into KOReader's icons/, some under other names.
    find "$zen" -name '*.svg' -exec sha256sum {} + | cut -d' ' -f1 | sort -u > "$K/$D/.kk-icons"
    for icon in "$K/$D"/icons/*.svg; do
        [ -f "$icon" ] || continue
        if grep -qx "$(sha256sum < "$icon" | cut -d' ' -f1)" "$K/$D/.kk-icons"; then rm "$icon"; fi
    done
    rm -f "$K/$D/.kk-icons"
    rm -rf "${K:?}/$D/settings/ZenOS" "$zen"
fi
