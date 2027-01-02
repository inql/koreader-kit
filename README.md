# koreader-kit

Tested, scripted KOReader setups for e-readers, one profile per device.

| Profile | Device |
|---|---|
| `kindle-pw3` | Jailbroken Kindle Paperwhite 3: an adult mode and a locked kids mode, both on ZenOS, switched in the app with a PIN |
| `kobo-sage` | Kobo Sage: KOReader + NickelMenu next to Kobo's software, our own home screen, Ink Away pen plugin with palm rejection, online manga |
| `pocketbook-628` | PocketBook Touch Lux 5: KOReader with our own home screen (not tried on a device yet) |

## Layout

| Path | What |
|---|---|
| `deploy.sh <profile>` | Back up, install, apply, check, eject |
| `installer/` | The installer as one program in Rust, `--check` only so far (see below) |
| `tools/apply.lua` | Merge a profile's setups into a device root; `--check` lists changes only |
| `tools/emulator.sh` | Run the kindle-pw3 deploy on emulated Kindle firmware (see below) |
| `tools/fetch.sh` | Download pinned files from a `vendor.lock` into `.cache/` |
| `tools/plugins.lua` | Plugin catalog: validate, resolve the user's choice, plan per setup |
| `lib/kk/` | Shared Lua library (settings load, merge, diff, save) |
| `vendor.lock` | Shared test tools: desktop KOReader for the e2e runs |
| `tests/unit` | busted specs for the shared code |
| `platforms/<kindle\|kobo\|pocketbook>/platform.sh` | USB label, KOReader folder, backup folder, install steps and patches every device of that kind needs |
| `setups/<name>.lua`, `setups/<name>/` | Device-neutral options: settings, and for some also patches, an install step and pinned downloads (list in `setups/README.md`) |
| `plugins/kkhome.koplugin/` | Our own home screen, used by `kobo-sage` (see below) |
| `profiles/<name>/profile.sh` | Which platform, plugins, the profile's own install steps and backup list |
| `profiles/<name>/profile.lua` | Device paths and, per KOReader folder, the setups it uses |
| `profiles/<name>/config/` | The profile's own values on top of the setups (`common.lua`, `<setup>.lua`) and `local.lua` |
| `profiles/<name>/device/` | Files copied to the device as they are |
| `profiles/<name>/vendor.lock` | Pinned plugins for that device |
| `profiles/<name>/plugins.lua` | Plugin catalog for the picker (`kindle-pw3`; other profiles list `KK_PLUGINS` in `profile.sh`) |
| `profiles/<name>/tests/` | Profile unit specs, e2e run, device settings snapshot |

`tools/apply.lua` merges, per KOReader folder, the setups listed in
`profile.lua` in order, then the profile's `config/common.lua` and
`config/<setup>.lua` (values chosen on that device, like the PW3's 0-24
frontlight scale). A new device: a profile with a platform line in `profile.sh`
and a setup list in `profile.lua`.

For `kindle-pw3`: `device/` has the launchers and user patches; `tests/e2e` runs
headless desktop KOReader + ZenOS: kids, PIN, adult, kids again.

## Use

```sh
./deploy.sh kindle-pw3 --check    # what would change on the plugged-in Kindle
./deploy.sh kindle-pw3            # back up, install, check, eject (close KOReader first)
busted                            # unit tests, all profiles
./tools/lint.sh                   # luacheck like CI (hint if it cannot run)
./profiles/kindle-pw3/tests/e2e/run.sh   # desktop end-to-end run, screenshots in .cache/e2e/out
./tools/preview.sh kindle-pw3 kids       # try it yourself on the PC (any profile, see below)
```

Backups go to `~/kindle-backups/` for `kindle-pw3` (set `KK_BACKUP_DIR` to change).

### The installer in Rust (`installer/`)

One program for Linux, macOS and Windows that will replace `deploy.sh` step by step. So far
it only has `--check`, which never writes to the reader:

```sh
cargo run --release --manifest-path installer/Cargo.toml -- kobo-sage --check
./installer/tests/compare.sh   # the same output as deploy.sh --check, for every profile
```

It reads the plain `KK_*` values of `profile.sh` and `platform.sh`, and runs `tools/apply.lua`
and `tools/plugins.lua` unchanged in a built-in LuaJIT. On Windows set `KK_ROOT` to the
reader's drive. `--pick`, `--with` and `--without` are only in `deploy.sh`.

### Trying a change on the PC first

