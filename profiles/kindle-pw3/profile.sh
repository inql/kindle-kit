# Sourced by deploy.sh. Jailbroken Kindle Paperwhite 3: adult and kids
# KOReader setups on ZenOS. deploy.sh sets $REPO, $PROFILE and $K (device root).
# shellcheck shell=sh
KK_LABEL=Kindle                 # USB disk label
KK_KO_DIR=koreader              # KOReader folder on the device; plugins go in its plugins/
KK_BACKUP_SUBDIR=kindle-backups # ~/kindle-backups unless KK_BACKUP_DIR is set
# Plugins: plugins.lua (catalog and picker, see tools/plugins.lua).

kk_preflight() {
    [ -s "$K/koreader/kids-pin.txt" ] || { echo "Missing koreader/kids-pin.txt. Put the PIN digits in it first." >&2; exit 1; }
}

# Files to back up, relative to $K.
kk_backup_files() {
    (cd "$K" && find koreader koreader-kids documents -maxdepth 3 \
        \( -name '*.lua' -o -name '*.sh' -o -name '*.txt' -o -name .kids-mode \) \
        -not -path '*/plugins/*' -not -name '*.sdr')
}

kk_install() {
    for d in koreader koreader-kids; do
        mkdir -p "$K/$d/patches"
        cp "$PROFILE"/device/patches/both/*.lua "$K/$d/patches/"
    done
    cp "$PROFILE"/device/patches/kids/*.lua "$K/koreader-kids/patches/"
    cp "$PROFILE"/device/patches/adult/*.lua "$K/koreader/patches/"
    mkdir -p "$K/koreader/kk"
    cp "$REPO"/lib/kk/*.lua "$K/koreader/kk/"
    cp "$PROFILE"/device/documents/*.sh "$K/documents/"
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
    # Help card (adult library), rewritten on every deploy.
    mkdir -p "$K/documents/Books"
    cp "$PROFILE"/device/documents/Books/*.html "$K/documents/Books/"
    mkdir -p "$K/documents/Books/Kids"

    # Dictionaries (adult): FreeDict PL/EN StarDict packs, reinstalled when the pin changes.
    for d in eng-pol pol-eng; do
        pack="$REPO/.cache/freedict-$d.stardict.tar.xz"
        dest="$K/koreader/data/dict/$d"
        sum=$(sha256sum "$pack" | cut -d' ' -f1)
        if [ "$(cat "$dest/.kk-sha256" 2>/dev/null)" != "$sum" ]; then
            rm -rf "$dest"
            mkdir -p "$K/koreader/data/dict"
            tar -xJf "$pack" -C "$K/koreader/data/dict"
            echo "$sum" > "$dest/.kk-sha256"
            echo "install dictionary $d"
        fi
    done

    # News (adult): the feed list lives in config/local.lua (news_feeds), the
    # News downloader saves into documents/News (custom_dl_dir in adult.lua).
    mkdir -p "$K/documents/News"
    if luajit "$PROFILE/news.lua" "$REPO" "${KK_LOCAL:-$PROFILE/config/local.lua}" \
            "$K/documents/News/feed_config.lua"; then
        echo "news feeds written"
    fi
}

# Lua files that must still compile after the deploy, one per line.
kk_check_files() {
    for f in "$K"/koreader/patches/*.lua "$K"/koreader-kids/patches/*.lua "$K"/koreader/kk/*.lua; do echo "$f"; done
    for d in koreader koreader-kids; do
        echo "$K/$d/settings.reader.lua"
        echo "$K/$d/settings/gestures.lua"
        echo "$K/$d/settings/ZenOS/config.lua"
    done
}
