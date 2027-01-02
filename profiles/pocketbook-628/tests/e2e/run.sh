#!/bin/sh
# Deploy pocketbook-628 twice into a fake PocketBook root, check the install, then
# start headless desktop KOReader with the installed plugins and settings.
# Log and screenshots land in .cache/e2e-pocketbook/out. Needs: luajit, unzip, xz, zip.
set -eu
REPO=$(cd "$(dirname "$0")/../../../.." && pwd)
cd "$REPO"
export SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT=0x0000/0x0000   # a press on a gamepad of this PC must not reach the test
./tools/fetch.sh >/dev/null
T=profiles/pocketbook-628/tests
E=$REPO/.cache/e2e-pocketbook
rm -rf "$E"; mkdir -p "$E/root/system/config" "$E/root/applications" "$E/root/Novels" "$E/out" "$E/desk"
ROOT=$E/root
KO=$ROOT/applications/koreader
# The PocketBook's own files, which the deploy must keep.
echo cfg > "$ROOT/system/config/extensions.cfg"
echo app > "$ROOT/applications/other.app"

fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
is() { if eval "$1"; then ok "$2"; else bad "$2"; fi; }

is '! ./deploy.sh pocketbook-628 --check >"$E/out/nolabel.txt" 2>&1 && grep -q KK_ROOT "$E/out/nolabel.txt"' "no USB label: asks for KK_ROOT"
KK_ROOT=$ROOT KK_BACKUP_DIR=$E/backup ./deploy.sh pocketbook-628 --no-eject >"$E/out/deploy1.txt" 2>&1 || bad "first deploy exits 0"
sleep 1   # backups are named by the second
KK_ROOT=$ROOT KK_BACKUP_DIR=$E/backup ./deploy.sh pocketbook-628 --no-eject >"$E/out/deploy2.txt" 2>&1 || bad "second deploy exits 0"

is '[ -f "$ROOT/applications/koreader.app" ] && [ -f "$ROOT/system/bin/koreader.app" ] && [ -f "$KO/reader.lua" ]' "KOReader unzipped into applications and system"
is '[ -f "$KO/plugins/kkhome.koplugin/main.lua" ] && [ ! -e "$KO/plugins/zenos.koplugin" ]' "our home screen installed, without ZenOS"
is '[ "$(find "$KO/fonts/readerly" -name "Readerly_R-*.ttf" | wc -l)" = 4 ]' "the Readerly R font is installed"
is '[ -d "$ROOT/Books" ]' "Books folder made"
is '[ "$(cat "$ROOT/system/config/extensions.cfg" "$ROOT/applications/other.app" | tr "\n" " ")" = "cfg app " ]' "PocketBook's own files kept"
is 'grep -q "^install KOReader" "$E/out/deploy1.txt" && ! grep -q "^install" "$E/out/deploy2.txt"' "second deploy installs nothing again"
is 'grep -q "All files OK" "$E/out/deploy2.txt"' "deploy check passes"
B=$(ls "$E"/backup/*.tgz | head -1)
is 'tar -tzf "$B" | grep -qx "system/config/extensions.cfg"' "backup has the PocketBook config"
is 'KK_ROOT=$ROOT ./deploy.sh pocketbook-628 --check | grep -q "up to date"' "--check after deploy: up to date"

# Desktop KOReader with what the deploy put on the PocketBook.
tar -xJf .cache/koreader-linux-x86_64.tar.xz -C "$E/desk"
D=$E/desk/lib/koreader
sed -i 's| or lfs.attributes("/usr/bin/hwdetect.sh") or lfs.attributes("/usr/bin/hwdetect")||' "$D/frontend/device.lua"
cp -r "$KO/plugins/kkhome.koplugin" "$D/plugins/"
mkdir -p "$D/patches"; cp "$KO"/patches/*.lua $T/e2e/2-zz-e2e.lua "$D/patches/"
cp "$KO/settings.reader.lua" "$D/"
cp -r "$KO/settings" "$D/"
sed -i "s|/mnt/ext1|$ROOT|g; s|^return {|return { color_rendering = false,|" "$D/settings.reader.lua"   # no message about color on the desktop
sh profiles/kindle-pw3/tests/e2e/make_epub.sh "$ROOT/Novels/Test Book - Tester.epub" "Test Book"
(cd "$D" && KO_HOME=$D KK_E2E_OUT=$E/out SDL_VIDEODRIVER=offscreen \
    SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT=0x0000/0x0000 \
    EMULATE_READER_W=758 EMULATE_READER_H=1024 EMULATE_READER_DPI=212 \
    timeout 60 ./koreader.sh >"$E/out/koreader.txt" 2>&1) || true
is 'grep -q "^home kkhome$" "$E/out/log.txt"' "KOReader starts with our home screen"
is 'grep -q "^sleep-button false$" "$E/out/log.txt"' "no Sleep button, which would power the PocketBook off"
is 'grep -qxF "library $ROOT" "$E/out/log.txt"' "Folders in the library opens the storage"
is 'grep -qxF "opds-path $ROOT/Books/Test - Tester.epub" "$E/out/log.txt"' "OPDS downloads go to Books"
is '[ "$(grep -c "^show-dir .* false$" "$E/out/log.txt")" = 2 ] && grep -q "^show-dir Books true$" "$E/out/log.txt"' "applications and system hidden, book folders shown"
is '[ -f "$E/out/home.png" ] && [ -f "$E/out/library.png" ]' "screenshots of Home and Library"
if grep -a -E "stack traceback|ERROR " "$E/out/koreader.txt" | grep -v -E "MESA|dri2|^stack traceback:$" | head -5 | grep .; then
    bad "no Lua errors"
else
    ok "no Lua errors"
fi
exit "$fail"
