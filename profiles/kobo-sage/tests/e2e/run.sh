#!/bin/sh
# Deploy kobo-sage twice into a fake Kobo root, check the install, then start
# headless desktop KOReader with the installed Ink Away and settings.
# Log lands in .cache/e2e-kobo/out. Needs: luajit, unzip, xz.
set -eu
REPO=$(cd "$(dirname "$0")/../../../.." && pwd)
cd "$REPO"
./tools/fetch.sh >/dev/null
T=profiles/kobo-sage/tests
E=$REPO/.cache/e2e-kobo
rm -rf "$E"; mkdir -p "$E/root/.kobo/Kobo" "$E/root/.kobo-images" "$E/out" "$E/desk"
ROOT=$E/root
printf '[ApplicationPreferences]\nSideloadedMode=true\n' > "$ROOT/.kobo/Kobo/Kobo eReader.conf"
cp "$ROOT/.kobo/Kobo/Kobo eReader.conf" "$ROOT/.kobo/Kobo/Kobo eReader.conf.komga"
cp "$ROOT/.kobo/Kobo/Kobo eReader.conf" "$ROOT/.kobo/Kobo/Kobo eReader.conf_bck"
# NickelMenu already installed, with its own menu config, which the deploy must keep.
mkdir -p "$ROOT/.adds/nm"; echo doc > "$ROOT/.adds/nm/doc"
echo "menu_item :main :Sudoku :nickel_extras :sudoku" > "$ROOT/.adds/nm/config"
cp "$ROOT/.adds/nm/config" "$E/nm-config"
echo db > "$ROOT/.kobo/KoboReader.sqlite"
echo book > "$ROOT/Workbook.pdf"
echo cover > "$ROOT/.kobo-images/cover.parsed"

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
is '[ -f "$ROOT/.adds/koreader/plugins/kobo.koplugin/main.lua" ] && [ -f "$ROOT/.adds/koreader/patches/2-kobo-virtual-library-startup.lua" ]' "kobo.koplugin and its patches installed"
is '[ "$(grep -c "^ExcludeSyncFolders=" "$ROOT/.kobo/Kobo/Kobo eReader.conf")" = 1 ]' "ExcludeSyncFolders added once"
is '[ "$(grep -c "^ExcludeSyncFolders=" "$ROOT/.kobo/Kobo/Kobo eReader.conf.komga")" = 1 ]' "ExcludeSyncFolders in the .komga copy too"
is '! grep -q "^ExcludeSyncFolders=" "$ROOT/.kobo/Kobo/Kobo eReader.conf_bck"' "conf_bck backup left alone"
R2=$E/fresh; mkdir -p "$R2/.kobo/Kobo"; cp "$E/root/.kobo/Kobo/Kobo eReader.conf_bck" "$R2/.kobo/Kobo/Kobo eReader.conf"
KK_ROOT=$R2 KK_BACKUP_DIR=$E/backup2 ./deploy.sh kobo-sage --no-eject >"$E/out/deploy-fresh.txt" 2>&1 || bad "fresh deploy exits 0"
is 'cmp -s .cache/KoboRoot-nickelmenu.tgz "$R2/.kobo/KoboRoot.tgz"' "fresh Kobo: NickelMenu KoboRoot.tgz waits in .kobo"
is 'grep -q "^SideloadedMode=true" "$ROOT/.kobo/Kobo/Kobo eReader.conf"' "Kobo settings kept"
is 'grep -q "inkaway_palm_reject\"\] = true" "$ROOT/.adds/koreader/settings.reader.lua"' "palm rejection on in settings"
is '! grep -q "^install" "$E/out/deploy2.txt"' "second deploy installs nothing again"
is 'grep -q "All files OK" "$E/out/deploy2.txt"' "deploy check passes"
B=$(ls "$E"/backup/*.tgz | head -1)
is 'tar -tzf "$B" | grep -qx ".kobo/KoboReader.sqlite"' "backup has Kobo annotations DB"
is 'tar -tzf "$B" | grep -qx "Workbook.pdf"' "backup has books"
is '! tar -tzf "$B" | grep -q "^.kobo-images"' "backup skips cover cache"
is 'KK_ROOT=$ROOT ./deploy.sh kobo-sage --check | grep -q "up to date"' "--check after deploy: up to date"

# Desktop KOReader with what the deploy put on the Kobo.
tar -xJf .cache/koreader-linux-x86_64.tar.xz -C "$E/desk"
D=$E/desk/lib/koreader
sed -i 's| or lfs.attributes("/usr/bin/hwdetect.sh") or lfs.attributes("/usr/bin/hwdetect")||' "$D/frontend/device.lua"
for p in ink-away zenos sudokuplus kobo; do cp -r "$ROOT/.adds/koreader/plugins/$p.koplugin" "$D/plugins/"; done
mkdir -p "$D/patches"; cp "$ROOT"/.adds/koreader/patches/*.lua "$D/patches/"
cp "$ROOT/.adds/koreader/settings.reader.lua" "$D/"
cp -r "$ROOT/.adds/koreader/settings" "$D/"
sed -i "s|/mnt/onboard|$ROOT|g" "$D/settings.reader.lua"
mkdir -p "$ROOT/Aso, Haro" "$ROOT/My Notebooks" "$ROOT/Exported Annotations" "$ROOT/Exported Notebooks" "$ROOT/fonts"
sh profiles/kindle-pw3/tests/e2e/make_epub.sh "$ROOT/Aso, Haro/Test Book - Tester.epub" "Test Book"
mkdir -p "$D/patches"; cp "$T/e2e/2-zz-e2e.lua" "$D/patches/"
(cd "$D" && KO_HOME=$D KK_E2E_OUT=$E/out SDL_VIDEODRIVER=offscreen \
    EMULATE_READER_W=1440 EMULATE_READER_H=1920 EMULATE_READER_DPI=300 \
    timeout 120 ./koreader.sh >"$E/out/koreader.txt" 2>&1) || true
is 'grep -q "inkaway-loaded true" "$E/out/log.txt"' "KOReader loads Ink Away"
is 'grep -q "zenos-loaded true" "$E/out/log.txt"' "KOReader loads ZenOS"
is '[ -f "$E/out/home.png" ]' "screenshot of the home screen"
is 'grep -q "palm true" "$E/out/log.txt"' "Ink Away sees palm rejection on"
is '[ "$(grep -c "^show-dir .* false$" "$E/out/log.txt")" = 4 ]' "Kobo's notebook, export and fonts folders hidden"
is 'grep -q "^show-dir Aso, Haro true$" "$E/out/log.txt"' "book folders still shown"
if grep -a -E "stack traceback|ERROR " "$E/out/koreader.txt" | grep -v -E "MESA|dri2|^stack traceback:$" | head -5 | grep .; then
    bad "no Lua errors"
else
    ok "no Lua errors"
fi
exit "$fail"
