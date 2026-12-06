#!/bin/sh
# Back up, install and check a profile (profiles/<name>/) on a reader connected over USB.
# Close KOReader on the reader first.
#   ./deploy.sh kindle-pw3            deploy to the mounted reader, then eject
#   ./deploy.sh kindle-pw3 --check    only show what would change
#   KK_ROOT=/some/dir ./deploy.sh kindle-pw3 --no-eject   deploy to a test copy
set -eu
REPO=$(cd "$(dirname "$0")" && pwd)
NAME=${1:-}
[ -n "$NAME" ] && [ -f "$REPO/profiles/$NAME/profile.sh" ] || {
    echo "usage: ./deploy.sh <profile> [--check] [--no-eject]   profiles: $(ls "$REPO/profiles" | tr '\n' ' ')" >&2
    exit 2
}
shift
PROFILE=$REPO/profiles/$NAME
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
. "$PROFILE/profile.sh"
if [ -z "$K" ]; then
    DEV=$(lsblk -prno NAME,LABEL | awk -v l="$KK_LABEL" '$2==l{print $1; exit}')
    [ -n "$DEV" ] || { echo "No $KK_LABEL disk found. Plug the reader in over USB." >&2; exit 1; }
    K=$(lsblk -no MOUNTPOINT "$DEV")
    [ -n "$K" ] || { udisksctl mount -b "$DEV" >/dev/null; K=$(lsblk -no MOUNTPOINT "$DEV"); }
fi
REQ=${KK_REQUIRE_DIR:-$KK_KO_DIR}   # a profile that installs KOReader names another folder
[ -d "$K/$REQ" ] || { echo "$K has no $REQ/ folder." >&2; exit 1; }
echo "$NAME: $K"

if [ "$CHECK" = 1 ]; then
    luajit "$REPO/tools/apply.lua" "$PROFILE" "$K" --check || true
    exit 0
fi

kk_preflight
"$REPO/tools/fetch.sh" "$PROFILE/vendor.lock" >/dev/null

BACKUP_DIR=${KK_BACKUP_DIR:-$HOME/$KK_BACKUP_SUBDIR}
mkdir -p "$BACKUP_DIR"
B="$BACKUP_DIR/$(date +%Y%m%d-%H%M%S).tgz"
kk_backup_files | (cd "$K" && tar -czf "$B" -T -)
echo "Backup: $B"

kk_install

# Plugins: reinstall only when the pinned zip changed.
for p in $KK_PLUGINS; do
    zip="$REPO/.cache/$p.koplugin.zip"
    sum=$(sha256sum "$zip" | cut -d' ' -f1)
    stamp="$K/$KK_KO_DIR/plugins/$p.koplugin/.kk-sha256"
    if [ "$(cat "$stamp" 2>/dev/null)" != "$sum" ]; then
        echo "install $p.koplugin"
        rm -rf "$K/$KK_KO_DIR/plugins/$p.koplugin"
        unzip -q -o "$zip" -d "$K/$KK_KO_DIR/plugins/"
        echo "$sum" > "$stamp"
    fi
done

luajit "$REPO/tools/apply.lua" "$PROFILE" "$K"
sync

echo "Checking..."
fail=0
bad=$(kk_check_files | while IFS= read -r f; do luajit -bl "$f" >/dev/null 2>&1 || echo "BAD: $f"; done)
[ -z "$bad" ] || { echo "$bad"; fail=1; }
luajit "$REPO/tools/apply.lua" "$PROFILE" "$K" --check >/dev/null || { echo "Settings still differ after apply."; fail=1; }
[ "$fail" = 0 ] && echo "All files OK."

if [ "$EJECT" = 1 ] && [ -n "$DEV" ]; then
    sleep 2
    udisksctl unmount -b "$DEV" && udisksctl power-off -b "$DEV" && echo "Ejected. You can unplug the reader."
fi
exit "$fail"
