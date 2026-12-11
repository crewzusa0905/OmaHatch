#!/bin/bash
# Publishes target/OmaHatch.dmg (and OmaHatch.dmg.sha256) as a GitHub release
# of the commit it was built from.
#
#   dist/release.sh [-n NOTES.md] [-d]
#
# Build the app and its disk image first (dist/bundle.sh, dist/dmg.sh). The
# version is the workspace's (Cargo.toml), the tag v<version>. Needs gh,
# logged in, and a clean tree whose head is pushed: the tag names what
# anyone can fetch, and the image should be built from it. -d makes a draft,
# which nobody sees until it is published; the build workflow does that for
# a pushed tag.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
notes= kind=--latest
while [ $# -gt 0 ]; do
    case "$1" in
        -n) notes=$2; shift 2 ;;
        -d) kind=--draft; shift ;;
        *) echo "usage: release.sh [-n NOTES.md] [-d]" >&2; exit 2 ;;
    esac
done
dmg="target/OmaHatch.dmg"
[ -f "$dmg" ] || { echo "no $dmg: run dist/bundle.sh and dist/dmg.sh" >&2; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "the tree has changes" >&2; exit 1; }
# A workflow's checkout is of a commit that was pushed.
if [ -z "${GITHUB_ACTIONS:-}" ]; then
    git fetch -q origin
    [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || { echo "head is not origin/main: push first" >&2; exit 1; }
fi
head=$(git rev-parse --short HEAD)
version=$(sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml | head -1)
tag=v$version
sum=$(shasum -a 256 "$dmg" | cut -d' ' -f1)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
body="$tmp/notes.md"
shafile="$tmp/OmaHatch.dmg.sha256"
printf '%s  %s\n' "$sum" "$(basename "$dmg")" > "$shafile"
{
    printf '%s\n\n' 'OmaHatch — Run the Omarchy desktop on your Mac.' 'An unofficial macOS app based on Underlay.' \
        'Mac で Omarchy を動かす、Underlay ベースの非公式アプリ'
    if [ -n "$notes" ]; then
        cat "$notes"
        printf '\n\n'
    fi
    cat <<NOTES
**Install.** Open the image and drag OmaHatch to Applications. macOS blocks
the first launch; allow it with

    xattr -dr com.apple.quarantine "/Applications/OmaHatch.app"

or under System Settings, Privacy & Security, Open Anyway. Apple silicon,
macOS 26 or later. On first launch, OmaHatch downloads and builds a fresh
Omarchy system from official repositories.

\`OmaHatch.dmg\` sha256 \`$sum\`, built from $head.
NOTES
} > "$body"
# A workflow builds a tag that exists, and names it: asked to place the
# release at a commit, GitHub refuses a workflow's token whenever that
# commit's workflows are not the default branch's.
if [ -n "${GITHUB_ACTIONS:-}" ]; then at=(--verify-tag); else at=(--target "$(git rev-parse HEAD)"); fi
gh release create "$tag" "$dmg" "$shafile" "${at[@]}" --title "OmaHatch $version" \
    --notes-file "$body" $kind
