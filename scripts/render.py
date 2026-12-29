"""Render only explicit @name@ tokens in the temporary build tree."""
from datetime import datetime, timezone
import gzip
import os
import subprocess
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET

root = Path(sys.argv[1])
keys = "id app branch prefix runtime_dir gnome_platform_ref gnome arch package_version".split()
args = ["bash", "-eu", "-c",
        'source "$1"; shift; for key in "$@"; do printf "%s\\0" "${!key}"; done',
        "render", str(root/"config.sh"), *keys]
values = dict(zip(keys, subprocess.check_output(args, text=True).split("\0")))
epoch = os.getenv("SOURCE_DATE_EPOCH")
try:
    timestamp = datetime.fromtimestamp(int(epoch), timezone.utc) if epoch else datetime.now(timezone.utc)
except (ValueError, OverflowError, OSError):
    sys.exit("Invalid SOURCE_DATE_EPOCH")
values["release_date"] = timestamp.date().isoformat()

for key, value in values.items():
    if not re.fullmatch(r"[A-Za-z0-9_./+-]+", value):
        sys.exit(f"Invalid template value for {key}")

def render(src, dest):
    content = src.read_text()
    dest.write_text(re.sub(r"@([a-z_]+)@", lambda m: values[m[1]], content))

# The upstream Fcitx5 plugin includes this header only in Flatpak mode.
(root / "flatpak/flatpak-config.h").write_text(
    '#pragma once\n'
    f'#define ZC_FLATPAK_APP "{values["app"]}"\n'
    f'#define ZC_FLATPAK_BIN "{values["prefix"]}/bin"\n'
    f'#define ZC_FLATPAK_RUNTIME "{values["runtime_dir"]}"\n'
)

for path in ("flatpak/0c-handover", "flatpak/launch", "flatpak/settings-launch", "flatpak/settings-spawn"):
    render(root/path, root/path)
meta = root / "flatpak" / f'{values["id"]}.metainfo.xml'
render(root / "flatpak/addon.metainfo.xml.in", meta)

# MetaInfo uses a UTC date. AppStream catalogs use Unix seconds (required by Mint).
component = ET.parse(meta).getroot()
release, = component.findall("releases/release")
del release.attrib["date"]
release.set("timestamp", str(int(timestamp.timestamp())))
catalog = ET.Element("components", version="1.0")
catalog.append(component)
(meta.parent / f'{values["id"]}.xml.gz').write_bytes(
    gzip.compress(ET.tostring(catalog, encoding="utf-8"), mtime=0)
)
