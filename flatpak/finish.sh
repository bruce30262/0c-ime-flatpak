#!/usr/bin/env bash
set -euo pipefail
src=$1
source "$src/config.sh"
p=$prefix
cd "$src/flatpak"
rm -f "$p/bin/0c-update" "$p/bin/0c-mcp" "$p/share/man/man1/0c-mcp.1"
for tool in 0c-server 0c-update; do install -m755 launch "$p/bin/$tool"; done
install -m755 0c-handover "$p/bin/0c-handover"
# Before flatpak/flatpak@ee9f87b, Flatpak looks for .ref under the mount
# directory before locking the extension's real .ref. Keep the old menu
# launchers available until the desktop releases the previous Fcitx process.
install -Dm644 /dev/null "$p/$addon_dir/$extension/.ref"
install -m755 settings-spawn "$p/bin/0c-settings"
install -m755 settings-launch "$p/libexec/0c/settings-launch"
install -m755 "$src/gui/0c-settings" "$p/libexec/0c/0c-settings"
cp -R "$src/gui/licenses" "$p/share/licenses"
strip --strip-unneeded "$p"/lib/fcitx5/lib0c.so "$p"/libexec/0c/0c-{server,update}
appstreamcli validate --no-net "$id.metainfo.xml"
install -Dm644 "$id.metainfo.xml" "$p/share/metainfo/$id.metainfo.xml"
mkdir -p "$p/share/app-info/xmls"
{ echo '<components version="1.0">'; tail -n +2 "$id.metainfo.xml"; echo '</components>'; } | gzip -n > "$p/share/app-info/xmls/$id.xml.gz"
cd "$src/upstream"
notice="$p/share/licenses/0c-ime"
mkdir -p "$notice"
cp -R legal LICENSE "$notice/"
install -Dm644 internal/simplified/opencc/LICENSE "$notice/internal/simplified/opencc/LICENSE"
# The Expat terms are in legal/copyright. Keep every attribution in the header.
grep '^// SPDX-FileCopyrightText:' platforms/linux-fcitx5/third_party/nlohmann/json.hpp \
    | LC_ALL=C sort -u > "$notice/nlohmann-json-COPYRIGHT"
cat > "$notice/MODIFICATIONS.txt" <<EOF
Unofficial Flatpak build of 0C $version, modified $(date -u -d "@$SOURCE_DATE_EPOCH" +%F).
The Linux Fcitx5 patches here adapt sandbox paths and tray icons. Flatpak
launchers handle settings, exports and package-managed updates.
Source, models and packaging scripts are provided with the GitHub release.
See the release README for dependency sources and build instructions.
EOF
for model in select punct; do
    install -Dm644 "models/$model/LICENSE" "$notice/$model/LICENSE"
    cp "models/$model/README.md" "$notice/$model/"
done
find vendor -type f \( -iname 'license*' -o -iname 'copying*' -o -iname 'notice*' \) -exec cp --parents -t "$notice" {} +
cp "$src/go/LICENSE" "$notice/Go-LICENSE"
cp "$src"/patches/* "$notice/"
"$p/libexec/0c/0c-server" -data "$p/share/0c/data" -check-data
