#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../config.sh"
dest=$1
g=$(flatpak info --show-location "$gnome_ref")/files
lib=$g/$gnome_lib
mkdir -p "$dest"/{webkit,licenses}
flatpak info --show-commit "$gnome_ref" > "$dest/licenses/gnome-platform-$gnome.commit"
cp -R "$g"/share/licenses/gnome/{webkit2gtk-4.1,libmanette-0.2,hidapi} "$g/share/licenses/freedesktop-sdk/libevdev" "$dest/licenses/"
cp -L "$lib"/lib{webkit2gtk-4.1.so.0,javascriptcoregtk-4.1.so.0,manette-0.2.so.0,hidapi-hidraw.so.0,evdev.so.2} "$dest/webkit/"
cp "$g/$webkit_injected"/*.so "$g/$webkit_helpers"/WebKit*Process "$dest/webkit/"
# The GNOME runtime hardcodes /usr, which belongs to KDE here.
python3 - "$dest/webkit/libwebkit2gtk-4.1.so.0" "$g" "$webkit_dir/" "/usr/$webkit_helpers" "/usr/$webkit_injected/" <<'PY'
from pathlib import Path
import sys
for link in Path(sys.argv[1]).parents[1].joinpath("licenses").rglob("*"):
    if link.is_symlink():
        content = (Path(sys.argv[2])/link.readlink().relative_to("/usr")).read_bytes()
        link.unlink()
        link.write_bytes(content)
p = Path(sys.argv[1])
data = p.read_bytes()
target = sys.argv[3].encode()
for old in map(str.encode, sys.argv[4:]):
    if len(target) > len(old) or data.count(old+b'\0') != 1:
        sys.exit("WebKitGTK helper layout changed, check the GNOME runtime")
    data = data.replace(old+b'\0', target.ljust(len(old)+1,b'\0'))
p.chmod(0o755)
p.write_bytes(data)
PY
