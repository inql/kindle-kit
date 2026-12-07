#!/bin/sh
# Click through the kindle-pw3 setups on the PC, in the real desktop KOReader.
# Settings come from the newest ~/kindle-backups tarball (the Kindle as it is
# now), the current tree is deployed on top, then KOReader opens in a window.
# Nothing touches the Kindle. Files live in .cache/preview (gitignored).
#
# usage: profiles/kindle-pw3/preview.sh [adult|kids] [backup.tgz]
#   KK_PREVIEW_BOOKS=dir   copy these books into documents/Books (default: test books)
#   KK_PREVIEW_FULL=1      full PW3 size (1072x1448); default is half size, same layout
# Exit KOReader to stop. The kids PIN is the one in the backup (koreader/kids-pin.txt).
set -eu
REPO=$(cd "$(dirname "$0")/../.." && pwd)
P=profiles/kindle-pw3
cd "$REPO"
MODE=${1:-adult}
BACKUP=${2:-$(ls "${KK_BACKUP_DIR:-$HOME/kindle-backups}"/*.tgz 2>/dev/null | sort | tail -1)}
./tools/fetch.sh >/dev/null
E=$REPO/.cache/preview
rm -rf "$E"; mkdir -p "$E/root" "$E/tar"
ROOT=$E/root

tar -xJf .cache/koreader-linux-x86_64.tar.xz -C "$E/tar"
mv "$E/tar/lib/koreader" "$ROOT/koreader"
# The desktop build thinks it is a Kobo when /usr/bin/hwdetect exists (CachyOS).
sed -i 's| or lfs.attributes("/usr/bin/hwdetect.sh") or lfs.attributes("/usr/bin/hwdetect")||' \
    "$ROOT/koreader/frontend/device.lua"

# Device state: settings, history, stats and the PIN only, never the device's KOReader code.
if [ -n "$BACKUP" ]; then
    echo "settings from $BACKUP"
    tar -xzf "$BACKUP" -C "$ROOT" \
        'koreader/settings.reader.lua' 'koreader/history.lua' 'koreader/kids-pin.txt' 2>/dev/null || true
    tar -xzf "$BACKUP" -C "$ROOT" --wildcards 'koreader/settings/*' 'koreader-kids/*' 'documents/*' 2>/dev/null || true
else
    echo "no backup found, using the test snapshot"
    cp -r $P/tests/fixtures/current/. "$ROOT/"
    echo 0000 > "$ROOT/koreader/kids-pin.txt"
fi

mkdir -p "$ROOT/documents/Books/Fiction" "$ROOT/documents/Kids" "$ROOT/documents/News/Feed"
if [ -n "${KK_PREVIEW_BOOKS:-}" ]; then
    cp -r "$KK_PREVIEW_BOOKS"/. "$ROOT/documents/Books/"
else
    for b in "Adult Test Book" "Second Adult Book"; do
        sh $P/tests/e2e/make_epub.sh "$ROOT/documents/Books/Fiction/$b - Tester.epub" "$b" 10
    done
fi
for b in "Kids Book One" "Kids Book Two"; do
    sh $P/tests/e2e/make_epub.sh "$ROOT/documents/Kids/$b - Tester.epub" "$b" 10
done
sh $P/tests/e2e/make_epub.sh "$ROOT/documents/News/Feed/News Item - Tester.epub" "News Item"

KK_ROOT=$ROOT KK_BACKUP_DIR=$E/backup ./deploy.sh kindle-pw3 --no-eject >"$E/deploy.txt"
luajit $P/tests/e2e/prepare.lua "$ROOT"

LINK=$E/ko-active
if [ "$MODE" = kids ]; then ln -sfn "$ROOT/koreader-kids" "$LINK"; else ln -sfn "$ROOT/koreader" "$LINK"; fi
W=536 H=724 DPI=150
[ -n "${KK_PREVIEW_FULL:-}" ] && W=1072 H=1448 DPI=300
echo "KOReader ($MODE, ${W}x${H}): exit it to stop. Log: $E/koreader.txt"
cd "$ROOT/koreader"
KO_HOME=$LINK KO_MODE_ROOT=$ROOT KO_MODE_LINK=$LINK \
    SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT=0x0000/0x0000 \
    EMULATE_READER_W=$W EMULATE_READER_H=$H EMULATE_READER_DPI=$DPI \
    ./koreader.sh >"$E/koreader.txt" 2>&1
