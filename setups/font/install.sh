# Sourced by deploy.sh for each KOReader folder with the font setup: Readerly R.
# KOReader reads fonts from its own folder, so all its setups see them.
# shellcheck shell=sh
fonts="$K/$KK_KO_DIR/fonts/readerly"
if [ "$(find "$fonts" -name 'Readerly_R-*.ttf' -size +0 2>/dev/null | wc -l)" != 4 ]; then
    echo "install font Readerly R"
    mkdir -p "$fonts"
    unzip -q -o -j "$REPO/.cache/readerly-r.zip" 'zenos.koplugin/fonts/readerly/*.ttf' -d "$fonts"
fi
