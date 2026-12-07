# Setups

Device-neutral KOReader settings. A profile lists, per KOReader folder, the
setups it uses (`profiles/<name>/profile.lua`). `tools/apply.lua` merges them
in that order, then the profile's own `config/common.lua` and
`config/<setup>.lua`.

Each file gets two values and returns a spec in the same form as a profile's
`config/*.lua` (`reader`, `gestures`, `gestures_whole`, `zenos`, `news`):

```lua
local dev, private = ...
-- dev:     the profile's device paths (profile.lua `device`): books, news
-- private: the profile's config/local.lua (git-ignored), {} when missing
```

| Setup | What | Used by |
|---|---|---|
| `base` | File manager start, home folder locked, one ZenOS, night mode at 21:00 | all |
| `adult` | Library at `dev.books`, reading gestures, OPDS from `private.opds_url` | kindle-pw3, kobo-sage |
| `kids` | ZenOS lockdown, books tab only, bedtime 21:00-07:00, PIN gesture, stars on the sleep screen | kindle-pw3 |
| `owner` | `private.owner_message` near the bottom of the sleep screen | kindle-pw3 |
| `font` | Readerly R as the default book font | kindle-pw3 |
| `battery` | Battery warning at 15 %, sleep after 10 idle minutes, Wi-Fi off when idle | kindle-pw3 |
| `highlights` | Highlights export as Markdown | kindle-pw3 |
| `news` | News downloader into `dev.news`, a News tab in ZenOS | kindle-pw3 |
| `pen` | Ink Away palm rejection, a finger scrolls | kobo-sage |

The kids setup needs the kindle-pw3 patches (mode switch, PIN pad, bedtime,
stars), which still live in `profiles/kindle-pw3/device/patches/`.
