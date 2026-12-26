#!/usr/bin/env bash
# Exercise the raw patches on the host, using the verified source cached by build-flatpak.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
source ./config.sh
[[ ! -e /.flatpak-info ]] || { echo 'Run this test outside Flatpak' >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
upstream=0c-ime-$version
tar -xf ".cache/$upstream.tar.xz" -C "$tmp" "$upstream/internal/product" \
    "$upstream/platforms/linux-fcitx5/"{src,third_party}
fcitx="$tmp/$upstream/platforms/linux-fcitx5"
for patchname in sandbox tray-icons; do
    patch --batch -d "$fcitx/src" -p1 --fuzz=0 < "patches/$patchname.patch"
done
# Native builds need neither the generated Flatpak configuration nor the tray header.
cp -R flatpak config.sh "$tmp/"
echo 'prefix=./mock-addon' >> "$tmp/config.sh"
python3 scripts/render.py "$tmp"
cp patches/tray-icons.h "$tmp/flatpak/"
cd "$tmp"
cat > probe.cpp <<'CPP'
#include "client.cpp"  // also exercise the translation-unit-local runtimeDir()
#include <iostream>
#if defined(ZC_FLATPAK) && ZC_FLATPAK
#include "tray-icons.h"
// Simulate Flatpak's marker without root, a container, or edits to the patched code.
extern "C" int __real_access(const char *, int);
extern "C" int __wrap_access(const char *path, int mode) {
    if (std::string_view(path) == "/.flatpak-info") return std::getenv("TEST_SANDBOX") ? 0 : -1;
    return __real_access(path, mode);
}
#endif

int main() {
    const auto dirs = zuin::defaultInstallDirs();
    std::cout << dirs.home << '\n' << dirs.libexec << '\n' << dirs.data << '\n'
              << zuin::runtimeDir() << '\n';
#if defined(ZC_FLATPAK) && ZC_FLATPAK
    if (std::getenv("TEST_SANDBOX")) {
        std::cout << zuin::locateServer(dirs).path << '\n' << zuin::locateUpdater(dirs) << '\n';
        ZeroCTrayIcons icons;
        const auto name = icons.resolve("0c-zhuyin");
        if (name == "0c-zhuyin") std::cout << name << '\n';
        else {
            if (!std::filesystem::is_regular_file(name)) return 1;
            std::cout << std::filesystem::path(name).parent_path().parent_path().string() << '\n';
        }
    }
#endif
}
CPP
unset TEST_SANDBOX
export HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp/run"
icons=mock-addon/share/icons/hicolor/scalable/status
mkdir -p mock-addon/bin "$icons" "$XDG_RUNTIME_DIR$runtime_dir" "$HOME/.local/bin"
touch "$icons"/0c-{zhuyin,english}.svg
touch {mock-addon/bin,"$HOME/.local/bin"}/0c-{server,update}
chmod +x {mock-addon/bin,"$HOME/.local/bin"}/0c-{server,update}
for mode in unset 0 1; do
    flags=()
    if [[ $mode != unset ]]; then flags+=("-DZC_FLATPAK=$mode"); fi
    if [[ $mode == 1 ]]; then flags+=(-Iflatpak -Wl,--wrap=access); fi
    "${CXX:-c++}" -std=c++20 "${flags[@]}" -I"$fcitx/src" -I"$fcitx/third_party" \
        -I"$upstream/internal/product" '-DZC_SYSTEM_LIBEXECDIR="/opt/libexec/0c"' \
        '-DZC_SYSTEM_DATADIR="./mock-addon/share/0c"' probe.cpp "$fcitx/src/locate.cpp" -o probe
    printf '%s\n' "$HOME" /opt/libexec/0c ./mock-addon/share/0c "$XDG_RUNTIME_DIR" > expected
    env -u FLATPAK_ID ./probe | diff -u expected -
    FLATPAK_ID="$app" ./probe | diff -u expected -
    printf '%s\n' '' /opt/libexec/0c ./mock-addon/share/0c /tmp > expected
    env -u HOME -u XDG_RUNTIME_DIR FLATPAK_ID="$app" ./probe | diff -u expected -
    echo "PASS host install and socket paths (ZC_FLATPAK=$mode)"
done

export TEST_SANDBOX=1 FLATPAK_ID=$app
printf '%s\n' '' ./mock-addon/bin ./mock-addon/share/0c "$XDG_RUNTIME_DIR$runtime_dir" \
    ./mock-addon/bin/0c-{server,update} "$XDG_RUNTIME_DIR$runtime_dir" > expected
./probe | diff -u expected -
[[ -z $(find "$XDG_RUNTIME_DIR" -name 'zeroc-icons-*' -print -quit) ]]
printf '%s\n' '' '' '' '' '' '' 0c-zhuyin > expected
FLATPAK_ID=org.test.Other ./probe | diff -u expected -
env -u XDG_RUNTIME_DIR ./probe | diff -u expected -
chmod -x mock-addon/bin/0c-update
./probe | diff -u expected -
echo "PASS simulated Flatpak paths, tray cleanup and isolation from native launchers"
