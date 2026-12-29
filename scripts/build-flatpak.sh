#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source ./config.sh
repo_only=false
if [[ $# == 1 && $1 == --repo-only ]]; then
    repo_only=true
    [[ ! -e out/unsigned && ! -L out/unsigned ]] || { echo "out/unsigned already exists" >&2; exit 1; }
elif (( $# )); then
    echo "Usage: $0 [--repo-only]" >&2
    exit 2
fi
[[ $arch = x86_64 && $(uname -m) = "$arch" ]] || { echo "This build uses x86_64 Go and 0C binaries" >&2; exit 1; }
flatpak info --show-metadata "$app//$branch" | python3 scripts/check-host.py "$app" "$branch" "$addon_dir"
sdk=$(flatpak info --show-sdk "$app//$branch")
runtime=$(flatpak info --show-runtime "$app//$branch")
[[ $sdk = "$sdk_ref" && $runtime = "$platform_ref" ]] || { echo "Unexpected Fcitx5 SDK/runtime: $sdk $runtime" >&2; exit 1; }
for ref in "$sdk" "$gnome_ref" "$gnome_platform_ref" "$rust_ref"; do flatpak info "$ref" >/dev/null; done
mkdir -p .cache out
tmp=$(mktemp -d "$PWD/.cache/build.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
src=$tmp/stage
mkdir -p "$src"
source scripts/prepare-source.sh
bash scripts/build-settings.sh "$src" "$tmp/settings"
mkdir -p "$src/flatpak"
cp config.sh "$src/"
cp flatpak/{addon.metainfo.xml.in,0c-handover,launch,settings-launch,settings-spawn,package.sh,finish.sh} "$src/flatpak/"
python3 scripts/render.py "$src"
flatpak build-init --type=extension "$tmp/build" "$id" "$sdk" "$app" "$branch"
grep -Fxq "runtime=$runtime" "$tmp/build/metadata"
flatpak build --unshare=network --filesystem="$src:ro" --env=SOURCE_DATE_EPOCH="$SOURCE_DATE_EPOCH" --env=JOBS="${JOBS:-6}" "$tmp/build" bash "$src/flatpak/package.sh" "$src"
# Build the addon against KDE, then verify the GUI with the exact runtime used at launch.
flatpak run --sandbox --unshare=network --filesystem="$tmp/build/files:ro" \
    --runtime="$gnome_platform_ref" --command=bash "$app//$branch" -ec '
    deps=$(LC_ALL=C ldd "$1/libexec/0c/0c-settings" 2>&1)
    if grep -q "not found" <<<"$deps" || ! grep -Eq "libwebkit2gtk-.* => /usr/" <<<"$deps"; then
        echo "$deps" >&2
        exit 1
    fi
' bash "$tmp/build/files"

# Extra Data triggers dependency resolution on bundle install. The related ref
# keeps GNOME in use during cleanup without deleting it with the addon.
sed -i "s|^runtime=.*|runtime=$gnome_platform_ref|" "$tmp/build/metadata"
cat >>"$tmp/build/metadata" <<EOF

[Extra Data]
NoRuntime=false

[Extension $gnome_platform]
directory=gnome
version=$gnome
no-autodownload=true
autodelete=false
EOF
python3 -B tests/check-build-paths.py "$tmp/build/files"
python3 -B tests/check-package.py "$tmp/build"
scripts/export-extension.sh "$tmp/repo" "$tmp/build"
if $repo_only; then
    # Preserve the exact export for testing and signing. Do not replace a concurrent build.
    mv -Tn "$tmp/repo" out/unsigned
    [[ ! -e $tmp/repo ]] || { echo "out/unsigned already exists" >&2; exit 1; }
    exit 0
fi
flatpak build-bundle --runtime "$tmp/repo" "$tmp/$bundle" "$id" "$branch"
mv "$tmp/$bundle" out/
(cd out && sha256sum "$bundle" | tee SHA256SUMS)
