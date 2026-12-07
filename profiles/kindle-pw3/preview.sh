# Sourced by tools/preview.sh: kindle-pw3 in the desktop KOReader.
# The kids PIN is the one in the backup (koreader/kids-pin.txt), 0000 without one.
# shellcheck shell=sh
PV_MODES="adult kids"
PV_SIZE="1072 1448 300"
PV_DEVROOT=/mnt/us
PV_BOOKS=documents/Books
PV_SEED="koreader/settings.reader.lua koreader/history.lua koreader/kids-pin.txt koreader/settings/* koreader-kids/* documents/*"
PV_PREPARE="koreader koreader-kids"

pv_root() {
    [ -s "$ROOT/koreader/kids-pin.txt" ] || { mkdir -p "$ROOT/koreader"; echo 0000 > "$ROOT/koreader/kids-pin.txt"; }
}

pv_books() {
    mk=$P/tests/e2e/make_epub.sh
    mkdir -p "$ROOT/documents/Books/Fiction" "$ROOT/documents/Kids" "$ROOT/documents/News/Feed"
    if [ -z "${KK_PREVIEW_BOOKS:-}" ]; then
        for b in "Adult Test Book" "Second Adult Book"; do
            sh "$mk" "$ROOT/documents/Books/Fiction/$b - Tester.epub" "$b" 10
        done
    fi
    for b in "Kids Book One" "Kids Book Two"; do
        sh "$mk" "$ROOT/documents/Kids/$b - Tester.epub" "$b" 10
    done
    sh "$mk" "$ROOT/documents/News/Feed/News Item - Tester.epub" "News Item"
}

pv_home() {
    if [ "$1" = kids ]; then echo koreader-kids; else echo koreader; fi
}
