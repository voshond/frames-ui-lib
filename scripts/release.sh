#!/usr/bin/env bash
# Tags origin/main as the next FramesUI release and makes its GitHub release.
# The tag is v1.<MINOR>.<patch>: MINOR from FramesUI/Core/Init.lua, patch one
# above the newest tag with that MINOR (0 for a new MINOR). Addons pin the
# printed SHA in .framesui-version (see README, "Using FramesUI in an addon").
# The release carries the installable ZIP and its checksum (scripts/package.sh).
#
#   bash scripts/release.sh [--dry-run]
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
dry=0
[[ "${1:-}" == "--dry-run" ]] && dry=1

git fetch --quiet --tags origin main
sha="$(git rev-parse origin/main)"
minor="$(git show "$sha:FramesUI/Core/Init.lua" | grep -m1 -oE '"FramesUI-1\.0", [0-9]+' | grep -oE '[0-9]+$')"
[[ -n "$minor" ]] || { echo "release: no MINOR in FramesUI/Core/Init.lua" >&2; exit 1; }

if tagged="$(git tag --points-at "$sha" 'v1.*' | head -n 1)" && [[ -n "$tagged" ]]; then
	echo "release: $sha is already $tagged" >&2
	exit 1
fi
last="$(git tag --list "v1.$minor.*" --sort=-v:refname | head -n 1)"
patch=0
[[ -n "$last" ]] && patch=$((${last##*.} + 1))
tag="v1.$minor.$patch"

echo "$sha # $tag"
((dry)) && exit 0
files="$(mktemp -d)"
trap 'rm -rf -- "$files"' EXIT
archive="$(bash scripts/package.sh "$sha" "$tag" "$files")"
gh release create "$tag" "$archive" "$archive.sha256" --repo voshond/frames-ui-lib --target "$sha" \
	--generate-notes --title "FramesUI $tag"
