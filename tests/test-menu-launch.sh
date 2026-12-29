#!/usr/bin/env bash
# Exercise the generated Fcitx5 wrapper with a stand-in for the official GUI.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "${TMPDIR:-/tmp}/0c menu.XXXXXXXX")
export TEST_PREFIX="$tmp"
source ./config.sh
# Never call the real host or open a desktop dialog in unit tests.
mkdir "$tmp/tools" "$tmp/run"
export PATH="$tmp/tools:$PATH" XDG_RUNTIME_DIR="$tmp/run"
cat > "$tmp/tools/zenity" <<'MOCK'
#!/bin/sh
printf '%s\n' "$@" > "$TEST_PREFIX/dialog"
test ! -f "$TEST_PREFIX/dialog-fail"
MOCK
chmod +x "$tmp/tools/zenity"
trap 'rm -rf -- "$tmp"' EXIT
cp -R config.sh flatpak "$tmp/"
python3 scripts/render.py "$tmp"
mkdir -p "$tmp/bin" "$tmp/libexec/0c"
sed 's|^base=.*|base="$TEST_PREFIX"|' "$tmp/flatpak/launch" > "$tmp/bin/0c-update"
cat > "$tmp/stand-in" <<'MOCK'
#!/bin/sh
echo "settings $*" >> "$LOG"
MOCK
chmod +x "$tmp/bin/"*
export LOG="$tmp/order"
if "$tmp/bin/0c-update" open-settings 2>"$tmp/missing"; then exit 1; fi
grep -q '找不到靈犀注音設定' "$tmp/missing"
for i in {1..50}; do [[ -s "$tmp/dialog" ]] && break; sleep .02; done
grep -q '找不到靈犀注音設定' "$tmp/dialog"
install -m755 "$tmp/stand-in" "$tmp/bin/0c-settings"
"$tmp/bin/0c-update" open-settings
for i in {1..50}; do grep -qs settings "$LOG" && break; sleep .02; done
"$tmp/bin/0c-update" open-settings vocab
for i in {1..50}; do grep -qs vocab "$LOG" && break; sleep .02; done
printf '%s\n' 'settings ' 'settings --page vocab' | cmp - "$LOG"
echo 'PASS missing GUI, direct settings and vocabulary menu actions'

# The upstream GUI reads user-dirs.dirs, not an XDG_DOWNLOAD_DIR environment variable.
inner="$tmp/libexec/0c/settings-launch"
sed 's|^base=.*|base="$TEST_PREFIX"|' "$tmp/flatpak/settings-launch" > "$inner"
chmod +x "$inner"
cat > "$tmp/libexec/0c/0c-settings" <<'MOCK'
#!/bin/sh
set -eu
test "$1" = --page && test "$2" = vocab
test "$XDG_CONFIG_HOME" = "$parent_config/zeroc-settings"
test -d "$XDG_DATA_HOME/zeroc/Downloads"
test "$(cat "$XDG_CONFIG_HOME/user-dirs.dirs")" = "XDG_DOWNLOAD_DIR=\"$XDG_DATA_HOME/zeroc/Downloads\""
MOCK
chmod +x "$tmp/libexec/0c/0c-settings"
export XDG_CONFIG_HOME="$tmp/config dir" XDG_DATA_HOME="$tmp/data dir"
export parent_config="$XDG_CONFIG_HOME"
mkdir -p "$parent_config"
echo unchanged > "$parent_config/user-dirs.dirs"
"$inner" --page vocab
echo preserved > "$XDG_DATA_HOME/zeroc/Downloads/test.txt"
"$inner" --page vocab
grep -qx preserved "$XDG_DATA_HOME/zeroc/Downloads/test.txt"
grep -qx unchanged "$parent_config/user-dirs.dirs"
# An unusable destination must not silently redirect exports back into tmpfs.
touch "$tmp/blocked"
if XDG_DATA_HOME="$tmp/blocked" "$inner" --page vocab 2>/dev/null; then exit 1; fi
echo 'PASS private persistent export directory and unchanged parent configuration'

# Test the KDE-side launcher without granting the test process host access.
spawn="$tmp/bin/0c-settings"
sed 's|^base=.*|base="$TEST_PREFIX"|' "$tmp/flatpak/settings-spawn" > "$spawn"
cat > "$tmp/tools/flatpak-spawn" <<'MOCK'
#!/bin/bash
set -eu
case "$*" in
    '--host --env=LC_ALL=C flatpak list --all --columns=ref,installation')
        cat "$TEST_PREFIX/installed"
        [[ ! -f "$TEST_PREFIX/list-fail" ]] ;;
    *'flatpak run '*)
        printf '%s\n' "$@" >"$TEST_PREFIX/args"
        [[ $MODE == ok ]] ;;
    '--host flatpak --version') [[ $MODE != denied ]] ;;
    '--host flatpak info --show-commit runtime/'*) [[ $MODE == failed ]] ;;
    *) echo "Unexpected host command: $*" >&2; exit 2 ;;
