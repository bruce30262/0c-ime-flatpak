#!/usr/bin/env bash
set -euo pipefail
src=$1
source "$src/config.sh"
work=$(mktemp -d)
export PATH="$src/go/bin:$PATH" GOCACHE=$work/gocache GOPATH=$work/gopath GOTOOLCHAIN=local GOFLAGS='-mod=vendor -trimpath -buildvcs=false' GOPROXY=off
export PKG_CONFIG_PATH=/app/lib/pkgconfig:/app/share/pkgconfig
cp -R "$src/upstream" "$work/src"
cd "$work/src"
# Compile the native plugin without the Flatpak flags or generated include path.
# This output is a compatibility test only and is never installed.
make -C platforms/linux-fcitx5 BUILD="$work/native-check" CXXFLAGS="-O0 -g0" all
test -s "$work/native-check/lib0c.so"
# Make expands CPPFLAGS as shell words, so keep the checkout path out of it.
cp "$src/flatpak/flatpak-config.h" "$work/"
args=(CPPFLAGS="${CPPFLAGS:-} -DZC_FLATPAK=1 -I$work" PREFIX="$prefix" VERSION="$upstream_version" IBUS=0 SETTINGS=0 MODEL_DOWNLOAD=0)
make -j"${JOBS:-5}" "${args[@]}" build
python3 scripts/prepare_neural.py --platform linux-amd64 --worker build/system/qsel/0c-neural --dictionary assets/data --models models --out build/neural
make "${args[@]}" install
cp -r build/neural/{select,punct} "$prefix/share/0c/neural/"
bash "$src/flatpak/finish.sh" "$src"