`tools/preview.sh <profile> [mode]` opens the real desktop KOReader (same version
as the device) in a window at the device's screen shape. It takes the settings
from the newest backup of that profile (`~/kindle-backups/`, `~/kobo-backups/`), so
it starts like the device does now, deploys the current tree on top into a fake
device root and adds test books. Nothing touches the device; files live in
`.cache/preview/`. The settings taken from a backup are cached in
`.cache/preview-seed/` (a Kobo backup is the whole library, so the first run reads
it for a few minutes).

```sh
./tools/preview.sh kindle-pw3 kids   # adult (default) or kids; the PIN is the one from the backup
./tools/preview.sh kobo-sage         # our home screen + Ink Away as on the Sage
```

- `KK_PREVIEW_BOOKS=~/Books ./tools/preview.sh kobo-sage` uses your own books.
- `KK_PREVIEW_FULL=1` opens it at full device size (PW3 1072x1448, Sage
  1440x1920); default is half size, same layout.
- `KK_PREVIEW_NO_BACKUP=1` uses the test snapshot instead of the newest backup.
- A new profile needs a `profiles/<name>/preview.sh` hook (screen size, device
  root, which backup files to take, test books); see the top of `tools/preview.sh`.
- Still needs the device: e-ink refresh, the device's own UI and USB, Wi-Fi,
  frontlight, battery, the sleep screen, real touch and the pen.

### Home screen (`kkhome`)

One home screen for every device: clock, the last three books and a row of apps,
with a page for the library and one for all apps. It lies on top of KOReader's own
file manager, which shows the folders, and does not need ZenOS. The setup `home` switches
it on, and `KK_OWN_PLUGINS` in `profile.sh` installs it: on `kobo-sage` and `pocketbook-628` so far.

```sh
./plugins/kkhome.koplugin/tests/run.sh kobo-sage          # click test, screenshots in .cache/home-kobo-sage-*/out
./plugins/kkhome.koplugin/tests/run.sh kobo-sage fuzz-7   # 45 s of random touches, any number is a new run (needs bwrap)
./plugins/kkhome.koplugin/tests/run.sh kobo-sage --open   # try it in a window (also kindle-pw3, pocketbook-628)
```

- A tap or swipe down at the top opens a panel: Wi-Fi, night mode, sleep, KOReader's
  settings, brightness and warmth. It shows only what the device has. In a book it opens
  from the whole top edge too, and adds "Home" to close the book, Contents, Bookmarks,
  Search, Menu (KOReader's menu) and Gestures (KOReader's list of what each gesture does).
  The action "Quick panel" opens it from a gesture.
- Gestures set for the library in KOReader's gesture manager, such as corner taps, work on
  the home screen and the apps page too. A button or cover under the finger goes first.
- "Library" shows the covers of all books in the library folder and its subfolders, sorted
  by title, author, last read or newest, and filtered by reading status. Swipe or use the
  page buttons to turn the page; a long press opens KOReader's menu for a book. "Folders"
  goes to the file manager.
- A tap in the library opens the page of the book: facts, description, status and a button
  to read it. On the home screen a tap opens the book itself, a long press its page.
- "Authors" and "Series" list the same books. An author's books show in KOReader's search
  results view, in the display mode set there.
- All three need the CoverBrowser plugin, which reads covers and metadata. New books are
  read in the background.
- Folders such as News can be tiles too: setting `kkhome.folders` (see `apps.lua`).
- Brightness, warmth and night mode can change by the clock: setting `kkhome.light` (see
  `light.lua`). A level you set by hand stays until the next change.
- `apps.lua` lists the apps. An app shows up only when its plugin is installed.
- Four tiles fit on the home screen. Hold a tile, there or on the apps page, to take it off or
  put it on; a free place shows "Add". The setting behind it: `kkhome = { row = { "sudoku", "notes" } }`.
- "Read today" and "Days in a row" are tiles with a number from KOReader's statistics. They are
  on the home screen only when you add them.
- Sizes and text rules are in `model.lua`, with unit tests in `tests/model_spec.lua`.

### Emulated Kindle (kindle-pw3)

