#!/usr/bin/env bash
# Exercise the generated Fcitx5 wrapper with a stand-in for the official GUI.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "${TMPDIR:-/tmp}/0c menu.XXXXXXXX")
export TEST_PREFIX="$tmp"
trap 'rm -rf -- "$tmp"' EXIT
cp -R config.sh flatpak patches "$tmp/"
python3 scripts/render.py "$tmp"
mkdir -p "$tmp/bin" "$tmp/libexec/0c"
sed 's|^base=.*|base="$TEST_PREFIX"|' "$tmp/flatpak/launch" > "$tmp/bin/0c-update"
cat > "$tmp/bin/0c-settings" <<'MOCK'
#!/bin/sh
echo "settings $*" >> "$LOG"
MOCK
chmod +x "$tmp/bin/"*
export LOG="$tmp/order"
if "$tmp/bin/0c-update" open-settings 2>"$tmp/missing"; then exit 1; fi
grep -q '找不到靈犀注音設定' "$tmp/missing"
cp "$tmp/bin/0c-settings" "$tmp/libexec/0c/0c-settings"
"$tmp/bin/0c-update" open-settings
for i in {1..50}; do grep -qs settings "$LOG" && break; sleep .02; done
"$tmp/bin/0c-update" open-settings vocab
for i in {1..50}; do grep -qs vocab "$LOG" && break; sleep .02; done
printf '%s\n' 'settings ' 'settings --page vocab' | cmp - "$LOG"
echo 'PASS missing GUI, direct settings and vocabulary menu actions'

# The upstream GUI reads user-dirs.dirs, not an XDG_DOWNLOAD_DIR environment variable.
sed 's|^base=.*|base="$TEST_PREFIX"|' "$tmp/flatpak/settings-launch" > "$tmp/bin/0c-settings"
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
"$tmp/bin/0c-settings" --page vocab
echo preserved > "$XDG_DATA_HOME/zeroc/Downloads/test.txt"
"$tmp/bin/0c-settings" --page vocab
grep -qx preserved "$XDG_DATA_HOME/zeroc/Downloads/test.txt"
grep -qx unchanged "$parent_config/user-dirs.dirs"
# An unusable destination must not silently redirect exports back into tmpfs.
touch "$tmp/blocked"
if XDG_DATA_HOME="$tmp/blocked" "$tmp/bin/0c-settings" --page vocab 2>/dev/null; then exit 1; fi
echo 'PASS private persistent export directory and unchanged parent configuration'
