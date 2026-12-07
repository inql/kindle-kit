# Sourced by deploy.sh and tools/preview.sh. Jailbroken Kindle Paperwhite 3:
# adult and kids KOReader setups on ZenOS (profile.lua), switched with a PIN.
# deploy.sh sets $REPO, $PROFILE and $K (device root).
# shellcheck shell=sh
. "$REPO/platforms/kindle/platform.sh"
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