`tools/emulator.sh` runs the kindle-pw3 deploy on the PW3's own firmware (5.16.2.1.1)
in [eink-emulator](https://github.com/katadelos/eink-emulator), a QEMU machine. It
covers what the preview cannot: the launchers in the Kindle Library, the start next
to the Kindle UI, sleep and wake, real taps, Wi-Fi. Manual only, not in CI: it needs
Amazon's firmware, its own QEMU build and a few minutes per run.

Setup, once (about 2 GB; needs the [KindleTool](https://github.com/NiLuJe/KindleTool)
binary on `PATH`; with nettle 4.0, first drop the size argument from its `md5_digest`
and `sha256_digest` calls):

```sh
git clone https://github.com/katadelos/eink-emulator ~/Projects/eink-emulator
cd ~/Projects/eink-emulator
git config submodule.qemu.url https://github.com/katadelos/qemu.git
./eink create pw3 --model kindle-paperwhite-3 --firmware 5.16.2.1.1 --jbsh --no-opkg
```

Then, with `start` in its own terminal (the first boot also runs the jailbreak):

```sh
./tools/emulator.sh start
./tools/emulator.sh push             # deploy the current tree, about 5 minutes
./tools/emulator.sh tap 822 1392     # the Kindle's Library tab
./tools/emulator.sh shot out.png
```

- The emulated touch panel can stop after a sleep and wake. Taps then do nothing
  until `./tools/emulator.sh ssh reboot`.
- Taps only, no swipes. Not real: e-ink refresh, battery, light, speed.

### Picking plugins (kindle-pw3)

```sh
./deploy.sh kindle-pw3 --pick                    # numbered list, a number switches a plugin on/off
./deploy.sh kindle-pw3 --with storefront --without sudokuplus
```

The choice is saved as `plugins = { ... }` in `config/local.lua`; with no
`plugins` key the catalog defaults apply. `--check` also prints the plugin plan
(install, update, keep, disable, skip). `plugins.lua` lists each plugin:

- `required` plugins (ZenOS) are always installed and not in the picker.
- `modes`: the setups a plugin runs in. It is in `plugins_disabled` in every
  other setup, so Sudoku+ and Storefront never run in kids mode.
- `owner = "pinned"`: deploy.sh installs the zip from `vendor.lock` and
  reinstalls it when the pin changes (stamp `.kk-sha256`).
- `owner = "device"`: deploy.sh installs it once when the folder is missing
  (stamp `.kk-owner`) and then never touches it. Updates come from Storefront on
  the device.
- Unpicking a plugin disables it in all setups. Its folder and settings stay.
- `config`: changes to a setup's config made only when the plugin is picked
  (the Sudoku Controls button).

Storefront (adult, device-owned, default on) opens from the Tools menu. It can
install and update other plugins on the device.

Do not install or update ZenOS or Sudoku+ in Storefront: deploy.sh pins them.
Storefront matches installed plugins to its catalog by name, and the ZenOS
folder (`zenos.koplugin`) does not match its catalog name (`zen-os`), so it
shows ZenOS as not installed. Storefront has no way to hold a version. A
wrong tap is undone by the next deploy, which puts the pinned version back.

## How the kindle-pw3 modes work

- `documents/Books.sh` and `documents/Kids Books.sh` point `KO_HOME` at the
  symlink `/var/tmp/ko-active` (adult `koreader/`, kids `koreader-kids/`).
- `2-mode-switch.lua` adds the `ko_mode_kids` / `ko_mode_adult` actions. Kids to
  adult and Exit in kids mode ask for the PIN in `koreader/kids-pin.txt` on a
  shuffled keypad. Switching writes `ko-active.next` and restarts KOReader.
- `9-mode-switch-exit.lua` re-points the symlink after KOReader saved its
  settings, so nothing is written into the wrong setup.
- Kids: two-finger swipe up opens the PIN pad. Adult: Kids button in Controls.
- Libraries: adult home is `documents/Books`, kids home is `documents/Books/Kids`.
  The kids folder sits inside the adult one, so the adult Library tab shows it.
  ZenOS `additional_home_dirs` does not add folders to the home listing.
  `deploy.sh` moves an old `documents/Kids` into `Books/` once.
- Sleep screen (both): `owner_message` in `config/local.lua` (for example name
  and phone) shows near the bottom of the sleep screen. Not set: no change.
- Bedtime (kids): `2-kids-bedtime.lua` covers the screen with "Good night!"
  between `kk_bedtime.from` and `.to` in `setups/kids.lua` (21:00-07:00) and
  blocks all taps. The Parent button asks for the PIN, which unlocks until that
  bedtime ends. Checked every 30 s and logged as `kk-bedtime:`.
- Stars (kids): `2-kids-stars.lua` gives one star per 15 minutes of reading
  (sum of `page_stat_data.duration` in the statistics DB plus the open book's
  unsaved time, checked every 60 s) with a 2 s toast, and 5 stars per finished
  book with a full-screen big star. `end_document_auto_mark` marks a book
  finished on its last page. No daily cap, never reset: the total lives in
  `kk_stars` in `settings.reader.lua`, and a smaller DB total takes no stars
  away. The ZenOS status bar shows it (item `kk_stars`). Logged as `kk-stars:`.
  The kids sleep screen shows the total and "Good night!" (kids
  `screensaver_type = "readingprogress"`; the patch answers the core's
  request for the stats widget with the star page).
- Reader (adult): to leave a book, swipe down from the top edge and tap Home.
- Dictionary (adult): FreeDict English-Polish and Polish-English StarDict packs
  (`vendor.lock`) in `koreader/data/dict`. Hold a word to look it up. Kids mode
  has no dictionary (word selection is off there).
- Reading stats (adult): a "Progress" button in ZenOS Controls (ZenOS built-in
  `stats_progress`) shows reading time for today, the last 7 days and the book.
- Highlights (adult): KOReader's exporter writes Markdown. In a book: menu >
  Export highlights. Files land in `koreader/clipboard/` (copy them over USB).
- News (adult): KOReader's News downloader (Tools > News downloader > Sync
  news feeds, needs Wi-Fi) saves articles as EPUBs into `documents/News`,
  which the News tab on the home screen opens (outside `Books`, so the Library
  does not list them). The feed list is `news_feeds` in
  `config/local.lua`; `deploy.sh` writes it to `documents/News/feed_config.lua`
  (edit `local.lua`, not that file). Off in kids mode.
- Help (adult): `device/documents/Books/Pomoc - Help.html` (Polish and English),
  copied into the library on every deploy. Edit it there.
- Font (both): new books open in Readerly R (installed by `setups/font`, Bookerly-like,
  full Polish). Books already opened keep their font.
- Battery (both setups, `setups/battery.lua`): warning at 15% while reading
  (KOReader's device status alarm), sleep after 10 idle minutes, Wi-Fi off
  when idle (`auto_disable_wifi`).
- Statistics: `1-statistics-db.lua` fixes a setup whose settings say the stats DB
  exists (`statistics.convert_to_db`) while the file is missing or empty. It
  clears the flag so the plugin creates a fresh DB instead of showing "Cannot
  open database" (logs `kk-statistics:`).

## After a kindle-pw3 deploy

Wait for the Kindle home screen after unplugging before tapping Books. The
Kindle home app (KPPMainApp) segfaults when a launcher stops the framework on
this firmware; this is harmless, and `deploy.sh` deletes the
`KPPMainAppV2_*_crash_*` files (.txt, .tgz, .sdr) it leaves in the library.
`2-start-refresh.lua` fixes a white start screen (only the status bar shows).
On the first start after USB the Kindle UI paints over KOReader while it shuts
down, so the patch watches its processes for 30 s and repaints 1 s after one
exits. It also asks ZenOS to redraw its home page once it is the top window
(ZenOS skips that redraw while another window is on top). It logs `kk-start:`
lines to `koreader/crash.log`.

The unit tests and the e2e start from a snapshot of the Kindle's settings in
`profiles/kindle-pw3/tests/fixtures/current`. Refresh it from the backup a deploy
made, then commit it with the change it belongs to:

```sh
luajit profiles/kindle-pw3/tests/snapshot.lua ~/kindle-backups/<newest>.tgz
git diff profiles/kindle-pw3/tests/fixtures   # read it: the repo is public
```

It copies only the 6 settings files the tests read, puts the placeholder OPDS URL
back, points `lastfile`/`lastdir` at test books and writes nothing if any other
URL is left. The backup is taken before a deploy, so the snapshot is the Kindle
before that deploy.

## kobo-sage

Kobo Sage (firmware 4.38): KOReader next to Kobo's own software, started
from NickelMenu, with Ink Away for writing in books with a pen. Steps follow the
KOReader wiki, "Alternative Manual Installation Method based on NickelMenu":

- NickelMenu `KoboRoot.tgz` goes to `.kobo/`; Kobo installs it on the next
  restart after eject. `.adds/nm/koreader` adds KOReader to the main menu.
  These Kobo steps live in `platforms/kobo/platform.sh`.
- Our own home screen (`kkhome`, see above), with News and Files (the whole storage, with
  Kobo's notebook and export folders) as tiles. Tiles picked on the Kobo stay after a deploy.
- A deploy removes ZenOS of older deploys, with its settings and icons
  (`setups/home/install.sh`). They are in the backup made just before. Its fonts stay.
- Manga reads online through Rakuyomi. Its Kindle build is the one for Kobo.
- App Store installs more plugins on the Kobo; deploys leave those alone. App Store and
  Updates Manager can also update the plugins in `vendor.lock`, but the next deploy puts
  the pinned versions back, so raise the pins there too.
- Books come from OPDS in KOReader into `Books/`.
  The NickelMenu item "Rescan books" makes Kobo's own software list new downloads.
  Add your server once on the Kobo in the OPDS catalog list. KOReader downloads EPUB; it does not offer files that
  the server labels as KEPUB (`application/kepub+zip`).
- `koreader-kobo` (not `kobov5`: the Sage runs the 4.x line) unzips into
  `.adds/`, over the old copy, so settings stay.
- `ExcludeSyncFolders` is added to `.kobo/Kobo/Kobo eReader.conf` once, so Kobo
  does not list KOReader's files as books.
- While reading: Polish-English and English-Polish dictionaries (hold a word). To
  leave a book, swipe down from the top edge and tap Home.
- `Books/` has English, Polish and Other folders. An OPDS download goes to the folder
  that "Change folder" in the download window last picked; a deploy sets it back to `Books/`.
- Light by the clock, 07:00 and 21:00 (the Sage has no light sensor): brightness 12 and 6
  of 100, warmth 0 and 6 of 10, in `config/adult.lua`. A deploy puts these values back.
- The screen turns by itself between the two upright positions, so the page buttons can be on
  the left or on the right. Settings > Screen > Rotation turns it sideways by hand.
- Also the shared `font`, `battery`, `highlights` and `news` setups; news is saved in `News/`.
- Ink Away: palm rejection on, a finger scrolls and turns pages (`setups/pen.lua`).
- Archives install again only when their pinned hash changes (`.adds/kk/*.sha256`).
- The backup is the whole storage except the cover cache, so Kobo's own
  annotations (`.kobo/KoboReader.sqlite`, `markups/`) are in it. Backups go to `~/kobo-backups/`.

```sh
./deploy.sh kobo-sage --check
./deploy.sh kobo-sage
./profiles/kobo-sage/tests/e2e/run.sh   # fake Kobo root + desktop KOReader with Ink Away
```

## pocketbook-628

PocketBook Touch Lux 5 (PB628): KOReader with our own home screen (`kkhome`). Not tried on a
real device yet. Steps follow the KOReader wiki, "Installation on PocketBook devices":

- `koreader-pocketbook` unzips `applications/` and `system/` over the storage root.
  KOReader then shows under Apps. These steps live in `platforms/pocketbook/platform.sh`.
- The USB label is not known yet, so mount the reader (PC Link mode) and give its
  folder in `KK_ROOT`. deploy.sh does not eject it then.
- The Library lists the whole storage without `applications` and `system`; OPDS
  downloads go to `Books/`.
- KOReader cannot suspend a PocketBook: no Sleep button in the panel, and the idle timer of the `battery` setup does nothing.
- The backup is `applications/` and `system/`, in `~/pocketbook-backups/`. No books.
- No kids mode, news or dictionaries yet (#75).

```sh
KK_ROOT=/run/media/$USER/<label> ./deploy.sh pocketbook-628 --check
KK_ROOT=/run/media/$USER/<label> ./deploy.sh pocketbook-628
./profiles/pocketbook-628/tests/e2e/run.sh   # fake PocketBook root + desktop KOReader
```

## Private files (not in git)

- `profiles/<name>/config/local.lua`: OPDS URL and the plugin choice, copy from `local.example.lua` next to it.
- `koreader/kids-pin.txt`: the PIN digits.
- `koreader/owner.txt`: owner name and phone for the sleep screen (planned).

## Backlog

Planned:

- Kids: no accidental taps, kids sleep screen.
- Adult: PL/EN dictionary, nicer fonts, reading stats screen, highlights export, Sudoku+ tuning (Hard, auto-notes off, continue shortcut).
- Device: owner sleep screen from `koreader/owner.txt`, help card in Polish and English.
- OPDS server: new-books shelf and Calibre-Web sync.

kobo-sage (later, not a priority):

- Kids mode as on the Kindle (#11): Kids button in ZenOS quick settings, locked kids setup, PIN pad. Launchers become NickelMenu items instead of KUAL scripts. Open questions: who uses it, where the kids' books come from (a `Books/Kids` folder, or a shelf), and which PIN (device only).
- Brightness schedule: the Kindle values (10/3) are on a 0-24 scale; pick Kobo values (0-100).
