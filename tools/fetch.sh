#!/bin/sh
# Download the pinned third-party files from vendor.lock into .cache/ and check their hashes.
set -eu
cd "$(dirname "$0")/.."
mkdir -p .cache
grep -v '^#' vendor.lock | while read -r name url sha; do
    [ -n "$name" ] || continue
    f=.cache/$name
    if [ ! -f "$f" ] || ! echo "$sha  $f" | sha256sum -c --status; then
        echo "fetch $name"
        curl -fsSL -o "$f.part" "$url"
        mv "$f.part" "$f"
    fi
    echo "$sha  $f" | sha256sum -c --quiet || { echo "hash mismatch: $name" >&2; exit 1; }
done
echo "vendor files ok"
