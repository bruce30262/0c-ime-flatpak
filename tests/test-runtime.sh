#!/usr/bin/env bash
# Replay the installed add-on's metadata against a tiny, offline Flatpak repository.
set -euo pipefail
project=$(realpath "$(dirname "$0")/..")
source "$project/config.sh"
metadata=$(realpath "${1:?Pass the installed ZeroC metadata file}")
root=$(mktemp -d)
trap 'rm -r -- "$root"' EXIT
root=$(realpath "$root")
cd "$root"

# Keep even --unused confined to the fixture installation.
export HOME="$root" FLATPAK_USER_DIR="$root/user" FLATPAK_SYSTEM_DIR="$root/system"
export FLATPAK_CONFIG_DIR="$root/config" XDG_RUNTIME_DIR="$root/run"
unset XDG_DATA_HOME XDG_CACHE_HOME XDG_CONFIG_HOME DBUS_SESSION_BUS_ADDRESS
mkdir -m700 run config system
mkdir -p tree/files tree/export
echo fixture > tree/files/marker

for ref in "$platform_ref" "$gnome_platform_ref"; do
    printf '[Runtime]\nname=%s\n' "${ref%%/*}" > tree/metadata
    flatpak build-export --runtime --files=files repo tree "${ref##*/}" >/dev/null
done
cat > tree/metadata <<EOF
[Application]
name=$app
runtime=$platform_ref
command=true

[Extension $app.Addon]
directory=$addon_dir
subdirectories=true
no-autodownload=true
version=$branch
EOF
flatpak build-export --files=files repo tree "$branch" >/dev/null
other=org.example.GnomeApp
cat > tree/metadata <<EOF
[Application]
name=$other
runtime=$gnome_platform_ref
command=true
EOF
flatpak build-export --files=files repo tree "$branch" >/dev/null
flatpak remote-add --user --no-gpg-verify fixtures "$root/repo"
flatpak install --user --noninteractive fixtures "$app//$branch"

# The local bundle is independent of the remote supplying the runtimes.
cp "$metadata" tree/metadata
"$project/scripts/export-extension.sh" addon-repo tree >/dev/null
flatpak build-bundle --runtime addon-repo addon.flatpak "$id" "$branch"
check_refs() {
    flatpak list --user --columns=ref | LC_ALL=C sort > installed
    printf '%s\n' "$app/$arch/$branch" "$platform_ref" "$@" | LC_ALL=C sort | diff -u - installed
}
check_refs
flatpak install --user --noninteractive --bundle addon.flatpak
check_refs "$id/$arch/$branch" "$gnome_platform_ref"
flatpak uninstall --user --noninteractive --unused
check_refs "$id/$arch/$branch" "$gnome_platform_ref"
flatpak uninstall --user --noninteractive "$id//$branch"
flatpak uninstall --user --noninteractive --unused
check_refs
echo 'PASS automatic GNOME runtime installation, retention and cleanup'

# A shared runtime must survive both removing ZeroC and cleaning unused refs.
flatpak install --user --noninteractive fixtures "$other//$branch"
flatpak install --user --noninteractive --bundle addon.flatpak
check_refs "$other/$arch/$branch" "$id/$arch/$branch" "$gnome_platform_ref"
flatpak uninstall --user --noninteractive "$id//$branch"
flatpak uninstall --user --noninteractive --unused
check_refs "$other/$arch/$branch" "$gnome_platform_ref"
flatpak uninstall --user --noninteractive "$other//$branch"
flatpak uninstall --user --noninteractive --unused
check_refs
echo 'PASS shared GNOME runtime retained until the last consumer is removed'
