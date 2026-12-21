#!/bin/sh
set -eu

app=${1:-dist/InkDesk.app}
contents="$app/Contents"
executable="$contents/MacOS/InkDesk"
resources="$contents/Resources/InkDesk_InkDeskCore.bundle"

plutil -lint "$contents/Info.plist"
codesign --verify --deep --strict "$app"
test -s "$contents/Resources/ZIPFoundation-LICENSE.txt"
test -s "$contents/Resources/ZIPFoundation_ZIPFoundation.bundle/PrivacyInfo.xcprivacy"
case "${2:-full}" in
    full) test -s "$resources/epub-0.3.93.min.js" && test -s "$resources/EPUBJS-LICENSE.txt" || {
        echo "EPUB.js or its license is missing" >&2
        exit 1
    } ;;
    text) echo "Checking text reader build only" ;;
    *) echo "Unknown reader configuration" >&2; exit 1 ;;
esac
for file in Course.json Readings.json StopWords.json epub-reader.js jszip.min.js \
    JSZip-LICENSE.md zh-hans.lproj/Localizable.strings; do
    if ! test -s "$resources/$file"; then
        echo "Missing reader resource: $file" >&2
        exit 1
    fi
done
dependencies=$(otool -L "$executable")
if printf '%s\n' "$dependencies" | grep -Ei '^[[:space:]].*(libarchive|ZIPFoundation|/opt/homebrew/|/usr/local/)'; then
    echo "Unexpected runtime dependency in InkDesk" >&2
    exit 1
fi
