# Sourced by deploy.sh. Kobo Sage (firmware 4.38): KOReader next to Kobo's own
# software, started from NickelMenu, with the kindle-pw3 adult ZenOS setup and
# the Ink Away pen plugin.
# Install steps follow the KOReader wiki, "Alternative Manual Installation Method
# based on NickelMenu". deploy.sh sets $REPO, $PROFILE and $K (device root).
# shellcheck shell=sh
KK_LABEL=KOBOeReader            # USB disk label
KK_KO_DIR=.adds/koreader        # KOReader folder on the device; plugins go in its plugins/
KK_REQUIRE_DIR=.kobo            # a Kobo has it before KOReader is installed
KK_BACKUP_SUBDIR=kobo-backups   # ~/kobo-backups unless KK_BACKUP_DIR is set
KK_PLUGINS="zenos sudokuplus ink-away kobo"   # <name>.koplugin.zip from vendor.lock

KOBO_CONF=".kobo/Kobo/Kobo eReader.conf"
# Keeps Nickel from adding KOReader's files (inside hidden folders) to its library.
EXCLUDE='ExcludeSyncFolders=(\\.(?!kobo|adobe).+|([^.][^/]*/)+\\..+)'

kk_preflight() {
    [ -f "$K/$KOBO_CONF" ] || { echo "Missing $KOBO_CONF. Is this a Kobo?" >&2; exit 1; }
}

# The whole storage except Kobo's cover cache: books, .kobo (annotations live in
# KoboReader.sqlite and markups/), .adds. Relative to $K.
kk_backup_files() {
    (cd "$K" && find . -path ./.kobo-images -prune -o -type f -print | sed 's|^\./||')
}

# Install a pinned archive only when its hash changed: stamp_ok <name> <file>.
# (Plugins are stamped by deploy.sh itself.)
stamp_ok() {
    [ "$(cat "$K/.adds/kk/$1.sha256" 2>/dev/null)" = "$(sha256sum "$2" | cut -d' ' -f1)" ]
}
stamp() {
    mkdir -p "$K/.adds/kk"
    sha256sum "$2" | cut -d' ' -f1 > "$K/.adds/kk/$1.sha256"
}

kk_install() {
    # NickelMenu: Kobo installs KoboRoot.tgz on the next restart after eject.
    # Left alone when it is already there (it writes .adds/nm/doc), with its config.
    if [ ! -f "$K/.adds/nm/doc" ]; then
        echo "install NickelMenu (on the next Kobo restart)"
        cp "$REPO/.cache/KoboRoot-nickelmenu.tgz" "$K/.kobo/KoboRoot.tgz"
    fi
    mkdir -p "$K/.adds/nm"
    cp "$PROFILE/device/nm/koreader" "$K/.adds/nm/koreader"

    # KOReader: unzip over the old copy, so settings and books' notes stay.
    ko="$REPO/.cache/koreader-kobo.zip"
    if ! stamp_ok koreader "$ko"; then
        echo "install KOReader"
        unzip -q -o "$ko" 'koreader/*' -d "$K/.adds/"
        stamp koreader "$ko"
    fi

    # kobo.koplugin's user patches (startup support for its virtual paths).
    kp="$REPO/.cache/kobo-patches.zip"
    if ! stamp_ok kobo-patches "$kp"; then
        echo "install kobo.koplugin patches"
        mkdir -p "$K/$KK_KO_DIR/patches"
        unzip -q -o "$kp" -d "$K/$KK_KO_DIR/patches/"
        stamp kobo-patches "$kp"
    fi
    # Our own user patches.
    mkdir -p "$K/$KK_KO_DIR/patches"
    cp "$PROFILE"/device/patches/*.lua "$K/$KK_KO_DIR/patches/"

    # Also in copies like "Kobo eReader.conf.calibre", which a NickelMenu item may
    # copy over the live file. "Kobo eReader.conf_bck" is a backup: left alone.
    for conf in "$K/$KOBO_CONF" "$K/$KOBO_CONF".*; do
        [ -f "$conf" ] || continue
        if ! grep -q '^ExcludeSyncFolders=' "$conf"; then
            echo "add ExcludeSyncFolders to ${conf#"$K"/}"
            printf '\n[FeatureSettings]\n%s\n' "$EXCLUDE" >> "$conf"
        fi
    done
}

# Lua files that must still compile after the deploy, one per line.
kk_check_files() {
    echo "$K/$KK_KO_DIR/settings.reader.lua"
    echo "$K/$KK_KO_DIR/settings/gestures.lua"
    echo "$K/$KK_KO_DIR/settings/ZenOS/config.lua"
    echo "$K/$KK_KO_DIR/plugins/ink-away.koplugin/main.lua"
    echo "$K/$KK_KO_DIR/plugins/zenos.koplugin/main.lua"
    echo "$K/$KK_KO_DIR/plugins/kobo.koplugin/main.lua"
    for f in "$K/$KK_KO_DIR"/patches/*.lua; do echo "$f"; done
}
