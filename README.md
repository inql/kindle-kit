# kindle-kit

A friendly, safe KOReader setup for a jailbroken Kindle Paperwhite 3: an adult
mode and a locked kids mode, both on ZenOS, switched in the app with a PIN.

## Layout

| Path | What |
|---|---|
| `device/` | Files copied to the Kindle as they are: launchers, user patches, `koreader/kk/` Lua library |
| `config/` | Wanted settings per setup (`common`, `adult`, `kids`), merged into the device files |
| `tools/apply.lua` | Merge `config/` into a Kindle root; `--check` lists changes only |
| `tools/fetch.sh` | Download pinned ZenOS, Sudoku+ and desktop KOReader from `vendor.lock` |
| `deploy.sh` | Back up, install, apply, check, eject |
| `tests/unit` | busted specs (pure Lua) |
| `tests/e2e` | Headless desktop KOReader + ZenOS: kids, PIN, adult, kids again |
| `tests/fixtures/current` | Device settings snapshot, private values replaced with examples |

## Use

```sh
./deploy.sh --check     # what would change on the plugged-in Kindle
./deploy.sh             # back up, install, check, eject (close KOReader first)
busted                  # unit tests
./tests/e2e/run.sh      # desktop end-to-end run, screenshots in .cache/e2e/out
```

Backups go to `~/kindle-backups/` (set `KK_BACKUP_DIR` to change).

## How the modes work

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

## After a deploy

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

- `config/local.lua`: homelab URLs, copy from `config/local.example.lua`.
- `koreader/kids-pin.txt`: the PIN digits.
- `koreader/owner.txt`: owner name and phone for the sleep screen (planned).

## Backlog

Planned:

- Kids: bedtime lock 21:00-07:00 (PIN passes), reading stars (1 per 15 min + big star per finished book), finished "Read!" badge, no accidental taps, kids sleep screen.
- Adult: PL/EN dictionary, nicer fonts, reading stats screen, highlights export, Sudoku+ tuning (Hard, auto-notes off, continue shortcut).
- Device: owner sleep screen from `koreader/owner.txt`, battery saver, battery warning at 15%, help card in Polish and English.
- Homelab: new-books shelf and Calibre-Web sync, after the Calibre-Web-NextGen migration (separate project).
- News (adult): 3-5 RSS feeds via KOReader News downloader or ZenOS QuickRSS; a Controls button downloads into a News folder and turns Wi-Fi off. Feed list is private (config/local.lua).
- Bug: fresh setups get a 0-byte `settings/statistics.sqlite3`; the statistics plugin then fails ("no such table: page_stat"). Check the kids setup on the device; needed for stars and stats.
