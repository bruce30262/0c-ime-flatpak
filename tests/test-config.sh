#!/usr/bin/env bash
# Exercise template propagation without building a second SDK or bundle.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cp -R flatpak config.sh "$tmp/"
sed -i 's/^app=.*/app=org.test.Input/;s/^extension=.*/extension=Demo/;s/^version=.*/version=1.2.3-4/;s/^gnome=.*/gnome=123/' "$tmp/config.sh"
source "$tmp/config.sh"
meta="$tmp/flatpak/$id.metainfo.xml"
today=$(date -u +%F)
env -u SOURCE_DATE_EPOCH python3 scripts/render.py "$tmp"
grep -Fq "date=\"$today\"" "$meta" || grep -Fq "date=\"$(date -u +%F)\"" "$meta"
TZ=Asia/Taipei SOURCE_DATE_EPOCH=1704067199 python3 scripts/render.py "$tmp"
grep -Fq 'date="2023-12-31"' "$meta"
python3 - "$tmp/flatpak/$id.xml.gz" "$package_version" <<'PYTEST'
import gzip
import sys
import xml.etree.ElementTree as ET

with gzip.open(sys.argv[1]) as stream:
    release, = ET.parse(stream).findall("component/releases/release")
assert release.attrib == {"version": sys.argv[2], "timestamp": "1704067199"}
PYTEST
if SOURCE_DATE_EPOCH=invalid python3 scripts/render.py "$tmp" 2>"$tmp/error"; then
    exit 1
fi
grep -q 'Invalid SOURCE_DATE_EPOCH' "$tmp/error"
echo 'PASS dynamic UTC release date and SOURCE_DATE_EPOCH'

grep -Fq "$prefix/bin" "$tmp/flatpak/flatpak-config.h"
grep -Fq "$runtime_dir" "$tmp/flatpak/flatpak-config.h"
grep -Fq "$app" "$tmp/flatpak/flatpak-config.h"
grep -Fq "$runtime_dir" "$tmp/flatpak/launch"
for key in "$app" "$prefix" "$runtime_dir"; do grep -Fq "$key" "$tmp/flatpak/0c-handover"; done
grep -Fq "$prefix" "$tmp/flatpak/settings-launch"
grep -Fq "$gnome_platform_ref" "$tmp/flatpak/settings-spawn"
grep -Fq "$app" "$tmp/flatpak/settings-spawn"
grep -Fq "version=\"1.2.3-4-r$pkgrel\"" "$tmp/flatpak/$id.metainfo.xml"
[[ $bundle == "fcitx5-0c-ime_1.2.3-4-r${pkgrel}_$arch.flatpak" ]]
if printf '[Extension %s.Addon]\ndirectory=changed\nsubdirectories=true\n' "$app" |
    python3 scripts/check-host.py "$app" "$branch" "$addon_dir" 2>"$tmp/error"; then
    exit 1
fi
grep -q 'Unsupported' "$tmp/error"
echo 'PASS template propagation and incompatible mount detection'

# Fcitx reads stdout and stderr together. Simulate a failing background
# handover and wait for it before returning the status, avoiding a timing race.
cd "$tmp"
mkdir -p bin libexec/0c "run$runtime_dir/0c"
echo 'instance-id=123' > .flatpak-info
python3 -c 'import socket, sys; socket.socket(socket.AF_UNIX).bind(sys.argv[1])' "run$runtime_dir/0c/0c.sock"
printf '%s\n' '#!/bin/sh' 'echo "$1" > attempted' 'echo busy >&2' 'exit 1' > bin/0c-handover
printf '%s\n' '#!/bin/sh' 'echo "{}"' > libexec/0c/0c-update
chmod +x bin/0c-handover libexec/0c/0c-update
sed 's|^base=.*|base=$PWD|; s|/\.flatpak-info|.flatpak-info|; s|/tmp/0c-startup-|0c-startup-|;
     s|/app/bin/fcitx5-bin|"$TEST_FCITX"|; /^exec /i wait' flatpak/launch > bin/0c-update
TEST_FCITX=$(readlink "/proc/$$/exe") XDG_DATA_HOME="$tmp" XDG_RUNTIME_DIR="$tmp/run" \
    sh bin/0c-update status --json > status 2>&1
grep -Fxq -- --startup attempted
printf '{}\n' | cmp - status
echo 'PASS menu status JSON isolated from background handover errors'
