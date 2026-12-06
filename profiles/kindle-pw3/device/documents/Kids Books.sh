#!/bin/sh
# Name: Kids Books
# Author: KOReader
# Icon:
# DontUseFBInk

# KO_HOME points at a symlink so KOReader can switch adult/kids setups itself
# (see koreader/patches/2-mode-switch.lua) without restarting the Kindle UI.
LINK=/var/tmp/ko-active
rm -f "$LINK"
ln -s /mnt/us/koreader-kids "$LINK"
export KO_HOME="$LINK"

trap ':' TERM
if [ -d /mnt/us/extensions/kual ]; then
    /mnt/us/koreader/koreader.sh --kual --framework_stop
else
    /mnt/us/koreader/koreader.sh --framework_stop
fi
koreader_status=$?
if [ -d /etc/upstart ] && ! status lab126_gui | grep -q 'start/'; then
    (cd / && start lab126_gui)
fi
exit "$koreader_status"
