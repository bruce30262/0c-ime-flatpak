#!/usr/bin/env bash
# Only install in a dedicated installation, never replace a user's existing extension.
set -euo pipefail
cd "$(dirname "$0")/.."
source ./config.sh
: "${FLATPAK_USER_DIR:?Set FLATPAK_USER_DIR to a disposable user installation}"
if flatpak info "$id" >/dev/null 2>&1; then
    echo "An existing ZeroC extension is visible. Use a clean test environment." >&2
    exit 1
fi
(cd out && sha256sum -c SHA256SUMS)
flatpak install --user --noninteractive --bundle "${1:-out/$bundle}"
dir=$(mktemp -d)
cleanup() {
    flatpak uninstall --user --noninteractive "$id//$branch" >/dev/null
    rm -r -- "$dir"
}
trap cleanup EXIT
old=$(flatpak info --user --show-commit "$id//$branch")
mkdir -p "$dir/run$runtime_dir"
cp tests/test-update.py "$dir/"
check_update() {
    flatpak run --sandbox --unshare=network --filesystem="$dir" --command=env "$app//$branch" \
        HOME="$dir" XDG_CONFIG_HOME="$dir/config" XDG_DATA_HOME="$dir/data" \
        XDG_RUNTIME_DIR="$dir/run" python3 -B "$dir/test-update.py" "$prefix" "$1" "$upstream_version"
}
check_update seed
(cd "$dir/data/zeroc/.local/share" && sha256sum 0c/settings.json zuin/vocab.json > "$dir/before")
flatpak install --user --noninteractive --reinstall --bundle "out/$bundle"
new=$(flatpak info --user --show-commit "$id//$branch")
if [[ $# -gt 0 && $old == "$new" ]]; then echo 'Expected a different commit' >&2; exit 1; fi
echo "Flatpak commit $old -> $new"
(cd "$dir/data/zeroc/.local/share" && sha256sum -c "$dir/before")
check_update verify
location=$(flatpak info --user --show-location "$id//$branch")
python3 -B tests/check-build-paths.py "$location/files"
unset WAYLAND_DISPLAY WAYLAND_SOCKET PYTHONOPTIMIZE
export XDG_SESSION_TYPE=x11 NO_AT_BRIDGE=1
timeout 240 dbus-run-session -- xvfb-run -a bash tests/input-session.sh
