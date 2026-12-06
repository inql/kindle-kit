#!/bin/sh
# Download the pinned third-party files from a vendor.lock into .cache/ and check their hashes.
#   tools/fetch.sh profiles/kindle-pw3/vendor.lock   (default: the shared vendor.lock)
set -eu
cd "$(dirname "$0")/.."
LOCK=${1:-vendor.lock}
mkdir -p .cache
grep -v '^#' "$LOCK" | while read -r name url sha; do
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
