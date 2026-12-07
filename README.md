# koreader-kit

Tested, scripted KOReader setups for e-readers, one profile per device.

| Profile | Device |
|---|---|
| `kindle-pw3` | Jailbroken Kindle Paperwhite 3: an adult mode and a locked kids mode, both on ZenOS, switched in the app with a PIN |
| `kobo-sage` | Kobo Sage: KOReader + NickelMenu next to Kobo's software, Ink Away pen plugin with palm rejection |

## Layout

| Path | What |
|---|---|
| `deploy.sh <profile>` | Back up, install, apply, check, eject |
| `tools/apply.lua` | Merge a profile's setups into a device root; `--check` lists changes only |
| `tools/fetch.sh` | Download pinned files from a `vendor.lock` into `.cache/` |
| `tools/plugins.lua` | Plugin catalog: validate, resolve the user's choice, plan per setup |
| `lib/kk/` | Shared Lua library (settings load, merge, diff, save) |
| `vendor.lock` | Shared test tools: desktop KOReader for the e2e runs |
| `tests/unit` | busted specs for the shared code |
| `platforms/<kindle\|kobo>/platform.sh` | USB label, KOReader folder, backup folder, install steps every device of that kind needs |
| `setups/<name>.lua` | Device-neutral settings: `base`, `adult`, `kids`, `owner`, `font`, `battery`, `highlights`, `news`, `pen` (see `setups/README.md`) |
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
./tools/preview.sh kobo-sage         # ZenOS + Ink Away as on the Sage
```

- `KK_PREVIEW_BOOKS=~/Books ./tools/preview.sh kobo-sage` uses your own books.
- `KK_PREVIEW_FULL=1` opens it at full device size (PW3 1072x1448, Sage
  1440x1920); default is half size, same layout.
- `KK_PREVIEW_NO_BACKUP=1` uses the test snapshot instead of the newest backup.
- A new profile needs a `profiles/<name>/preview.sh` hook (screen size, device
  root, which backup files to take, test books); see the top of `tools/preview.sh`.
- Still needs the device: e-ink refresh, the device's own UI and USB, Wi-Fi,
  frontlight, battery, the sleep screen, real touch and the pen. On the Kobo the
  Kobo library (kobo.koplugin) is empty, as the fake root has no Kobo database.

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
- Reader (adult): `adult/2-reader-back.lua` shows a "‹ Library" button at the
  top left; a tap closes the book and opens the library.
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
- Font (both): new books open in Readerly R (ships with KOReader, Bookerly-like,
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
- `koreader-kobo` (not `kobov5`: the Sage runs the 4.x line) unzips into
  `.adds/`, over the old copy, so settings stay.
- `ExcludeSyncFolders` is added to `.kobo/Kobo/Kobo eReader.conf` once, so Kobo
  does not list KOReader's files as books.
- Ink Away: palm rejection on, a finger scrolls and turns pages (`setups/pen.lua`).
- Archives install again only when their pinned hash changes (`.adds/kk/*.sha256`).
- The backup is the whole storage except the cover cache, so Kobo's own
  annotations (`.kobo/KoboReader.sqlite`, `markups/`) are in it. Backups go to `~/kobo-backups/`.

```sh
./deploy.sh kobo-sage --check
./deploy.sh kobo-sage
./profiles/kobo-sage/tests/e2e/run.sh   # fake Kobo root + desktop KOReader with Ink Away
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

- Kids mode as on the Kindle (#11): Kids button in ZenOS quick settings, locked kids setup, PIN pad. Launchers become NickelMenu items instead of KUAL scripts. Open questions: who uses it, where the kids' books come from (Kobo books arrive by Komga/Calibre-Web sync into `.kobo/kepub` with no folders: a real `Kids/` folder, or a shelf), and which PIN (device only).
- Check whether kobo.koplugin's books appear in ZenOS Authors/Series/Home, not only in the Kobo Library folder. If not, register them through ZenOS `common/book_sources.lua`.
- Brightness schedule: the Kindle values (10/3) are on a 0-24 scale; pick Kobo values (0-100).
