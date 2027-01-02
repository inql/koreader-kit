# Setups

Device-neutral KOReader options. A profile lists, per KOReader folder, the
setups it uses (`profiles/<name>/profile.lua`). `tools/apply.lua` merges them
in that order, then the profile's own `config/common.lua` and
`config/<setup>.lua`.

`setups/<name>.lua` holds the settings. It gets two values and returns a spec in the same form as a profile's
`config/*.lua` (`reader`, `gestures`, `gestures_whole`, `zenos`, `news`):

```lua
local dev, private = ...
-- dev:     the profile's device paths (profile.lua `device`): books, news, files
-- private: the profile's config/local.lua (git-ignored), {} when missing
```

A setup can also have a folder, `setups/<name>/`, with any of:

- `patches/*.lua`: copied into `patches/` of each KOReader folder that uses the setup.
- `install.sh`: sourced by `deploy.sh` for each KOReader folder that uses the setup.
  `$K` is the mounted device, `$D` the KOReader folder relative to it, and
  `$(device_dir news)` the mounted path of `news` from the profile's `device` table.
- `vendor.lock`: pinned downloads for `install.sh`, fetched only when the setup is used.

Taking a setup out of `profile.lua` does not undo it on a device: settings, patches
and files from earlier deploys stay.

| Setup | What | Used by |
|---|---|---|
| `base` | File manager start, home folder locked, no quickstart | all |
| `home` | Our own home screen (`plugins/kkhome.koplugin`): News and Files tiles; removes ZenOS | kobo-sage, pocketbook-628 |
| `zenos` | ZenOS home screen with night mode at 21:00 | kindle-pw3 |
| `zenos-library` | ZenOS for adults: OPDS from `private.opds_url`, Controls buttons, News tab | kindle-pw3 |
| `adult` | Library at `dev.books`, reading gestures | all |
| `kids` | ZenOS lockdown, books tab only, bedtime 21:00-07:00, PIN gesture, stars on the sleep screen | kindle-pw3 |
| `owner` | `private.owner_message` near the bottom of the sleep screen | kindle-pw3 |
| `font` | Readerly R as the default book font, with its files | all |
| `battery` | Battery warning at 15 %, sleep after 10 idle minutes, Wi-Fi off when idle | all |
| `highlights` | Highlights export as Markdown | all |
| `dictionary` | Polish-English and English-Polish dictionaries | kindle-pw3, kobo-sage |
| `news` | News downloader into `dev.news` | kindle-pw3, kobo-sage |
| `pen` | Ink Away palm rejection, a finger scrolls | kobo-sage |

The kids setup needs the PIN pad and mode switch, which only the Kindle has so far
(`profiles/kindle-pw3/device/patches/2-mode-switch.lua` and the launchers).
