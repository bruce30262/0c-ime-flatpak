#!/usr/bin/env bash
# Exercise the generated Fcitx5 wrapper with a stand-in for the official GUI.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cp -R config.sh flatpak patches "$tmp/"
python3 scripts/render.py "$tmp"
mkdir -p "$tmp/bin" "$tmp/libexec/0c"
sed "s|^base=.*|base=$tmp|" "$tmp/flatpak/launch" > "$tmp/bin/0c-update"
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
