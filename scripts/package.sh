#!/usr/bin/env bash
# Builds the installable ZIP of one commit: FramesUI/ and FramesUI_Widgets/,
# ready to extract into Interface/AddOns, and its SHA-256 file. The gallery,
# specs and scripts stay out. Working-tree changes do too.
#
#   bash scripts/package.sh <commit> <version> <output directory>
#
# Prints the ZIP's path.
set -euo pipefail

die() { echo "package: $*" >&2; exit 1; }

[[ $# -eq 3 ]] || die "usage: package.sh <commit> <version> <output directory>"
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
version="$2"
[[ "$version" =~ ^[0-9A-Za-z.-]+$ ]] || die "not a version: $version"
mkdir -p "$3"
output="$(cd "$3" && pwd)"
archive="$output/FramesUI-$version.zip"
[[ ! -e "$archive" ]] || die "$archive exists"

scratch="$(mktemp -d)"
trap 'rm -rf -- "$scratch"' EXIT
git -C "$repo" archive --format=tar "$1" FramesUI FramesUI_Widgets THIRD_PARTY_NOTICES.md | tar -x -C "$scratch"
# Only addon folders go at the top of the ZIP: it unpacks into AddOns.
mv "$scratch/THIRD_PARTY_NOTICES.md" "$scratch/FramesUI/THIRD_PARTY_NOTICES.md"

# Every file a TOC lists must be there.
for addon in FramesUI FramesUI_Widgets; do
	while IFS= read -r line; do
		line="${line%$'\r'}"
		[[ -z "$line" || "$line" == \#* ]] && continue
		[[ -f "$scratch/$addon/${line//\\//}" ]] || die "$addon.toc lists a missing file: $line"
	done <"$scratch/$addon/$addon.toc"
done

(cd "$scratch" && zip -Xqr "$archive" FramesUI FramesUI_Widgets)
(cd "$output" && sha256sum "$(basename "$archive")" >"$(basename "$archive").sha256")
echo "$archive"
