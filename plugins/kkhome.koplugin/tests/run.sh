#!/bin/sh
# The home screen in the real desktop KOReader, without ZenOS, at a device's
# screen size. Needs: luajit, unzip, xz, zip. Files: .cache/home-<device>-<part>.
# usage: run.sh [kobo-sage|kindle-pw3|pocketbook-628] [pages|tiles|apps|fuzz-<seed>|--open]
#   default  headless, all parts at the same time: clicks, checks, screenshots in out/
#   pages    the home screen, the panel, the library and the page of a book
#   tiles    the tiles on the home screen, statistics, and the light by the clock
#   apps     the catalog, notes and manga, and the panel in a book
#   fuzz-7   45 seconds of random touches with seed 7, on books with odd data too, and
#            screen rotation. Every fourth seed: no history and no settings. Needs
#            bwrap: only the test folder can be written, for a touch can hit "Delete".
#   --open   opens a half-size window to click in; exit KOReader to stop
set -eu
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$REPO"
export SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT=0x0000/0x0000   # a press on a gamepad of this PC must not reach the test
P=plugins/kkhome.koplugin
NAME=${1:-kobo-sage}
case $NAME in
    kobo-sage) W=1440 H=1920 DPI=300 LIGHT=100 WARMTH=10 SLEEP=yes ;;
    kindle-pw3) W=1072 H=1448 DPI=300 LIGHT=24 WARMTH=0 SLEEP=yes ;;
    pocketbook-628) W=758 H=1024 DPI=212 LIGHT=100 WARMTH=100 SLEEP=no ;;
    *) echo "no screen size for $NAME" >&2; exit 2 ;;
esac
./tools/fetch.sh >/dev/null
./tools/fetch.sh "$P/vendor.lock" >/dev/null
PART=${2:-}
if [ -z "$PART" ]; then
    for p in pages tiles apps; do
        (sh "$P/tests/run.sh" "$NAME" "$p" >".cache/home-$NAME-$p.txt" 2>&1 || echo "FAIL part $p" >>".cache/home-$NAME-$p.txt") &
    done
    wait
    cat ".cache/home-$NAME-pages.txt" ".cache/home-$NAME-tiles.txt" ".cache/home-$NAME-apps.txt"
    ! grep -q "^FAIL" ".cache/home-$NAME-pages.txt" ".cache/home-$NAME-tiles.txt" ".cache/home-$NAME-apps.txt"
    exit
