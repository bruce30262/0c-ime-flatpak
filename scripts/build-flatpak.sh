#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source ./config.sh
[[ $arch = x86_64 && $(uname -m) = "$arch" ]] || { echo "This build uses x86_64 Go, WebKitGTK and 0C binaries" >&2; exit 1; }
flatpak info --show-metadata "$app//$branch" | python3 scripts/check-host.py "$app" "$branch" "$addon_dir"
sdk=$(flatpak info --show-sdk "$app//$branch")
runtime=$(flatpak info --show-runtime "$app//$branch")
[[ $sdk = "$sdk_ref" && $runtime = "$platform_ref" ]] || { echo "Unexpected Fcitx5 SDK/runtime: $sdk $runtime" >&2; exit 1; }
flatpak info "$sdk" >/dev/null
mkdir -p .cache out
tmp=$(mktemp -d "$PWD/.cache/build.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
src=$tmp/stage
mkdir -p "$src"
source scripts/prepare-source.sh
bash scripts/webkit.sh "$src/gui"
bash scripts/build-settings.sh "$src" "$tmp/settings"
mkdir -p "$src/flatpak" "$src/patches"
cp config.sh "$src/"
cp flatpak/{addon.metainfo.xml.in,launch,settings-launch,package.sh,finish.sh} "$src/flatpak/"
cp patches/{sandbox.patch,tray-icons.patch,tray-icons.h} "$src/patches/"
python3 scripts/render.py "$src"
flatpak build-init --type=extension "$tmp/build" "$id" "$sdk" "$app" "$branch"
grep -Fxq "runtime=$runtime" "$tmp/build/metadata"
flatpak build --unshare=network --filesystem="$src:ro" --env=SOURCE_DATE_EPOCH="$SOURCE_DATE_EPOCH" --env=JOBS="${JOBS:-6}" "$tmp/build" bash "$src/flatpak/package.sh" "$src"
flatpak run --sandbox --unshare=network --filesystem="$tmp/build/files:ro" --command=bash "$app" -ec '
    export LD_LIBRARY_PATH="$1/webkit:$LD_LIBRARY_PATH"
    for bin in "$1/libexec/0c/0c-settings" "$1"/webkit/{WebKit*Process,libwebkit2gtkinjectedbundle.so}; do
        deps=$(ldd "$bin" 2>&1)
        if grep -q "not found" <<<"$deps"; then echo "$deps"; exit 1; fi
    done
' bash "$tmp/build/files"
python3 -B tests/check-build-paths.py "$tmp/build/files"
python3 -B tests/check-package.py "$tmp/build"
flatpak build-export --runtime --files=files "$tmp/repo" "$tmp/build" "$branch"
flatpak build-bundle --runtime "$tmp/repo" "$tmp/$bundle" "$id" "$branch"
mv "$tmp/$bundle" out/
(cd out && sha256sum "$bundle" | tee SHA256SUMS)
