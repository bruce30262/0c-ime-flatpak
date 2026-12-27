#!/usr/bin/env bash
# Install only the build dependencies missing from the selected Flatpak installations.
set -euo pipefail
cd "$(dirname "$0")/.."
source ./config.sh
[[ $(uname -m) == "$arch" ]] || { echo "Requires $arch Linux" >&2; exit 1; }
missing=()
for ref in "$app//$branch" "$sdk_ref" "$gnome_ref" "$gnome_platform_ref" "$rust_ref"; do
    if ! flatpak info "$ref" >/dev/null 2>&1; then missing+=("$ref"); fi
done
if (( ${#missing[@]} )); then
    flatpak remote-add --user --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
    flatpak install --user --noninteractive --no-related flathub "${missing[@]}"
fi
