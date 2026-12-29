#!/usr/bin/env bash
# Called by test-repo-update.sh after each localhost publication. Root and
# --user installs skip the helper that imports the temporary OSTree repo.
set -euo pipefail
tmp=${1:?expected fixture directory}
[[ $EUID != 0 && $tmp == /* && $HOME == "$tmp/home" && $XDG_RUNTIME_DIR == "$tmp/run" ]]
[[ $2 == http://127.0.0.1:*/project/ && ( $3 == first || $3 == second ) ]]

export FLATPAK_SYSTEM_DIR="$tmp/helper-system" FLATPAK_USER_DIR="$tmp/helper-user"
export FLATPAK_CONFIG_DIR="$tmp/helper-config" FLATPAK_RUN_DIR="$tmp/helper-run"
export FLATPAK_SYSTEM_CACHE_DIR="$tmp/helper-cache" XDG_CACHE_HOME="$tmp/cache-helper-$3"
export FLATPAK_SYSTEM_HELPER_ON_SESSION=1 DBUS_SYSTEM_BUS_ADDRESS="unix:path=$tmp/no-system-bus"
# Containers without /dev/fuse still use the system helper's verified import.
if [[ ! -r /dev/fuse || ! -w /dev/fuse ]]; then export FLATPAK_DISABLE_REVOKEFS=1; fi
mkdir -p -m 700 "$FLATPAK_SYSTEM_DIR" "$FLATPAK_CONFIG_DIR" "$FLATPAK_RUN_DIR"

exec dbus-run-session -- bash -s -- "$@" <<'TEST'
set -euo pipefail
source ./config.sh
tmp=$1 url=$2 stage=$3
for binary in /usr/libexec/flatpak-system-helper /usr/lib/flatpak/flatpak-system-helper /usr/lib/flatpak-system-helper; do
    if [[ -x $binary ]]; then break; fi
done
[[ -x $binary ]] || { echo 'Missing flatpak-system-helper' >&2; exit 1; }
"$binary" --session --no-idle-exit &
helper=$!
trap 'kill "$helper" 2>/dev/null || true; wait "$helper" || true' EXIT
gdbus wait --session --timeout 10 org.freedesktop.Flatpak.SystemHelper

if [[ $stage == first ]]; then
    flatpak remote-add --system --gpg-import="$tmp/pub.gpg" deps "file://$tmp/deps"
    flatpak install --system --noninteractive --bundle "$tmp/legacy.flatpak"
    [[ $(flatpak info --system --show-origin "$id") == zeroc-origin ]]
    flatpak remote-add --system zeroc "${url}zeroc.flatpakrepo"
    flatpak install --system --noninteractive --reinstall zeroc "$id//$branch"
else
    flatpak update --system --noninteractive "$id"
fi

expected=$(ostree --repo="$tmp/$stage/repo" rev-parse "runtime/$id/$arch/$branch")
[[ $(flatpak info --system --show-origin "$id") == zeroc ]]
[[ $(flatpak info --system --show-commit "$id") == "$expected" ]]
flatpak info --system "$gnome_platform_ref" >/dev/null
for option in gpg-verify gpg-verify-summary; do
    [[ $(ostree --repo="$FLATPAK_SYSTEM_DIR/repo" config get "remote \"zeroc\".$option") == true ]]
done
echo "PASS non-root system helper: $stage"
TEST
