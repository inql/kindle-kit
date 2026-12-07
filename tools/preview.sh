#!/bin/sh
# Click through a profile's setup on the PC, in the real desktop KOReader, at
# the device's screen size. Settings come from the newest device backup (the
# device as it is now), the current tree is deployed on top into a fake device
# root, then KOReader opens in a window. Nothing touches the device.
# Files live in .cache/preview (gitignored).
#
# usage: tools/preview.sh <profile> [mode] [backup.tgz]
#   mode                   one of the profile's PV_MODES (default: the first)
#   KK_PREVIEW_BOOKS=dir   copy these books into the library (default: test books)
#   KK_PREVIEW_FULL=1      full device size; default is half size, same layout
#   KK_PREVIEW_NO_BACKUP=1 use the test snapshot even when a backup exists
# Exit KOReader to stop.
#
# Each profile has a profiles/<name>/preview.sh hook, sourced here, that sets:
#   PV_MODES    modes, first is the default
#   PV_SIZE     "width height dpi" of the device screen
#   PV_DEVROOT  where the device root is mounted on the device (/mnt/us)
#   PV_BOOKS    library folder, relative to the root
#   PV_SEED     files to take from a backup (tar wildcards, relative to the root)
#   PV_PREPARE  KOReader folders whose settings point at PV_DEVROOT
# and defines pv_root (fake device before the deploy, after the seed),
# pv_books (test books) and pv_home <mode> (KO_HOME folder, relative to the root).
set -eu
REPO=$(cd "$(dirname "$0")/.." && pwd)
cd "$REPO"
NAME=${1:?usage: tools/preview.sh <profile> [mode] [backup.tgz]}
P=profiles/$NAME
[ -f "$P/preview.sh" ] || { echo "$NAME has no preview.sh hook." >&2; exit 2; }
PROFILE=$REPO/$P
. "$P/profile.sh"
. "$P/preview.sh"
MODE=${2:-${PV_MODES%% *}}
case " $PV_MODES " in *" $MODE "*) ;; *) echo "$NAME modes: $PV_MODES" >&2; exit 2 ;; esac
BACKUP=${3:-}
if [ -z "$BACKUP" ] && [ -z "${KK_PREVIEW_NO_BACKUP:-}" ]; then
    BACKUP=$(ls "${KK_BACKUP_DIR:-$HOME/$KK_BACKUP_SUBDIR}"/*.tgz 2>/dev/null | sort | tail -1 || true)
fi
./tools/fetch.sh >/dev/null
./tools/fetch.sh "$P/vendor.lock" >/dev/null
E=$REPO/.cache/preview
rm -rf "$E"; mkdir -p "$E/root" "$E/tar"
ROOT=$E/root

# Device state: settings and history only, never the device's KOReader code.
# A Kobo backup holds the whole library, so the seed is cached per backup.
if [ -n "$BACKUP" ]; then
    echo "settings from $BACKUP"
    S=$REPO/.cache/preview-seed/$NAME-$(basename "$BACKUP")
    if [ ! -f "$S" ]; then
        mkdir -p "$E/seed" "$(dirname "$S")"
        # shellcheck disable=SC2086 # PV_SEED is a list of patterns
        tar -xzf "$BACKUP" -C "$E/seed" --wildcards $PV_SEED 2>/dev/null || true
        tar -czf "$S.part" -C "$E/seed" . && mv "$S.part" "$S"
        rm -rf "$E/seed"
    fi
    tar -xzf "$S" -C "$ROOT"
else
    echo "no backup, using the test snapshot"
    [ ! -d "$P/tests/fixtures/current" ] || cp -r "$P/tests/fixtures/current/." "$ROOT/"
fi
pv_root

mkdir -p "$ROOT/$KK_KO_DIR" "$ROOT/$PV_BOOKS"
if [ -n "${KK_PREVIEW_BOOKS:-}" ]; then
    cp -r "$KK_PREVIEW_BOOKS"/. "$ROOT/$PV_BOOKS/"
fi
pv_books

KK_ROOT=$ROOT KK_BACKUP_DIR=$E/backup ./deploy.sh "$NAME" --no-eject >"$E/deploy.txt" 2>&1 ||
    { tail -5 "$E/deploy.txt" >&2; exit 1; }

# The desktop KOReader (same version as the device) over the deployed one: its
# code and binaries, while plugins, patches and settings stay.
tar -xJf .cache/koreader-linux-x86_64.tar.xz -C "$E/tar"
cp -r "$E/tar/lib/koreader/." "$ROOT/$KK_KO_DIR/"
rm -rf "$E/tar"
# The desktop build thinks it is a Kobo when /usr/bin/hwdetect exists (CachyOS).
sed -i 's| or lfs.attributes("/usr/bin/hwdetect.sh") or lfs.attributes("/usr/bin/hwdetect")||' \
    "$ROOT/$KK_KO_DIR/frontend/device.lua"
# shellcheck disable=SC2086 # PV_PREPARE is a list of folders
luajit tools/preview_prepare.lua "$ROOT" "$PV_DEVROOT" $PV_PREPARE

LINK=$E/ko-active
ln -sfn "$ROOT/$(pv_home "$MODE")" "$LINK"
set -- $PV_SIZE
W=$(($1 / 2)) H=$(($2 / 2)) DPI=$(($3 / 2))
[ -z "${KK_PREVIEW_FULL:-}" ] || { W=$1 H=$2 DPI=$3; }
echo "KOReader $NAME ($MODE, ${W}x${H}): exit it to stop. Log: $E/koreader.txt"
cd "$ROOT/$KK_KO_DIR"
KO_HOME=$LINK KO_MODE_ROOT=$ROOT KO_MODE_LINK=$LINK \
    SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT=0x0000/0x0000 \
    EMULATE_READER_W=$W EMULATE_READER_H=$H EMULATE_READER_DPI=$DPI \
    ./koreader.sh >"$E/koreader.txt" 2>&1
