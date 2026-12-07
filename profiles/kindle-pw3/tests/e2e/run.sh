#!/bin/sh
# Headless desktop KOReader + ZenOS with both setups: kids -> PIN -> adult -> kids.
# Screenshots and log land in .cache/e2e/out. Needs: luajit, unzip, xz, zip.
set -eu
REPO=$(cd "$(dirname "$0")/../../../.." && pwd)
T=profiles/kindle-pw3/tests
cd "$REPO"
./tools/fetch.sh >/dev/null
E=$REPO/.cache/e2e
rm -rf "$E"; mkdir -p "$E/root" "$E/out" "$E/tar"
ROOT=$E/root
PIN=4826

tar -xJf .cache/koreader-linux-x86_64.tar.xz -C "$E/tar"
mv "$E/tar/lib/koreader" "$ROOT/koreader"
# The desktop build thinks it is a Kobo when /usr/bin/hwdetect exists (CachyOS).
sed -i 's| or lfs.attributes("/usr/bin/hwdetect.sh") or lfs.attributes("/usr/bin/hwdetect")||' \
    "$ROOT/koreader/frontend/device.lua"

cp -r $T/fixtures/current/. "$ROOT/"
mkdir -p "$ROOT/documents/Books/Fiction" "$ROOT/documents/Kids"
sh $T/e2e/make_epub.sh "$ROOT/documents/Books/Fiction/Adult Test Book - Tester.epub" "Adult Test Book"
sh $T/e2e/make_epub.sh "$ROOT/documents/Kids/Kids Book One - Tester.epub" "Kids Book One"
sh $T/e2e/make_epub.sh "$ROOT/documents/Kids/Kids Book Two - Tester.epub" "Kids Book Two"
mkdir -p "$ROOT/documents/News/Feed"
sh $T/e2e/make_epub.sh "$ROOT/documents/News/Feed/News Item - Tester.epub" "News Item"
echo "$PIN" > "$ROOT/koreader/kids-pin.txt"

DUMP="$ROOT/documents/KPPMainAppV2_1_test_crash_Dec_06_15.09.03_2026.txt"
echo dump > "$DUMP"; echo dump > "${DUMP%.txt}.tgz"; mkdir -p "${DUMP%.txt}.sdr"
# Plugin choice: Storefront in, Sudoku+ out, saved in a test local.lua.
export KK_LOCAL=$E/local.lua
printf 'return {\n    owner_message = "If found: Test Owner 000",\n    news_feeds = { { "https://example.org/feed/", limit = 1 } },\n}\n' > "$KK_LOCAL"
KK_ROOT=$ROOT KK_BACKUP_DIR=$E/backup ./deploy.sh kindle-pw3 --no-eject --with storefront --without sudokuplus \
    >"$E/out/deploy.txt"
PLUG=$ROOT/koreader/plugins
echo "-- changed on the device" >> "$PLUG/storefront.koplugin/main.lua"
KK_ROOT=$ROOT KK_BACKUP_DIR=$E/backup ./deploy.sh kindle-pw3 --no-eject >"$E/out/deploy2.txt"
KK_ROOT=$ROOT ./deploy.sh kindle-pw3 --check >"$E/out/check.txt"
printf '1\n\n' | KK_ROOT=$ROOT ./deploy.sh kindle-pw3 --check --pick >"$E/out/pick.txt"
luajit tools/preview_prepare.lua "$ROOT" /mnt/us koreader koreader-kids
for d in koreader koreader-kids; do cp $T/e2e/2-zz-e2e.lua "$ROOT/$d/patches/"; done

LINK=$E/ko-active
ln -sfn "$ROOT/koreader-kids" "$LINK"
# A fake Kindle UI process that exits a few seconds after start (see 2-start-refresh).
# A script's process name is its file name (a copied coreutils sleep may refuse it).
printf '#!/bin/sh\nsleep 7\n' > "$E/blanket" && chmod +x "$E/blanket" && "$E/blanket" &
cd "$ROOT/koreader"
KO_HOME=$LINK KO_MODE_ROOT=$ROOT KO_MODE_LINK=$LINK KK_E2E_OUT=$E/out KK_E2E_PIN=$PIN \
    SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT=0x0000/0x0000 SDL_VIDEODRIVER=offscreen EMULATE_READER_W=1072 EMULATE_READER_H=1448 EMULATE_READER_DPI=300 \
    timeout 240 ./koreader.sh >"$E/out/koreader.txt" 2>&1 || true
