#!/bin/sh
# Deploy kobo-sage twice into a fake Kobo root, check the install, then start
# headless desktop KOReader with the installed Ink Away and settings.
# Log lands in .cache/e2e-kobo/out. Needs: luajit, unzip, xz.
set -eu
REPO=$(cd "$(dirname "$0")/../../../.." && pwd)
cd "$REPO"
export SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT=0x0000/0x0000   # a press on a gamepad of this PC must not reach the test
./tools/fetch.sh >/dev/null
T=profiles/kobo-sage/tests
E=$REPO/.cache/e2e-kobo
rm -rf "$E"; mkdir -p "$E/root/.kobo/Kobo" "$E/root/.kobo-images" "$E/out" "$E/desk"
ROOT=$E/root
printf '[ApplicationPreferences]\nSideloadedMode=true\n' > "$ROOT/.kobo/Kobo/Kobo eReader.conf"
cp "$ROOT/.kobo/Kobo/Kobo eReader.conf" "$ROOT/.kobo/Kobo/Kobo eReader.conf.calibre"
cp "$ROOT/.kobo/Kobo/Kobo eReader.conf" "$ROOT/.kobo/Kobo/Kobo eReader.conf_bck"
# NickelMenu already installed, with its own menu config, which the deploy must keep.
mkdir -p "$ROOT/.adds/nm"; echo doc > "$ROOT/.adds/nm/doc"
echo "menu_item :main :Sudoku :nickel_extras :sudoku" > "$ROOT/.adds/nm/config"
cp "$ROOT/.adds/nm/config" "$E/nm-config"
echo db > "$ROOT/.kobo/KoboReader.sqlite"
echo book > "$ROOT/Workbook.pdf"
echo cover > "$ROOT/.kobo-images/cover.parsed"
# What an older deploy left: kobo.koplugin, its patches and settings, and notes on one of its books.
KO=$ROOT/.adds/koreader; NOTES=$KO/docsettings/mnt/onboard/.kobo/kepub/book1.sdr
# ZenOS, from before our own home screen: its plugin, settings and the icons it copied into
# KOReader's icons/ (one under another name) go away. The owner's icon stays.
mkdir -p "$KO/settings/ZenOS" "$KO/plugins/zenos.koplugin/icons" "$KO/icons"
echo '<svg id="ai"/>' > "$KO/plugins/zenos.koplugin/icons/lookup_ai.svg"
cp "$KO/plugins/zenos.koplugin/icons/lookup_ai.svg" "$KO/icons/lookup.ai.svg"
echo '<svg id="owner"/>' > "$KO/icons/owner.svg"
echo 'return { name = "zenos", fullname = "ZenOS", description = "" }' > "$KO/plugins/zenos.koplugin/_meta.lua"
echo 'io.open(os.getenv("KK_E2E_OUT") .. "/zenos-ran", "w"):close() return require("ui/widget/container/widgetcontainer"):extend{ name = "zenos" }' > "$KO/plugins/zenos.koplugin/main.lua"
printf 'return { ["settings"] = { ["goals"] = { ["daily_target"] = 77 } }, ["presets"] = {}, ["version"] = 1 }\n' > "$KO/settings/ZenOS/home.lua"
mkdir -p "$KO/plugins/kobo.koplugin" "$KO/patches" "$ROOT/.adds/kk" "$NOTES"
echo 'return {}' > "$KO/plugins/kobo.koplugin/main.lua"
for p in 2-kk-hide-folders 2-kobo-virtual-library-startup 2-filemanager-menu-separator 2-readerrolling-position-fix 2-reader-back 2-owner-patch; do
    echo '-- old' > "$KO/patches/$p.lua"
done
echo old > "$ROOT/.adds/kk/kobo-patches.sha256"
mkdir -p "$KO/rakuyomi"
printf '{\n  "chapter_sorting_mode": "chapter_ascending",\n  "chapter_title_format": "title",\n  "preload_chapters": 2\n}' > "$KO/rakuyomi/settings.json"
echo 'return {}' > "$NOTES/metadata.epub.lua"
printf 'return { ["kobo_plugin"] = { ["sync_reading_state"] = true }, ["lastfile"] = "KOBO_VIRTUAL://book1/Book.epub", ["lastdir"] = "/mnt/onboard/Kobo Library" }\n' > "$KO/settings.reader.lua"

