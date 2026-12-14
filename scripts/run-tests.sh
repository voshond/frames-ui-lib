#!/usr/bin/env bash
# Runs the specs (arguments go to the runner, see tests/run.lua).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
exec luajit tests/run.lua "$@"