cd "$REPO"

fail=0
check() { if grep -q -- "$1" "$E/out/log.txt"; then echo "ok   $2"; else echo "FAIL $2"; fail=1; fi; }
checkf() { if grep -q -- "$2" "$E/out/$1"; then echo "ok   $3"; else echo "FAIL $3"; fail=1; fi; }
nocheckf() { if grep -q -- "$2" "$E/out/$1"; then echo "FAIL $3"; fail=1; else echo "ok   $3"; fi; }
nocheckf log.txt "^no-button" "every scripted button press finds its button"
checkf deploy.txt "install storefront.koplugin (device)" "deploy --with installs Storefront"
if [ -f "$ROOT/koreader/data/dict/pol-eng/pol-eng.ifo" ] && [ ! -d "$ROOT/koreader-kids/data/dict/pol-eng" ]; then
    echo "ok   dictionaries installed in the adult setup only"
else
    echo "FAIL dictionaries installed in the adult setup only"; fail=1
fi
if [ -f "$PLUG/storefront.koplugin/.kk-owner" ] && [ ! -d "$PLUG/sudokuplus.koplugin" ]; then
    echo "ok   Storefront stamped device-owned, Sudoku+ not installed"
else
    echo "FAIL Storefront stamped device-owned, Sudoku+ not installed"; fail=1
fi
if grep -q 'plugins = { "zenos", "storefront" }' "$KK_LOCAL"; then echo "ok   choice saved in local.lua"
else echo "FAIL choice saved in local.lua"; fail=1; fi
nocheckf deploy2.txt "install " "second deploy installs nothing"
if awk '/"button_order"/,/},/' "$ROOT/koreader/settings/ZenOS/config.lua" | grep -q '"stats_progress"'; then
    echo "ok   Progress (stats) button in adult Controls"
else
    echo "FAIL Progress (stats) button in adult Controls"; fail=1
fi
if grep -q '"cre_font"\] = "Readerly R"' "$ROOT/koreader/settings.reader.lua" \
        && grep -q '"cre_font"\] = "Readerly R"' "$ROOT/koreader-kids/settings.reader.lua" \
        && [ -f "$ROOT/koreader/fonts/readerly/Readerly_R-Regular.ttf" ]; then
    echo "ok   default font Readerly R in both setups, font present"
else
    echo "FAIL default font Readerly R in both setups, font present"; fail=1
fi
if grep -q '"device_status_battery_threshold"\] = 15' "$ROOT/koreader/settings.reader.lua" \
        && grep -q '"auto_disable_wifi"\] = true' "$ROOT/koreader-kids/settings.reader.lua"; then
    echo "ok   battery warning and saver settings in both setups"
else
    echo "FAIL battery warning and saver settings in both setups"; fail=1
fi
if grep -q "example.org/feed" "$ROOT/documents/News/feed_config.lua" \
        && grep -q "/documents/News/" "$ROOT/koreader/settings/news_settings.lua" \
        && [ ! -f "$ROOT/koreader-kids/settings/news_settings.lua" ]; then
    echo "ok   news feeds from local.lua, adult News downloader saves into documents/News"
else
    echo "FAIL news feeds from local.lua, adult News downloader saves into documents/News"; fail=1
fi
if grep -q "changed on the device" "$PLUG/storefront.koplugin/main.lua"; then echo "ok   deploy keeps a changed device-owned plugin"
else echo "FAIL deploy keeps a changed device-owned plugin"; fail=1; fi
checkf check.txt "plugin storefront (device): keep" "--check shows the plugin plan"
checkf check.txt "plugin sudokuplus (pinned): skip" "--check: saved choice keeps Sudoku+ out"
checkf pick.txt "1 \[ \] Sudoku+" "--pick lists the optional plugins"
checkf pick.txt "plugin sudokuplus (pinned): install" "--pick switches a plugin on"
if grep -q "If found: Test Owner 000" "$ROOT/koreader/settings.reader.lua" \
        && grep -q "If found: Test Owner 000" "$ROOT/koreader-kids/settings.reader.lua"; then
    echo "ok   owner text on the sleep screen in both setups"
