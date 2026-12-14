#!/usr/bin/env bash
# Renders the gallery pages headlessly to .proof/ (PNG and an HTML sheet).
#   scripts/proof.sh [scenario filter...]
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_dir"
command -v rsvg-convert >/dev/null || echo 'rsvg-convert not found: writing SVG only.' >&2
command -v magick >/dev/null || command -v convert >/dev/null \
	|| echo 'ImageMagick not found: the border art renders as placeholders.' >&2
# wowproof caches texture conversions by file name only; drop ours so
# regenerated art shows.
rm -f .proof/.cache/*FramesUI_Art_*
exec luajit tests/proof/run.lua "$@"
