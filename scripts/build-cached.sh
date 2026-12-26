#!/usr/bin/env bash
# Keep the SDK out of the desktop user's Flatpak installation.
set -euo pipefail
cd "$(dirname "$0")/.."
source ./config.sh
export FLATPAK_USER_DIR="$PWD/.cache/flatpak"
./scripts/install-deps.sh
exec ./scripts/build-flatpak.sh
