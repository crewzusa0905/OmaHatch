#!/bin/bash
# Packs the app into a disk image to hand out: the app beside a link to
# /Applications, so installing is one drag.
#
#   dist/dmg.sh [-a target/OmaHatch.app] [-o target/OmaHatch.dmg]
#
# The disk image inside the app is already compressed, so the image is
# stored as it is (UDRO) and not compressed a second time.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
app="$root/target/OmaHatch.app" out="$root/target/OmaHatch.dmg"
while getopts a:o: o; do
    case $o in a) app=$OPTARG ;; o) out=$OPTARG ;; *) exit 2 ;; esac
done
[ -d "$app" ] || { echo "no app at $app (dist/bundle.sh)" >&2; exit 1; }
codesign --verify --deep --strict "$app" || { echo "$app is not signed as a whole" >&2; exit 1; }

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp -R "$app" "$stage/"
ln -s /Applications "$stage/Applications"
rm -f "$out"
hdiutil create -quiet -volname "OmaHatch" -srcfolder "$stage" -fs HFS+ -format UDRO "$out"
echo "built $out ($(du -h "$out" | cut -f1))"
