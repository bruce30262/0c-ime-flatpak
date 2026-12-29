#!/usr/bin/env bash
# Verify the shipped bundle offline, independently of the signing keyring.
set -euo pipefail
[[ $# == 4 ]] || { echo "Usage: $0 ASSETS_DIR EXPECTED_COMMIT BASE_URL/ PUBLIC_KEY_ASC" >&2; exit 2; }
source "$(dirname "$0")/../config.sh"
assets=$(realpath -- "$1")
expected=$2 url=$3 key=$4
[[ $expected =~ ^[0-9a-f]{64}$ && $url == */ ]]
(cd "$assets" && sha256sum "$bundle" | cmp - SHA256SUMS)

tmp=$(mktemp -d)
trap 'rm -r -- "$tmp"' EXIT
tmp=$(realpath -- "$tmp")
unset DBUS_SESSION_BUS_ADDRESS DISPLAY WAYLAND_DISPLAY
export HOME="$tmp/home" GNUPGHOME="$tmp/keys" XDG_RUNTIME_DIR="$tmp/run" LC_ALL=C
export XDG_CACHE_HOME="$tmp/cache" XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data"
export FLATPAK_USER_DIR="$tmp/user" FLATPAK_SYSTEM_DIR="$tmp/system" FLATPAK_CONFIG_DIR="$tmp/etc"
export FLATPAK_TRIGGERSDIR="$tmp/triggers" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$tmp/no-system-bus"
mkdir -m 700 "$HOME" "$GNUPGHOME" "$XDG_RUNTIME_DIR" "$FLATPAK_SYSTEM_DIR" "$FLATPAK_TRIGGERSDIR"
ostree init --repo="$FLATPAK_SYSTEM_DIR/repo" --mode=bare-user-only

flatpak install --user --noninteractive --no-pull --no-deps --no-related --bundle "$assets/$bundle"
ref=runtime/$id/$arch/$branch
[[ $(flatpak info --user --show-commit "$ref") == "$expected" ]]
origin=$(flatpak info --user --show-origin "$ref")
repo=$FLATPAK_USER_DIR/repo
[[ $(ostree --repo="$repo" remote show-url "$origin") == "${url}repo/" ]]
for option in gpg-verify gpg-verify-summary; do
    [[ $(ostree --repo="$repo" config get "remote \"$origin\".$option") == true ]]
done

# The installed origin must trust exactly the pinned public key.
gpg --batch --dearmor <"$key" >"$tmp/expected.gpg"
gpg --batch --no-autostart --no-default-keyring --keyring "$repo/$origin.trustedkeys.gpg" --export |
    cmp - "$tmp/expected.gpg"
verify=(ostree --repo="$tmp/verify")
"${verify[@]}" init --mode=archive
"${verify[@]}" remote add --gpg-import="$tmp/expected.gpg" pinned "file://$repo"
"${verify[@]}" pull-local --untrusted --commit-metadata-only --remote=pinned --gpg-verify "$repo" "$expected"
echo "PASS signed bundle commit, origin and public key"
