# Sourced by deploy.sh and tools/preview.sh. Kobo Sage (firmware 4.38): the
# adult ZenOS setup and the Ink Away pen plugin, see profile.lua.
# shellcheck shell=sh
. "$REPO/platforms/kobo/platform.sh"
KK_PLUGINS="zenos sudokuplus ink-away kobo"   # <name>.koplugin.zip from vendor.lock
