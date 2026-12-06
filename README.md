# kindle-kit

Tested, scripted KOReader setups for e-readers, one profile per device.

| Profile | Device |
|---|---|
| `kindle-pw3` | Friend's jailbroken Kindle Paperwhite 3: an adult mode and a locked kids mode, both on ZenOS, switched in the app with a PIN |

## Layout

| Path | What |
|---|---|
| `deploy.sh <profile>` | Back up, install, apply, check, eject |
| `tools/apply.lua` | Merge a profile's `config/` into a device root; `--check` lists changes only |
| `tools/fetch.sh` | Download pinned files from a `vendor.lock` into `.cache/` |
| `lib/kk/` | Shared Lua library (settings load, merge, diff, save) |
| `vendor.lock` | Shared test tools: desktop KOReader for the e2e runs |
| `tests/unit` | busted specs for the shared code |
| `profiles/<name>/profile.sh` | Device label, KOReader folder, plugins, backup list, install and check steps |
| `profiles/<name>/profile.lua` | Setups and settings files that `apply.lua` merges |
| `profiles/<name>/config/` | Wanted settings per setup, merged into the device files |
| `profiles/<name>/device/` | Files copied to the device as they are |
| `profiles/<name>/vendor.lock` | Pinned plugins for that device |
| `profiles/<name>/tests/` | Profile unit specs, e2e run, device settings snapshot |

For `kindle-pw3`: `config/` has `common`, `adult`, `kids`; `device/` has the
launchers and user patches; `tests/e2e` runs headless desktop KOReader + ZenOS:
kids, PIN, adult, kids again.

## Use

```sh
./deploy.sh kindle-pw3 --check    # what would change on the plugged-in Kindle
./deploy.sh kindle-pw3            # back up, install, check, eject (close KOReader first)
busted                            # unit tests, all profiles
./profiles/kindle-pw3/tests/e2e/run.sh   # desktop end-to-end run, screenshots in .cache/e2e/out
```

Backups go to `~/kindle-backups/` for `kindle-pw3` (set `KK_BACKUP_DIR` to change).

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
- Bedtime (kids): `2-kids-bedtime.lua` covers the screen with "Good night!"
  between `kk_bedtime.from` and `.to` in `config/kids.lua` (21:00-07:00) and
  blocks all taps. The Parent button asks for the PIN, which unlocks until that
  bedtime ends. Checked every 30 s and logged as `kk-bedtime:`.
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

## Private files (not in git)

- `profiles/kindle-pw3/config/local.lua`: homelab URLs, copy from `local.example.lua` next to it.
- `koreader/kids-pin.txt`: the PIN digits.
- `koreader/owner.txt`: owner name and phone for the sleep screen (planned).

## Backlog

Planned:

- Kids: reading stars (1 per 15 min + big star per finished book), finished "Read!" badge, no accidental taps, kids sleep screen.
- Adult: PL/EN dictionary, nicer fonts, reading stats screen, highlights export, Sudoku+ tuning (Hard, auto-notes off, continue shortcut).
- Device: owner sleep screen from `koreader/owner.txt`, battery saver, battery warning at 15%, help card in Polish and English.
- Homelab: new-books shelf and Calibre-Web sync, after the Calibre-Web-NextGen migration (separate project).
- News (adult): 3-5 RSS feeds via KOReader News downloader or ZenOS QuickRSS; a Controls button downloads into a News folder and turns Wi-Fi off. Feed list is private (config/local.lua).
