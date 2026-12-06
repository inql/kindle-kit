# Sourced by deploy.sh. Own Kobo Sage (firmware 4.38): KOReader next to Kobo's
# own software, started from NickelMenu, with the Ink Away pen plugin.
# Install steps follow the KOReader wiki, "Alternative Manual Installation Method
# based on NickelMenu". deploy.sh sets $REPO, $PROFILE and $K (device root).
# shellcheck shell=sh
KK_LABEL=KOBOeReader            # USB disk label
KK_KO_DIR=.adds/koreader        # KOReader folder on the device; plugins go in its plugins/
KK_REQUIRE_DIR=.kobo            # a Kobo has it before KOReader is installed
KK_BACKUP_SUBDIR=kobo-backups   # ~/kobo-backups unless KK_BACKUP_DIR is set
KK_PLUGINS="ink-away"           # <name>.koplugin.zip from vendor.lock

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
stamp_ok() {
    [ "$(cat "$K/.adds/kk/$1.sha256" 2>/dev/null)" = "$(sha256sum "$2" | cut -d' ' -f1)" ]
}
stamp() {
    mkdir -p "$K/.adds/kk"
    sha256sum "$2" | cut -d' ' -f1 > "$K/.adds/kk/$1.sha256"
}

kk_install() {
    # NickelMenu: Kobo installs KoboRoot.tgz on the next restart after eject.
    nm="$REPO/.cache/KoboRoot-nickelmenu.tgz"
    if ! stamp_ok nickelmenu "$nm"; then
        echo "install NickelMenu (on the next Kobo restart)"
        cp "$nm" "$K/.kobo/KoboRoot.tgz"
        stamp nickelmenu "$nm"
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

    if ! grep -q '^ExcludeSyncFolders=' "$K/$KOBO_CONF"; then
        echo "add ExcludeSyncFolders to $KOBO_CONF"
        printf '\n[FeatureSettings]\n%s\n' "$EXCLUDE" >> "$K/$KOBO_CONF"
    fi
}

# Lua files that must still compile after the deploy, one per line.
kk_check_files() {
    echo "$K/$KK_KO_DIR/settings.reader.lua"
    echo "$K/$KK_KO_DIR/plugins/ink-away.koplugin/main.lua"
}