esac
MOCK
chmod +x "$tmp/tools/flatpak-spawn"
: >"$tmp/installed"
export MODE=ok
unset WEBKIT_DISABLE_DMABUF_RENDERER
XDG_SESSION_TYPE=x11 WAYLAND_DISPLAY=stale "$spawn" --page vocab
for arg in --env=XDG_SESSION_TYPE=x11 --nosocket=wayland --env=WAYLAND_DISPLAY= \
    --env=WEBKIT_DISABLE_DMABUF_RENDERER=1 "--runtime=$gnome_platform_ref" "--command=$inner"; do
    grep -Fxq -- "$arg" "$tmp/args"
done
printf '%s\n' "$app//$branch" --page vocab | cmp - <(tail -3 "$tmp/args")
XDG_SESSION_TYPE=wayland WAYLAND_DISPLAY=wayland-7 "$spawn"
grep -Fxq -- '--env=WAYLAND_DISPLAY=wayland-7' "$tmp/args"
if grep -qE 'nosocket=wayland|WEBKIT_DISABLE' "$tmp/args"; then exit 1; fi
echo 'PASS runtime, argument boundaries and X11/Wayland switching'

# Warnings are advisory. Preserve the requested page even when a check fails.
check_scope() {
    : >"$tmp/dialog"
    : >"$tmp/args"
    "$spawn" --page vocab 2>"$tmp/error"
    printf '%s\n' "$app//$branch" --page vocab | cmp - <(tail -3 "$tmp/args")
    if [[ -n ${1:-} ]]; then
        grep -Fxq -- --warning "$tmp/dialog"
        grep -Fq -- "$1" "$tmp/dialog"
    else
        [[ ! -s "$tmp/dialog" ]]
    fi
}
pair() {
    printf '%s\t%s\n' "$app/$arch/$branch" "$1" "$id/$arch/$branch" "$2" >"$tmp/installed"
}
pair user user
printf '%s\tsystem\n' "$app/other/$branch" "$id/$arch/other" >>"$tmp/installed"
check_scope
pair system system
check_scope
pair custom user
check_scope
pair system user
touch "$tmp/list-fail"
check_scope
rm "$tmp/list-fail"
touch "$tmp/dialog-fail"
check_scope 'flatpak install --system'
rm "$tmp/dialog-fail"
check_scope 'flatpak install --system'
check_scope
pair user system
check_scope 'flatpak install --user'
printf '%s\tsystem\n' "$app/$arch/$branch" >>"$tmp/installed"
check_scope 'Fcitx5：user + system'
pair user user
printf '%s\tsystem\n' "$id/$arch/$branch" >>"$tmp/installed"
check_scope '0C：user + system'
: >"$tmp/installed"
echo 'PASS same, mixed and duplicate scopes, failed checks and warning suppression'

expect_error() {
    : >"$tmp/dialog"
    if MODE=$1 "$spawn" 2>"$tmp/error"; then exit 1; fi
    grep -Fq -- "$2" "$tmp/error"
    grep -Fq -- "$2" "$tmp/dialog"
}
# A missing runtime should be repaired in the scope we recommended keeping.
for parent in system user; do
    for plugin in system user; do
        pair "$parent" "$plugin"
        expect_error missing "flatpak install --$parent flathub $gnome_platform_ref"
    done
done
expect_manual_scope() {
    expect_error missing "$1"
    if grep -q 'flatpak install' "$tmp/dialog"; then exit 1; fi
}
pair user system
printf '%s\tsystem\n' "$app/$arch/$branch" >>"$tmp/installed"
expect_manual_scope '雙重安裝'
pair custom custom
expect_manual_scope '--installation='
pair system system
touch "$tmp/list-fail"
expect_manual_scope '無法確認安裝範圍'
rm "$tmp/list-fail"
: >"$tmp/installed"
expect_manual_scope '無法確認安裝範圍'
echo 'PASS GNOME guidance for mixed scopes and no guessing for duplicate, named or unknown scopes'
expect_error denied 'org.freedesktop.Flatpak'
grep -Fq -- "flatpak run --runtime=$gnome_platform_ref --command=$inner $app//$branch" "$tmp/dialog"
expect_error failed '未能正常執行'
chmod -x "$inner"
expect_error ok '重新安裝'
echo 'PASS scoped install hints, blocked host access, failed launch and missing GUI'
