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
| `tests/fixtures/current` | Snapshot of the device settings (no books, no secrets) |

## Use

```sh
./deploy.sh --check     # what would change on the plugged-in Kindle
./deploy.sh             # back up, install, check, eject (close KOReader first)
busted                  # unit tests
./tests/e2e/run.sh      # desktop end-to-end run, screenshots in .cache/e2e/out
```

Backups go to `~/Projects/research/kindle/backups/` (`KK_BACKUP_DIR`).

## How the modes work

- `documents/Books.sh` and `documents/Kids Books.sh` point `KO_HOME` at the
  symlink `/var/tmp/ko-active` (adult `koreader/`, kids `koreader-kids/`).
- `2-mode-switch.lua` adds the `ko_mode_kids` / `ko_mode_adult` actions. Kids to
  adult and Exit in kids mode ask for the PIN in `koreader/kids-pin.txt` on a
  shuffled keypad. Switching writes `ko-active.next` and restarts KOReader.
- `9-mode-switch-exit.lua` re-points the symlink after KOReader saved its
  settings, so nothing is written into the wrong setup.
- Kids: two-finger swipe up opens the PIN pad. Adult: Kids button in Controls.

## Private files on the device (not in git)

- `koreader/kids-pin.txt`: the PIN digits.
- `koreader/owner.txt`: owner name and phone for the sleep screen (planned).

## Backlog

Picked by the user on 2026-12-06:

- Kids: bedtime lock 21:00-07:00 (PIN passes), reading stars (1 per 15 min + big star per finished book), finished "Read!" badge, no accidental taps, kids sleep screen.
- Adult: PL/EN dictionary, nicer fonts, reading stats screen, highlights export, Sudoku+ tuning (Hard, auto-notes off, continue shortcut).
- Device: owner sleep screen from `koreader/owner.txt`, battery saver, battery warning at 15%, help card in Polish and English.
- Homelab: new-books shelf and Calibre-Web sync, after the Calibre-Web-NextGen migration (separate project, start prompt in `~/Projects/handoffs/2026-12-06-cwng-migration-start.md`).
- News for a pharmacist (adult): 3-5 feeds through KOReader News downloader or ZenOS QuickRSS, a Controls button that downloads into a News folder and turns Wi-Fi off. Candidates, feeds not yet checked: mgr.farm, Rynek Zdrowia (pharmacy), Puls Medycyny, GIF decisions, NIA; English: The Pharmaceutical Journal, EMA news, FDA Drug Safety Communications, STAT News, Fierce Pharma. Ask her which sites she reads; mix in 1-2 non-work feeds.
- Bug: fresh setups get a 0-byte `settings/statistics.sqlite3`; the statistics plugin then fails ("no such table: page_stat"). Check the kids setup on the device; needed for stars and stats.
