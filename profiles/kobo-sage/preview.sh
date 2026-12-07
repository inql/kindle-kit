# Sourced by tools/preview.sh: kobo-sage in the desktop KOReader.
# The fake Kobo has no Kobo library (KoboReader.sqlite), so kobo.koplugin shows nothing.
# shellcheck shell=sh
PV_MODES="adult"
PV_SIZE="1440 1920 300"
PV_DEVROOT=/mnt/onboard
PV_BOOKS=Books
PV_SEED=".adds/koreader/settings.reader.lua .adds/koreader/history.lua .adds/koreader/settings/*"
PV_PREPARE=".adds/koreader"

pv_root() {
    mkdir -p "$ROOT/.kobo/Kobo"
    printf '[ApplicationPreferences]\nSideloadedMode=true\n' > "$ROOT/.kobo/Kobo/Kobo eReader.conf"
}

pv_books() {
    [ -z "${KK_PREVIEW_BOOKS:-}" ] || return 0
    for b in "Adult Test Book" "Second Adult Book"; do
        sh profiles/kindle-pw3/tests/e2e/make_epub.sh "$ROOT/Books/$b - Tester.epub" "$b" 10
    done
}

pv_home() {
    echo "$KK_KO_DIR"
}
