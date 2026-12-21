#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
resources=Sources/InkDeskCore/Resources
version=0.3.93
integrity='c06pNSdBxcXv3dZSbXAVLE1/pmleRhOT6mXNZo6INKmvuKpYB65MwU/lO7830czCtjIiK9i+KR+3S+p0wtljrw=='
target="$resources/epub-$version.min.js"
if test -s "$target" && test -s "$resources/EPUBJS-LICENSE.txt"; then exit 0; fi
mkdir -p .build
tmp=$(mktemp -d .build/epubjs.XXXXXX)
trap 'rm -rf "$tmp"' EXIT
archive="${EPUBJS_ARCHIVE:-.build/epubjs-$version.tgz}"
if ! test -f "$archive"; then
    curl --fail --location --silent --show-error --retry 2 --max-time 90 \
        "https://registry.npmjs.org/epubjs/-/epubjs-$version.tgz" -o "$tmp/package.tgz"
    archive="$tmp/package.tgz"
fi
actual=$(openssl dgst -sha512 -binary "$archive" | openssl base64 -A)
if test "$actual" != "$integrity"; then
    echo "EPUB.js $version checksum mismatch" >&2
    exit 1
fi
tar -xOf "$archive" package/dist/epub.min.js > "$tmp/reader.js"
license=$(tar -tf "$archive" | grep -Ei '^package/license(\.md|\.txt)?$' | head -1)
test -n "$license"
tar -xOf "$archive" "$license" > "$tmp/license.txt"
test -s "$tmp/reader.js" && test -s "$tmp/license.txt" || exit 1
mv "$tmp/license.txt" "$resources/EPUBJS-LICENSE.txt"
mv "$tmp/reader.js" "$target"
