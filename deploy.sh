#!/bin/sh
# Back up, install and check a profile (profiles/<name>/) on a reader connected over USB.
# profile.sh sources its platform (platforms/<name>/platform.sh); profile.lua
# lists the setups (setups/*.lua) per KOReader folder, merged by tools/apply.lua.
# Close KOReader on the reader first.
#   ./deploy.sh kindle-pw3            deploy to the mounted reader, then eject
#   ./deploy.sh kindle-pw3 --check    only show what would change
#   KK_ROOT=/some/dir ./deploy.sh kindle-pw3 --no-eject   deploy to a test copy
# Profiles with a plugins.lua catalog also take (the choice is saved in config/local.lua):
#   --pick              choose the optional plugins from a list
#   --with a,b          also install these
#   --without c         do not install this (disabled in all setups, folder kept)
set -eu
REPO=$(cd "$(dirname "$0")" && pwd)
NAME=${1:-}
[ -n "$NAME" ] && [ -f "$REPO/profiles/$NAME/profile.sh" ] || {
    echo "usage: ./deploy.sh <profile> [--check] [--no-eject] [--pick] [--with a,b] [--without c]   profiles: $(ls "$REPO/profiles" | tr '\n' ' ')" >&2
    exit 2
}
shift
PROFILE=$REPO/profiles/$NAME
CHECK=0; EJECT=1; PICK=0; SAVE=0
while [ $# -gt 0 ]; do
    case $1 in
        --check) CHECK=1 ;;
        --no-eject) EJECT=0 ;;
        --pick) PICK=1; SAVE=1 ;;
        --with) KK_WITH=${2:?--with needs a list}; export KK_WITH; SAVE=1; shift ;;
        --without) KK_WITHOUT=${2:?--without needs a list}; export KK_WITHOUT; SAVE=1; shift ;;
        *) echo "unknown option: $1" >&2; exit 2 ;;
    esac
    shift
done
CATALOG=0; [ -f "$PROFILE/plugins.lua" ] && CATALOG=1
[ "$SAVE" = 0 ] || [ "$CATALOG" = 1 ] || { echo "$NAME has no plugins.lua, so no plugin choice." >&2; exit 2; }
plugins() { luajit "$REPO/tools/plugins.lua" "$PROFILE" "$@"; }

# Numbered list of the optional plugins; a number switches one on or off.
pick_plugins() {
    echo "Optional plugins. Type a number to switch it on or off, Enter when done."
    while :; do
        list=$(plugins optional)
        echo "$list" | awk '{ s = $2 == "on" ? "[x]" : "[ ]"; $1 = ""; $2 = ""; sub(/^ +/, ""); printf "  %d %s %s\n", NR, s, $0 }'
        printf "> "
        read -r ans || ans=""
        [ -n "$ans" ] || break
        KK_PICKED=$(echo "$list" | awk -v n="$ans" '{ on = $2 == "on"; if (NR == n) on = !on; if (on) printf "%s,", $1 }')
        export KK_PICKED
    done
}

# Unpack <zip> from .cache and put its <id>.koplugin folder in place: unzip
# to a temp folder first, then move. Stamp: .kk-sha256 (pinned) or .kk-owner (device).
install_plugin() {
    zip=$1; id=$2; owner=$3
    pdir="$K/$KK_KO_DIR/plugins"; tmp="$pdir/.kk-tmp"
    rm -rf "$tmp"; mkdir -p "$tmp"
    unzip -q "$REPO/.cache/$zip" -d "$tmp"
    [ -d "$tmp/$id.koplugin" ] || { echo "$zip has no $id.koplugin/ folder" >&2; exit 1; }
    rm -rf "${pdir:?}/$id.koplugin"
    mv "$tmp/$id.koplugin" "$pdir/"
    rm -rf "$tmp"
    if [ "$owner" = device ]; then
        echo "installed by kindle-kit $(date +%F); updates come from the device" > "$pdir/$id.koplugin/.kk-owner"
    else
        sha256sum "$REPO/.cache/$zip" | cut -d' ' -f1 > "$pdir/$id.koplugin/.kk-sha256"
    fi
    echo "install $id.koplugin ($owner)"
}