printf 'return { news_feeds = { { "https://example.org/feed/", limit = 1 } } }\n' > "$E/local.lua"
export KK_LOCAL=$E/local.lua   # not the developer's own local.lua

fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
is() { if eval "$1"; then ok "$2"; else bad "$2"; fi; }

KK_ROOT=$ROOT KK_BACKUP_DIR=$E/backup ./deploy.sh kobo-sage --no-eject >"$E/out/deploy1.txt" 2>&1 || bad "first deploy exits 0"
sleep 1   # backups are named by the second
KK_ROOT=$ROOT KK_BACKUP_DIR=$E/backup ./deploy.sh kobo-sage --no-eject >"$E/out/deploy2.txt" 2>&1 || bad "second deploy exits 0"

is '[ ! -e "$ROOT/.kobo/KoboRoot.tgz" ]' "installed NickelMenu is left alone"
is 'cmp -s "$E/nm-config" "$ROOT/.adds/nm/config"' "owner's NickelMenu config kept"
is 'grep -qx "menu_item:main:KOReader:cmd_spawn:quiet:exec /mnt/onboard/.adds/koreader/koreader.sh" "$ROOT/.adds/nm/koreader"' "NickelMenu entry starts KOReader"
is '[ -x "$ROOT/.adds/koreader/koreader.sh" ]' "KOReader unzipped into .adds"
is '[ -f "$ROOT/.adds/koreader/plugins/ink-away.koplugin/main.lua" ]' "Ink Away installed"
is '[ -f "$KO/plugins/rakuyomi.koplugin/main.lua" ] && [ -f "$KO/plugins/updatesmanager.koplugin/main.lua" ] && [ -f "$KO/plugins/appstore.koplugin/main.lua" ]' "Rakuyomi, Updates Manager and App Store installed"
is '[ "$(tr -d " \n" < "$KO/rakuyomi/settings.json")" = "{\"chapter_sorting_mode\":\"chapter_ascending\",\"chapter_title_format\":\"series_chapter_number\",\"preload_chapters\":2}" ]' "manga chapters are named with their series, other Rakuyomi settings kept"
is '[ ! -e "$KO/plugins/kobo.koplugin" ] && [ ! -e "$ROOT/.adds/kk/kobo-patches.sha256" ] && [ "$(ls "$KO/patches" | tr "\n" " ")" = "2-owner-patch.lua " ]' "kobo.koplugin and patches of older deploys removed, other patches kept"
is '! grep -q kobo_plugin "$KO/settings.reader.lua"' "kobo.koplugin settings removed"
is '[ ! -e "$KO/plugins/zenos.koplugin" ] && [ ! -e "$KO/settings/ZenOS" ] && [ "$(ls -A "$KO/icons")" = owner.svg ]' "ZenOS, its settings and its icons removed, other icons kept"
is 'grep -qx "remove ZenOS" "$E/out/deploy1.txt" && ! grep -q "^remove" "$E/out/deploy2.txt"' "second deploy removes nothing again"
B=$(ls "$E"/backup/*.tgz | head -1)
is 'tar -tzf "$B" | grep -q "plugins/zenos.koplugin/main.lua$" && tar -tzf "$B" | grep -q "settings/ZenOS/home.lua$"' "ZenOS and its settings are in the backup"
is '[ "$(find "$KO/fonts/readerly" -name "Readerly_R-*.ttf" | wc -l)" = 4 ]' "the Readerly R font is installed"
is '[ -f "$KO/plugins/kkhome.koplugin/main.lua" ] && [ -f "$KO/plugins/kkhome.koplugin/icons/home.svg" ] && [ ! -e "$KO/plugins/kkhome.koplugin/tests" ]' "our home screen installed, without its tests"
is '[ -f "$NOTES/metadata.epub.lua" ]' "notes on kobo.koplugin books kept"
is 'grep -qx "menu_item:main:Rescan books:nickel_misc:rescan_books" "$ROOT/.adds/nm/koreader"' "NickelMenu entry rescans books"
is '[ -f "$KO/data/dict/pol-eng/.kk-sha256" ] && [ -f "$KO/data/dict/eng-pol/.kk-sha256" ]' "Polish and English dictionaries installed"
is '[ -d "$ROOT/Books/English" ] && [ -d "$ROOT/Books/Polish" ] && [ -d "$ROOT/Books/Other" ]' "language folders in Books"
is 'grep -q "example.org/feed" "$ROOT/News/feed_config.lua" && grep -q "/mnt/onboard/News/" "$KO/settings/news_settings.lua"' "news feeds from local.lua, saved into News"
is '[ "$(grep -c "^ExcludeSyncFolders=" "$ROOT/.kobo/Kobo/Kobo eReader.conf")" = 1 ]' "ExcludeSyncFolders added once"
is '[ "$(grep -c "^ExcludeSyncFolders=" "$ROOT/.kobo/Kobo/Kobo eReader.conf.calibre")" = 1 ]' "ExcludeSyncFolders in the .calibre copy too"
is '! grep -q "^ExcludeSyncFolders=" "$ROOT/.kobo/Kobo/Kobo eReader.conf_bck"' "conf_bck backup left alone"
R2=$E/fresh; mkdir -p "$R2/.kobo/Kobo"; cp "$E/root/.kobo/Kobo/Kobo eReader.conf_bck" "$R2/.kobo/Kobo/Kobo eReader.conf"
KK_ROOT=$R2 KK_BACKUP_DIR=$E/backup2 ./deploy.sh kobo-sage --no-eject >"$E/out/deploy-fresh.txt" 2>&1 || bad "fresh deploy exits 0"
is 'cmp -s .cache/KoboRoot-nickelmenu.tgz "$R2/.kobo/KoboRoot.tgz"' "fresh Kobo: NickelMenu KoboRoot.tgz waits in .kobo"
is 'grep -q "^SideloadedMode=true" "$ROOT/.kobo/Kobo/Kobo eReader.conf"' "Kobo settings kept"
is 'grep -q "inkaway_palm_reject\"\] = true" "$ROOT/.adds/koreader/settings.reader.lua"' "palm rejection on in settings"
is 'grep -q "screensaver_type\"\] = \"cover\"" "$ROOT/.adds/koreader/settings.reader.lua"' "the cover of the book is the sleep screen"
is '! grep -q "^install" "$E/out/deploy2.txt"' "second deploy installs nothing again"
is 'grep -q "All files OK" "$E/out/deploy2.txt"' "deploy check passes"
is 'tar -tzf "$B" | grep -qx ".kobo/KoboReader.sqlite"' "backup has Kobo annotations DB"
is 'tar -tzf "$B" | grep -qx "Workbook.pdf"' "backup has books"
is '! tar -tzf "$B" | grep -q "^.kobo-images"' "backup skips cover cache"
R3=$E/drop; mkdir -p "$R3"; cp -r "$R2/.kobo" "$R3/"; rm -f "$R3/.kobo/KoboRoot.tgz"; echo book > "$R3/Unreadable.epub"; chmod 000 "$R3/Unreadable.epub"   # like a cable that drops
is '! KK_ROOT=$R3 KK_BACKUP_DIR=$E/backup3 ./deploy.sh kobo-sage --no-eject >"$E/out/deploy-drop.txt" 2>&1 && [ ! -e "$R3/.adds" ]' "no deploy when the backup breaks"
is 'ls "$E"/backup3/*.tgz.incomplete >/dev/null && ! ls "$E"/backup3/*.tgz >/dev/null 2>&1' "a broken backup is not named like a good one"
is 'KK_ROOT=$ROOT ./deploy.sh kobo-sage --check | grep -q "up to date"' "--check after deploy: up to date"

# Desktop KOReader with what the deploy put on the Kobo.
tar -xJf .cache/koreader-linux-x86_64.tar.xz -C "$E/desk"
D=$E/desk/lib/koreader
sed -i 's| or lfs.attributes("/usr/bin/hwdetect.sh") or lfs.attributes("/usr/bin/hwdetect")||' "$D/frontend/device.lua"
# A Kobo has a sensor for rotation, the desktop does not.
sed -i 's/^local Device = Generic:extend{/&\n    hasGSensor = yes,/' "$D/frontend/device/sdl/device.lua"
# Not Rakuyomi: its server is an ARM program.
for p in kkhome ink-away sudokuplus updatesmanager appstore; do cp -r "$ROOT/.adds/koreader/plugins/$p.koplugin" "$D/plugins/"; done
mkdir -p "$D/patches"; cp "$ROOT"/.adds/koreader/patches/*.lua "$D/patches/"
cp -r "$KO/fonts/readerly" "$D/fonts/"
mkdir -p "$D/data/dict"; cp -r "$KO"/data/dict/*-* "$D/data/dict/"
cp "$ROOT/.adds/koreader/settings.reader.lua" "$D/"
cp -r "$ROOT/.adds/koreader/settings" "$D/"
sed -i "s|/mnt/onboard|$ROOT|g; s|^return {|return { color_rendering = false,|" "$D/settings.reader.lua"   # no message about color on the desktop
mkdir -p "$ROOT/Test Author" "$ROOT/My Notebooks" "$ROOT/Exported Annotations" "$ROOT/Exported Notebooks" "$ROOT/fonts"
sh profiles/kindle-pw3/tests/e2e/make_epub.sh "$ROOT/Test Author/Test Book - Tester.epub" "Test Book"
sh profiles/kindle-pw3/tests/e2e/make_epub.sh "$ROOT/Books/Library Book - Tester.epub" "Library Book"
mkdir -p "$D/patches"; cp "$T/e2e/2-zz-e2e.lua" "$D/patches/"
(cd "$D" && KO_HOME=$D KK_E2E_OUT=$E/out KK_E2E_BOOK="$ROOT/Test Author/Test Book - Tester.epub" SDL_VIDEODRIVER=offscreen \
    EMULATE_READER_W=1440 EMULATE_READER_H=1920 EMULATE_READER_DPI=300 \
    timeout 120 ./koreader.sh >"$E/out/koreader.txt" 2>&1) || true
is 'grep -q "inkaway-loaded true" "$E/out/log.txt"' "KOReader loads Ink Away"
is 'grep -q "^home kkhome$" "$E/out/log.txt"' "KOReader starts with our home screen"
is 'grep -q "zenos-loaded false" "$E/out/log.txt" && [ ! -e "$E/out/zenos-ran" ]' "ZenOS does not run"
is 'grep -q "^apps .*notes.*dictionary.*catalog.*news files" "$E/out/log.txt"' "notes, dictionary, OPDS, News and Files are on the apps page"
is 'grep -q "^light 1[0-9]*$" "$E/out/log.txt"' "the light follows the clock"
is 'grep -qxF "opds-path $ROOT/Books/Test - Tester.epub" "$E/out/log.txt"' "OPDS downloads go to Books"
is 'grep -q "^turned 2 2$" "$E/out/log.txt"' "the sensor turns the screen upside down, but not sideways"
is 'grep -q "^turned-book 2$" "$E/out/log.txt" && grep -q "^turned-home 2$" "$E/out/log.txt"' "it stays so when a book opens and closes"
is '[ -f "$E/out/home.png" ]' "screenshot of the home screen"
is 'grep -q "^dict [1-9]" "$E/out/log.txt"' "a Polish word is found in the dictionary"
is 'grep -q "home-closes-book true" "$E/out/log.txt"' "Home in the panel closes the book"
is 'grep -q "appstore-loaded true" "$E/out/log.txt"' "KOReader loads App Store"
is '[ -f "$E/out/dict.png" ]' "screenshot of a book with the dictionary"
is 'grep -q "palm true" "$E/out/log.txt"' "Ink Away sees palm rejection on"
is 'grep -qxF "library $ROOT/Books" "$E/out/log.txt"' "Folders in the library opens Books"
is 'grep -qxF "news $ROOT/News" "$E/out/log.txt"' "the News tile opens News"
is 'grep -q "reader-font Readerly R true" "$E/out/log.txt"' "a new book opens in Readerly R"
is 'grep -qxF "files $ROOT" "$E/out/log.txt"' "the Files tile opens the whole storage"
is '[ "$(grep -c "^file-row " "$E/out/log.txt")" -ge 6 ]' "Files lists the notebook, export and fonts folders"
is 'grep -q "^menu .*setting.*tools" "$E/out/log.txt"' "KOReader's settings and tools are in the top menu"
if grep -a -E "stack traceback|ERROR " "$E/out/koreader.txt" | grep -v -E "MESA|dri2|^stack traceback:$" | head -5 | grep .; then
    bad "no Lua errors"
else
    ok "no Lua errors"
fi
exit "$fail"
