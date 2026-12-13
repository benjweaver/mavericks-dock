#!/bin/sh
# Publish the checked, tagged package to GitHub. Promote the same file to APT
# only after comparing the download. Site branches are managed separately.
set -eu
cd "$(dirname "$0")/.."
repo=benjweaver/mavericks-dock
version=$(awk '/^Version:/{print $2}' control)
tag=v$version
name=dev.benjweaver.mavericksdock_${version}_iphoneos-arm64.deb
deb=packages/rootless/$name
test "${1:-}" = "$tag"
test -z "$(git status --porcelain)"
test "$(git rev-parse HEAD)" = "$(git rev-parse "$tag^{commit}")"
scripts/check-package.sh
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
awk -v version="$version" '/^## / { if (keep) exit; keep = $2 == version; next } keep { print }' CHANGELOG.md > "$work/notes.md"
test -s "$work/notes.md"
gh release create "$tag" "$deb" --repo "$repo" --verify-tag \
    --title "Mavericks Dock $version" --notes-file "$work/notes.md"
gh release download "$tag" --repo "$repo" --pattern "$name" --dir "$work"
cmp "$deb" "$work/$name"