else
    echo "FAIL owner text on the sleep screen in both setups"; fail=1
fi
check "storefront-loaded adult true" "Storefront runs in adult"
check "storefront-loaded kids false" "Storefront is off in kids"
if awk '/"button_order"/,/},/' "$ROOT/koreader-kids/settings/ZenOS/config.lua" | grep -q '"night"'; then
    echo "FAIL no Night button in the kids top menu"; fail=1
else echo "ok   no Night button in the kids top menu"; fi
if grep -q cb_sudoku "$ROOT/koreader/settings/ZenOS/config.lua"; then echo "FAIL no Sudoku button without Sudoku+"; fail=1
else echo "ok   no Sudoku button without Sudoku+"; fi
if ls "$ROOT"/documents/KPPMainApp* >/dev/null 2>&1; then echo "FAIL deploy deletes Kindle crash dumps"; fail=1; else echo "ok   deploy deletes Kindle crash dumps"; fi
check "run 1 mode kids" "starts in kids mode"
check "shot exit-pin dialog Enter PIN to exit" "Exit asks for the PIN"
check "exit-cancelled" "Cancel keeps kids mode"
check "shot wrong-pin" "wrong PIN does not switch"
check "run 2 mode adult" "right PIN switches to adult"
check "run 3 mode kids" "adult switches to kids without PIN"
if grep -aq "Kindle UI exited: blanket - repaint" "$E/out/koreader.txt"; then echo "ok   start patch repaints when the Kindle UI exits"
else echo "FAIL start patch repaints when the Kindle UI exits"; fail=1; fi
if grep -aqE "kk-start: [0-9]+s resume true (reused|rebuilt)" "$E/out/koreader.txt"; then echo "ok   start patch redraws a stale home page"
else echo "FAIL start patch redraws a stale home page"; fail=1; fi
check "stars-run1-total 1" "15 min of reading gives a star"
check "sleep-stars true" "kids sleep screen shows the stars"
check "stars-kept true" "stars survive a restart and adult mode"
check "stars-at-899 0" "no star before 15 min"
check "stars-at-900 1 toast .* You earned a star! (" "star toast at 15 min"
check "stars-db-reset 0 total 1" "a smaller stats DB total takes no stars away"
check "stars-after-reset 2" "reading after a DB reset still counts"
check "stars-bar ok" "status bar item shows the total"
check "stars-finished 5 big true" "finished book gives 5 stars and the big star"
check "stars-finished-again 5" "a book pays only once"
check "stars-big-closed true" "tap closes the big star"
check "dict-lookup true" "PL/EN dictionary: apteka -> pharmacy (adult)"
check "stats-opens true" "Progress button event opens the reading stats (adult)"
check "export-markdown true" "highlights export to Markdown is on (adult)"
check "news-folder-opens true" "News tab folder opens from the adult home"
check "reader-font Readerly R" "a new book opens in Readerly R (adult)"
check "reader-back-shown true" "reader shows the Library button (adult)"
check "reader-back-closes true" "Library button closes the book and opens the library"
check "help-in-library true" "help card in the adult library"
check "library-all-books true" "Library lists books from all folders, no news"
check "bedtime-locked true" "bedtime lock covers the kids screen"
check "bedtime-tap-opened-book false" "bedtime lock blocks taps on books"
check "bedtime-pin-on-top true" "Parent opens the PIN pad on top of the lock"
check "bedtime-after-pin false" "PIN unlocks bedtime until it ends"
if [ -d "$ROOT/documents/Kids" ] || [ ! -f "$ROOT/documents/Books/Kids/Kids Book One - Tester.epub" ]; then
    echo "FAIL deploy moves documents/Kids into Books"; fail=1
else
    echo "ok   deploy moves documents/Kids into Books"
fi
check "kids-home $ROOT/documents/Books/Kids" "kids settings stay in the kids setup"

if grep -a -E "stack traceback|feature failed|ERROR |attempt to " "$E/out/koreader.txt" \
        | grep -v -E "MESA|dri2|^stack traceback:$" | head -5 | grep .; then
    echo "FAIL Lua errors in KOReader log"; fail=1
else
    echo "ok   no Lua errors"
fi
echo "screenshots: $E/out"
exit "$fail"
