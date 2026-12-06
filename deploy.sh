#!/bin/sh
# Back up, install and check kindle-kit on a Kindle connected over USB.
# Close KOReader on the Kindle first.
#   ./deploy.sh            deploy to the mounted Kindle, then eject
#   ./deploy.sh --check    only show what would change
#   KK_ROOT=/some/dir ./deploy.sh --no-eject   deploy to a test copy
set -eu
REPO=$(cd "$(dirname "$0")" && pwd)
CHECK=0; EJECT=1
for a in "$@"; do
    case $a in
        --check) CHECK=1 ;;
        --no-eject) EJECT=0 ;;
        *) echo "unknown option: $a" >&2; exit 2 ;;
    esac
done

DEV=""
K=${KK_ROOT:-}
if [ -z "$K" ]; then
    DEV=$(lsblk -prno NAME,LABEL | awk '$2=="Kindle"{print $1; exit}')
    [ -n "$DEV" ] || { echo "No Kindle found. Plug it in over USB." >&2; exit 1; }
    K=$(lsblk -no MOUNTPOINT "$DEV")
    [ -n "$K" ] || { udisksctl mount -b "$DEV" >/dev/null; K=$(lsblk -no MOUNTPOINT "$DEV"); }
fi
[ -d "$K/koreader" ] || { echo "$K has no koreader/ folder." >&2; exit 1; }
echo "Kindle: $K"

if [ "$CHECK" = 1 ]; then
    luajit "$REPO/tools/apply.lua" "$K" --check || true
    exit 0
fi

[ -s "$K/koreader/kids-pin.txt" ] || { echo "Missing koreader/kids-pin.txt. Put the PIN digits in it first." >&2; exit 1; }
"$REPO/tools/fetch.sh" >/dev/null

BACKUP_DIR=${KK_BACKUP_DIR:-$HOME/kindle-backups}
mkdir -p "$BACKUP_DIR"
B="$BACKUP_DIR/$(date +%Y%m%d-%H%M%S).tgz"
(cd "$K" && find koreader koreader-kids documents -maxdepth 3 \
    \( -name '*.lua' -o -name '*.sh' -o -name '*.txt' -o -name .kids-mode \) \
    -not -path '*/plugins/*' -not -name '*.sdr' | tar -czf "$B" -T -)
echo "Backup: $B"

for d in koreader koreader-kids; do
    mkdir -p "$K/$d/patches"
    cp "$REPO"/device/patches/both/*.lua "$K/$d/patches/"
done
cp "$REPO"/device/patches/kids/*.lua "$K/koreader-kids/patches/"
mkdir -p "$K/koreader/kk"
cp "$REPO"/device/koreader/kk/*.lua "$K/koreader/kk/"
cp "$REPO"/device/documents/*.sh "$K/documents/"
# The Kindle home app crashes when a launcher stops the framework and leaves
# a crash summary (.txt, .tgz, .sdr) in the library. The .txt is in the backup above.
rm -rf "$K"/documents/KPPMainApp*_crash_*

# The kids library lives inside the adult one (Books/Kids), so the adult home
# shows it. Move it once from the old place, documents/Kids.
if [ -d "$K/documents/Kids" ] && [ ! -e "$K/documents/Books/Kids" ]; then
    mkdir -p "$K/documents/Books"
    mv "$K/documents/Kids" "$K/documents/Books/Kids"
    echo "moved documents/Kids to documents/Books/Kids"
elif [ -d "$K/documents/Kids" ]; then
    echo "WARNING: both documents/Kids and documents/Books/Kids exist. Move the books by hand." >&2
fi
mkdir -p "$K/documents/Books/Kids"

# Plugins: reinstall only when the pinned zip changed.
for p in zenos sudokuplus; do
    zip="$REPO/.cache/$p.koplugin.zip"
    sum=$(sha256sum "$zip" | cut -d' ' -f1)
    stamp="$K/koreader/plugins/$p.koplugin/.kk-sha256"
    if [ "$(cat "$stamp" 2>/dev/null)" != "$sum" ]; then
        echo "install $p.koplugin"
        rm -rf "$K/koreader/plugins/$p.koplugin"
        unzip -q -o "$zip" -d "$K/koreader/plugins/"
        echo "$sum" > "$stamp"
    fi
done

luajit "$REPO/tools/apply.lua" "$K"
sync

echo "Checking..."
fail=0
for f in "$K"/koreader/patches/*.lua "$K"/koreader-kids/patches/*.lua "$K"/koreader/kk/*.lua \
        "$K"/koreader/settings.reader.lua "$K"/koreader-kids/settings.reader.lua \
        "$K"/koreader/settings/gestures.lua "$K"/koreader-kids/settings/gestures.lua \
        "$K"/koreader/settings/ZenOS/config.lua "$K"/koreader-kids/settings/ZenOS/config.lua; do
    luajit -bl "$f" >/dev/null 2>&1 || { echo "BAD: $f"; fail=1; }
done
luajit "$REPO/tools/apply.lua" "$K" --check >/dev/null || { echo "Settings still differ after apply."; fail=1; }
[ "$fail" = 0 ] && echo "All files OK."

if [ "$EJECT" = 1 ] && [ -n "$DEV" ]; then
    sleep 2
    udisksctl unmount -b "$DEV" && udisksctl power-off -b "$DEV" && echo "Ejected. You can unplug the Kindle."
fi
exit "$fail"