# One line per plugin: id zip owner action (install, update, keep, disable, skip).
# pinned: reinstall when the pinned zip changed. device: install only when missing.
plugin_plan() {
    if [ "$CATALOG" = 0 ]; then
        for p in $KK_PLUGINS; do echo "$p $p.koplugin.zip pinned yes"; done
    else
        plugins plan
    fi | while read -r id zip owner want; do
        dir="$K/$KK_KO_DIR/plugins/$id.koplugin"
        if [ "$want" = no ]; then
            if [ -d "$dir" ]; then act=disable; else act=skip; fi
        elif [ "$owner" = device ]; then
            if [ -d "$dir" ]; then act=keep; else act=install; fi
        elif [ "$(cat "$dir/.kk-sha256" 2>/dev/null)" = "$(sha256sum "$REPO/.cache/$zip" | cut -d' ' -f1)" ]; then
            act=keep
        elif [ -d "$dir" ]; then act=update; else act=install; fi
        echo "$id $zip $owner $act"
    done
}

# Lua files that must still compile after the deploy, one per line: each
# setup's settings, patches and kk/ library, and the main.lua of each plugin.
check_files() {
    luajit "$REPO/tools/apply.lua" "$PROFILE" --dirs | while IFS= read -r d; do
        for f in settings.reader.lua settings/gestures.lua settings/ZenOS/config.lua; do echo "$K/$d/$f"; done
        for f in "$K/$d"/patches/*.lua "$K/$d"/kk/*.lua; do [ ! -f "$f" ] || echo "$f"; done
    done
    echo "$PLAN" | while read -r id _ _ act; do
        case $act in install|update|keep) echo "$K/$KK_KO_DIR/plugins/$id.koplugin/main.lua" ;; esac
    done
}

# A profile.sh may define kk_preflight and kk_install; its platform defines
# kk_platform_preflight and kk_platform_install, and one of them kk_backup_files.
kk_preflight() { :; }
kk_install() { :; }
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

[ "$PICK" = 0 ] || pick_plugins
[ "$CATALOG" = 0 ] || plugins plan >/dev/null   # unknown or required plugin in --with/--without
"$REPO/tools/fetch.sh" "$PROFILE/vendor.lock" >/dev/null
PLAN=$(plugin_plan)

if [ "$CHECK" = 1 ]; then
    echo "$PLAN" | while read -r id _ owner act; do echo "plugin $id ($owner): $act"; done
    luajit "$REPO/tools/apply.lua" "$PROFILE" "$K" --check || true
    exit 0
fi

kk_platform_preflight
kk_preflight

BACKUP_DIR=${KK_BACKUP_DIR:-$HOME/$KK_BACKUP_SUBDIR}
mkdir -p "$BACKUP_DIR"
B="$BACKUP_DIR/$(date +%Y%m%d-%H%M%S).tgz"
kk_backup_files | (cd "$K" && tar -czf "$B" -T -)
echo "Backup: $B"

kk_platform_install
kk_install

# Plugins. A plugin that is not picked stays on disk and is disabled by apply.lua.
echo "$PLAN" | while read -r id zip owner act; do
    case $act in install|update) install_plugin "$zip" "$id" "$owner" ;; esac
done

luajit "$REPO/tools/apply.lua" "$PROFILE" "$K"
sync

echo "Checking..."
fail=0
bad=$(check_files | while IFS= read -r f; do luajit -bl "$f" >/dev/null 2>&1 || echo "BAD: $f"; done)
[ -z "$bad" ] || { echo "$bad"; fail=1; }
luajit "$REPO/tools/apply.lua" "$PROFILE" "$K" --check >/dev/null || { echo "Settings still differ after apply."; fail=1; }
[ "$fail" = 0 ] && echo "All files OK."
[ "$SAVE" = 0 ] || [ "$fail" = 1 ] || plugins save

if [ "$EJECT" = 1 ] && [ -n "$DEV" ]; then
    sleep 2
    udisksctl unmount -b "$DEV" && udisksctl power-off -b "$DEV" && echo "Ejected. You can unplug the reader."
fi
exit "$fail"