fi
E=$REPO/.cache/home-$NAME-${PART#--}
rm -rf "$E"; mkdir -p "$E/out" "$E/books"
tar -xJf .cache/koreader-linux-x86_64.tar.xz -C "$E"
D=$E/lib/koreader
# The desktop build thinks it is a Kobo when /usr/bin/hwdetect exists (CachyOS).
sed -i 's| or lfs.attributes("/usr/bin/hwdetect.sh") or lfs.attributes("/usr/bin/hwdetect")||' "$D/frontend/device.lua"
cp -r "$P" "$D/plugins/"
for z in sudokuplus minesweeper appstore; do unzip -qo ".cache/$z.koplugin.zip" -d "$D/plugins"; done
# Notes and manga, as in the Sage's profile. Two Rakuyomis would share one socket, so only here.
if [ "$NAME-$PART" = kobo-sage-apps ]; then
    unzip -qo .cache/ink-away.koplugin.zip -d "$D/plugins"
    unzip -qo .cache/rakuyomi-desktop.zip -d "$D/plugins"
fi

# usage: book <file below books/> <title> <shape> <authors> [series] [number] [description]
book() {
    src=$E/src/$2; out=$E/books/$1; shift
    mkdir -p "$src/META-INF" "$(dirname "$out")"
    luajit "$P/tests/make_book.lua" "$src" "$@"
    (cd "$src" && zip -qX0 "$out" mimetype && zip -qXr "$out" . -x mimetype)
}
book Moon.epub Moon 1 "Ann Bell" "Sky Tales" 2
book Hills.epub Hills 2 "Ann Bell|Cy Dunn"
LONG=$(luajit -e 'print(("The sea was calm and the nights were bright. "):rep(40))')
book Sea.epub Sea 3 "Ann Bell" "Sky Tales" 1 "&lt;p&gt;Long ago, a &amp;lt;small&amp;gt; boat left the harbour.&lt;/p&gt;&lt;p&gt;$LONG&lt;/p&gt;"
book Shelf/River.epub River 3 ""
i=0
for t in Amber Birch Cedar Dune Ember Fjord Grove Harbour Island Juniper Kestrel Lantern; do
    i=$((i + 1)); book "More/$t.epub" "$t" $((i % 3 + 1)) "Max Roe"
done
zip -qj "$E/chapter.cbz" "$D/resources/koreader.png"
mkdir -p "$E/news" "$E/books/Sea.sdr" "$E/books/Hills.sdr"
echo 'return { percent_finished = 0.43, doc_pages = 100 }' > "$E/books/Sea.sdr/metadata.epub.lua"
echo 'return { percent_finished = 1, doc_pages = 90, summary = { status = "complete" } }' > "$E/books/Hills.sdr/metadata.epub.lua"
cat > "$D/history.lua" <<EOF
return { { time = 1700000300, file = "$E/books/Sea.epub" }, { time = 1700000250, file = "$E/books/Gone.epub" },
    { time = 1700000200, file = "$E/books/Hills.epub" }, { time = 1700000100, file = "$E/books/Moon.epub" } }
EOF
cat > "$D/settings.reader.lua" <<EOF
return { home_dir = "$E/books", lastdir = "$E/books", start_with = "filemanager", quickstart_shown_version = 999999999999,
    color_rendering = false, check_for_updates = false, kkhome = { row = { "sudoku", "minesweeper", "no-such-app", "stats" },
        folders = { { id = "news", label = "News", path = "$E/news" }, { id = "files", label = "Files", path = "$E" },
            { id = "files", label = "No folder", path = "$E/nothing" } } } }
EOF

# Not the full path: KOReader would load every plugin twice.
export KO_HOME=. SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT=0x0000/0x0000
export KK_LIGHT_MAX=$LIGHT KK_WARMTH_MAX=$WARMTH KK_SLEEP=$SLEEP
cd "$D"
mkdir -p patches; cp "$REPO/$P/tests/2-aa-device.lua" patches/
# reader.lua, not koreader.sh: KOReader is then its own emulator, with a light and Wi-Fi.
if [ "$PART" = --open ]; then
    EMULATE_READER_W=$((W / 2)) EMULATE_READER_H=$((H / 2)) EMULATE_READER_DPI=$((DPI / 2)) ./reader.lua >"$E/out/koreader.txt" 2>&1
    exit
fi
case $PART in fuzz-*)
    book "Odd/Long.epub" "$(luajit -e 'print(("An endless title "):rep(11))')" 1 "$(luajit -e 'print(("Somebody|"):rep(30) .. "Last")')" "$LONG" 1
    book "Odd/Arabic.epub" "كتاب الليل" 2 "كاتب"
    book "Odd/100% [a] 'b'.epub" "100% %s %d" 3 "%1 %2"
    head -c 3000 /dev/urandom > "$E/books/Odd/Broken.epub"; : > "$E/books/Odd/Empty.epub"
    cp "$E/chapter.cbz" "$E/books/Odd/Comic.cbz"; echo "one line" > "$E/books/Odd/Text.txt"
    sed -i "s|^return {|return { { time = 1700000400, file = \"$E/books/Odd/Long.epub\" }, { time = 1700000390, file = \"$E/books/Odd/Broken.epub\" },|" history.lua
    if [ $((${PART#fuzz-} % 4)) = 0 ]; then   # a new device: nothing read, nothing set
        echo "return {}" > history.lua
        sed -i 's|, kkhome = {.*|}|; /^ *folders = /d; /^ *{ id = /d' settings.reader.lua
    fi
    cp "$REPO/$P/tests/2-zz-fuzz.lua" patches/
    KK_E2E_OUT=$E/out KK_SEED=${PART#fuzz-} SDL_VIDEODRIVER=offscreen EMULATE_READER_W=$W EMULATE_READER_H=$H EMULATE_READER_DPI=$DPI \
        bwrap --ro-bind / / --dev /dev --proc /proc --tmpfs /tmp --tmpfs /run --bind "$E" "$E" --unshare-all --die-with-parent --new-session \
        timeout 90 ./reader.lua >"$E/out/koreader.txt" 2>&1 || echo "KOReader stopped with $?" >>"$E/out/log.txt"
    cat "$E/out/log.txt"
    grep -a -A12 -E "attempt to |bad argument|stack traceback" "$E/out/koreader.txt" | head -40 || true
    if ! grep -qx finished "$E/out/log.txt" || grep -q "^BAD" "$E/out/log.txt" || grep -a -q "stack traceback" "$E/out/koreader.txt"; then
        echo "FAIL $PART"; exit 1
    fi
    echo "ok   $PART"; exit ;;
esac
cp "$REPO/$P/tests/2-zz-home.lua" patches/
KK_E2E_OUT=$E/out KK_PART=$PART SDL_VIDEODRIVER=offscreen EMULATE_READER_W=$W EMULATE_READER_H=$H EMULATE_READER_DPI=$DPI \
    timeout 120 ./reader.lua >"$E/out/koreader.txt" 2>&1 || true

fail=0
check() { if grep -qx -- "$1" "$E/out/log.txt"; then echo "ok   $2"; else echo "FAIL $2"; fail=1; fi; }
# Rakuyomi logs an error for each look at its server while that starts.
finish() {
    if grep -a -E "stack traceback|ERROR |attempt to " "$E/out/koreader.txt" | grep -v -E "MESA|dri2|/health-check connect|^stack traceback:$" | head -5 | grep .; then
        echo "FAIL no Lua errors"; fail=1
    else
        echo "ok   no Lua errors"
    fi
    echo "screenshots: $E/out"
    exit "$fail"
}
if [ "$PART" = apps ]; then
    check "apps-fit true" "the apps page fits the screen with more apps"
    check "catalog true" "Get books opens the OPDS catalog"
    check "catalog-closed kkhome_apps" "and after a download it closes to the apps page"
    check "catalog-book $E/books/More/Birch.epub" "a downloaded book can be read at once"
    check "after-catalog-book kkhome" "and closing it goes back to the home screen"
    check "book-edge true true" "a swipe down along the edge, below the corner, still sets the light in a book"
    check "book-swipe kkhome_panel" "a swipe down from the top opens the panel in a book"
    check "book-top panel panel panel panel panel panel panel panel panel" "a tap, a quick and a slow swipe do the same in the corners and the middle"
    check "book-corner true true" "a tap that is set for a corner keeps its action"
    check "book-light true true" "none of them changes the light or stays open"
    check "book-gestures true" "Gestures opens the list of gestures"
    check "book-contents true" "Contents in the panel opens the table of contents"
    check "book-bookmarks true" "Bookmarks opens the bookmarks"
    check "book-search true" "Search opens the search in the book"
    check "book-menu true" "Menu opens KOReader's menu"
    check "book-home kkhome" "Home in the panel closes the book"
    if [ "$NAME" = kobo-sage ]; then
        check "notes inkaway_view" "Notes opens Ink Away"
        check "notes-tick 0" "the clock does not refresh the screen below it"
        check "notes-closed kkhome_apps" "closing it goes back to the apps page"
        check "manga library_view" "Manga opens Rakuyomi"
        check "manga-closed kkhome_apps" "closing it goes back to the apps page"
        check "manga-reader $E/chapter.cbz" "a chapter opens in the reader"
        check "manga-back library_view kkhome" "going back shows Rakuyomi, with the home screen below"
    fi
    finish
fi
if [ "$PART" = tiles ]; then
    check "row Sudoku, Minesweeper, Reading days" "only the chosen tiles are on the home screen"
    check "row-less Sudoku, Reading days | Add" "a tile can be taken off, and there is room to add one"
    check "pick kkhome_apps Add to the home screen  false" "Add opens the apps that are not there yet"
    check "row-more kkhome Sudoku, Reading days, News" "a folder can be added"
    check "row-full true" "there is no room for a fifth"
    check "still-apps kkhome_apps" "a tile can be taken off on the apps page"
    check "row-apps-page Sudoku, Reading days, Search" "and the home screen shows it"
    check "facts  42 min | Read today  3 | Days in a row" "the statistics can be picked, with their numbers"
    check "row-facts Sudoku, Reading days, Read today, Days in a row" "and are on the home screen"
    check "day-view true" "a tap on the time opens the day"
    check "list-book $E/books/Shelf/River.epub" "a book opens from an author"
    check "after-list-book kkhome library" "closing it goes back to the home screen, with no list left open"
    if [ "$WARMTH" = 0 ]; then DAY=0 NIGHT=0; else DAY=1 NIGHT=6; fi
    check "light-day 12 $DAY false" "the light for the day is set in a book"
    check "light-night 6 $NIGHT true" "at the set time it changes to the night light"
    check "light-by-hand 9 $NIGHT true" "a level set by hand stays after a sleep"
    check "light-off 0 $DAY false" "a light that is off stays off in the morning"
    check "light-on 12 $DAY false" "and has the level of the day when it is turned on"
    finish
fi
check "start kkhome" "starts on the home screen"
check "covers 3" "three covers, made in the background"
check "fits true" "the page fits the screen"
check "all kkhome_apps" "All opens the app page"
check "sudoku-opens true" "Sudoku opens"
check "apps-fit true" "the apps page fits the screen"
check "appstore-opens true" "the App Store opens from the apps page"
check "minesweeper-opens true" "Minesweeper opens"
check "panel kkhome_panel" "a tap at the top opens the panel"
if [ "$WARMTH" = 0 ]; then
    check "lights 6" "one light bar, no warmth"
    check "after-bar 8" "a tap on the bar and on + sets the light"
    check "after-drag 12" "a drag on the bar sets the light"
    check "book-again true 12" "a swipe up from a bar closes the panel and leaves the light alone"
else
    check "lights 6 0" "a brightness and a warmth bar"
    check "after-bar 31 0" "a tap on the bar and on + sets the light"
    check "after-drag 50 0" "a drag on the bar sets the light"
    check "book-again true 50" "a swipe up from a bar closes the panel and leaves the light alone"
fi
check "night true kkhome_panel" "Night turns on night mode and keeps the panel"
check "day false" "and off again"
check "wifi false" "Wi-Fi turns off"
check "panel-closed kkhome" "a tap below the panel closes it"
check "menu true" "Settings opens the KOReader menu"
check "authors Ann Bell 3, Cy Dunn 1, Max Roe 12, Unknown author 1" "Authors lists all books, also from folders not opened yet"
check "author-books Hills Sea Moon" "an author shows the books"
check "back-to-authors true" "closing the books goes back to the authors"
check "home-again kkhome" "and then to the home screen"
check "series Sky Tales 2" "Series lists the series"
check "series-books Sea Moon" "the books of a series are in reading order"
check "deleted Sky Tales 1" "a deleted book leaves the list"
check "folder library" "Show folder goes to the library"
check "news library $E/news" "News opens its folder"
check "no-folder true" "a folder that does not exist has no tile"
check "library-path $E/books" "Library goes back to the books after News"
check "panel-in-book kkhome_panel" "the panel opens in a book"
check "grid kkhome_library 16 books" "Library shows all books"
check "grid-fits true" "the library fits the screen"
check "sideways true true true true" "the library and the page below it fit the screen when it is turned"
check "upright true true" "and when it is turned back"
check "by-title Amber Birch Cedar Dune Ember Fjord Grove Harbour ✓ Hills Island Juniper Kestrel" "sorted by title"
check "grid-covers 12" "with their covers"
check "next Lantern Moon River 43% Sea" "a swipe goes to the next page"
check "last Lantern Moon River 43% Sea" "the last page is the end"
check "previous Amber" "a swipe back, or the arrow, to the one before"
check "by-read 43% Sea" "sorted by last read"
check "finished ✓ Hills 1 book" "the filter shows finished books"
check "clean true" "and nothing of the list of choices stays on the screen"
check "grid-menu true" "a long press opens KOReader's menu for the book"
check "on-hold 43% Sea" "a status set there counts in the filter"
check "grid-deleted 15 books" "a deleted book is gone"
check "grid-home kkhome" "Home goes back"
check "kept 43% Sea" "the sort and filter are kept"
check "page kkhome_book Book | More | Library  › | Sea | Ann Bell | Sky Tales 1 | 43% · 100 pages | Continue | Reading | On hold  ✓ | Finished" "a tap on a cover opens the page of the book"
check "page-text true" "with its description, without HTML"
check "page-fits true" "the page fits the screen"
check "description true" "a tap on the description opens all of it"
check "page-menu true" "More opens KOReader's menu for the book"
check "ignored true kkhome_book" "Ignore cover in that menu hides the cover"
check "not-ignored true kkhome_book" "and Unignore cover shows it again"
check "refresh false kkhome_book" "Refresh cached book information forgets the cover"
check "refreshed nil" "which is then read again"
check "page-status Reading  ✓ | On hold | Finished" "the status can be set on the page"
check "none-on-hold true 0 books" "and the library knows it"
check "folders library" "Folders shows the file manager"
check "house kkhome" "the house icon in the library opens the home screen"
check "two-fingers true kkhome" "a two-finger swipe set for the library works on the home screen"
check "corner true" "a corner tap too"
check "tap-through kkhome false" "a tap on an empty place does not reach the library below"
check "quickmenu true" "a gesture can open a quick menu"
check "quickmenu-night true kkhome" "and its buttons work"
check "corner-apps true kkhome_apps" "and on the apps page"
check "book $E/books/Moon.epub" "a tap on a cover opens the book"
check "after-book kkhome" "closing the book goes back to the home screen"
check "home-page kkhome_book" "a long press on the home screen opens the page too"
check "home-page-closed kkhome" "and Home goes back"
check "page-read $E/books/Hills.epub" "Read again opens the book"
if grep -qE '^order [0-9]+% 43% Finished$' "$E/out/log.txt"; then echo "ok   the last read book is first"; else echo "FAIL the last read book is first"; fail=1; fi
finish
