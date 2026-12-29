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
dir=$(mktemp -d)
installed=
cleanup() {
    if [[ ${installed:-} ]]; then flatpak uninstall --user --noninteractive "$id//$branch" >/dev/null; fi
    rm -r -- "$dir"
}
trap cleanup EXIT
dir=$(realpath -- "$dir")
flatpak --version
if (( $# )); then
    previous=(--bundle "$1")
else
    # Flatpak 1.14 rejects reinstalling an identical bundle. Use a distinct
    # commit, installed from the local repo to avoid recompressing the payload.
    start=$SECONDS
    ref=runtime/$id/$arch/$branch
    ostree init --repo="$dir/repo" --mode=archive-z2
    flatpak build-import-bundle "$dir/repo" "out/$bundle"
    target=$(ostree --repo="$dir/repo" rev-parse "$ref")
    flatpak build-commit-from --src-ref="$ref" --force --subject="Test baseline" --timestamp=2020-01-01 \
        "$dir/repo" "$ref"
    baseline=$(ostree --repo="$dir/repo" rev-parse "$ref")
    previous=("$dir/repo" "$id//$branch")
    echo "Prepared baseline in $((SECONDS - start)) seconds"
fi
flatpak install --user --noninteractive "${previous[@]}"
installed=1
old=$(flatpak info --user --show-commit "$id//$branch")
if (( $# == 0 )) && [[ $old != "$baseline" ]]; then
    echo "Expected baseline commit $baseline, got $old" >&2
    exit 1
fi
mkdir -p "$dir/run$runtime_dir"
cp tests/test-update.py "$dir/"
check_update() {
    flatpak run --sandbox --unshare=network --filesystem="$dir" --command=env "$app//$branch" \
        HOME="$dir" XDG_CONFIG_HOME="$dir/config" XDG_DATA_HOME="$dir/data" \
        XDG_RUNTIME_DIR="$dir/run" python3 -B "$dir/test-update.py" "$prefix" "$1" "$upstream_version"
}
check_update seed
(cd "$dir/data/zeroc/.local/share" && sha256sum 0c/settings.json zuin/vocab.json > "$dir/before")
flatpak install --user --noninteractive --bundle "out/$bundle"
new=$(flatpak info --user --show-commit "$id//$branch")
if [[ $old == "$new" ]]; then echo 'Expected a different commit' >&2; exit 1; fi
if (( $# == 0 )) && [[ $new != "$target" ]]; then
    echo "Expected target commit $target, got $new" >&2
    exit 1
fi
echo "Flatpak commit $old -> $new"
# Check the actual bundle as well as the small system-helper fixtures.
keys=$(ostree --repo="$FLATPAK_USER_DIR/repo" show --list-metadata-keys "$new")
if grep -Fxq xa.extra-data-sources <<<"$keys"; then
    echo 'Unexpected extra downloads in the exported bundle' >&2
    exit 1
fi
(cd "$dir/data/zeroc/.local/share" && sha256sum -c "$dir/before")
check_update verify
location=$(flatpak info --user --show-location "$id//$branch")
python3 -B tests/check-build-paths.py "$location/files"
bash tests/test-runtime.sh "$location/metadata"
flatpak info --show-commit "$gnome_platform_ref"
unset WAYLAND_DISPLAY WAYLAND_SOCKET PYTHONOPTIMIZE
export XDG_SESSION_TYPE=x11 NO_AT_BRIDGE=1
timeout -k 10 90 dbus-run-session -- xvfb-run -a "${GTK_PYTHON:-python3}" -B tests/test-settings.py
timeout 240 dbus-run-session -- xvfb-run -a bash tests/input-session.sh
