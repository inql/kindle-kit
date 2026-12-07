#!/bin/sh
# Minimal valid EPUB: make_epub.sh <out.epub> <title> [pages]
set -eu
out=$1; title=$2; pages=${3:-1}
body=""
i=2
while [ "$i" -le "$pages" ]; do
    body="$body<h2 style=\"page-break-before: always\">Page $i</h2><p>Test page $i of $pages.</p>"
    i=$((i + 1))
done
d=$(mktemp -d)
mkdir -p "$d/META-INF" "$d/OEBPS"
printf 'application/epub+zip' > "$d/mimetype"
cat > "$d/META-INF/container.xml" <<X
<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles></container>
X
cat > "$d/OEBPS/content.opf" <<X
<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>$title</dc:title><dc:creator>Tester</dc:creator><dc:language>en</dc:language><dc:identifier id="id">$title</dc:identifier></metadata><manifest><item id="c" href="c.xhtml" media-type="application/xhtml+xml"/></manifest><spine><itemref idref="c"/></spine></package>
X
cat > "$d/OEBPS/c.xhtml" <<X
<?xml version="1.0"?><html xmlns="http://www.w3.org/1999/xhtml"><head><title>$title</title></head><body><h1>$title</h1><p>Test page.</p>$body</body></html>
X
out_abs=$(cd "$(dirname "$out")" && pwd)/$(basename "$out")
(cd "$d" && zip -q -X0 "$out_abs" mimetype && zip -q -Xr9 "$out_abs" META-INF OEBPS)
rm -rf "$d"
