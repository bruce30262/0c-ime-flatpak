"""Check extension layout before exporting the bundle."""
from datetime import datetime, timezone
from pathlib import Path
import configparser
import gzip
import json
import xml.etree.ElementTree as ET
import sys
from layout import app, addon, arch, branch, gnome_platform_ref, prefix, runtime_dir

if not __debug__:
    raise SystemExit("Run package checks without Python optimization")
build = Path(sys.argv[1])
# flatpak build-init creates var/run -> /run. Only files/ and metadata are exported.
if (build.is_symlink() or (build / 'metadata').is_symlink() or
        (build / 'files').is_symlink() or any(p.is_symlink() for p in (build / 'files').rglob("*"))):
    raise SystemExit("Unexpected symlink in extension")
files = build / 'files'
assert (files / Path(prefix).relative_to('/app') / '.ref').read_bytes() == b''
share = files / 'share'

# Apart from the release timestamp, the catalog must match the public MetaInfo.
def read_xml(stream):
    data = stream.read(1024 * 1024 + 1)
    if len(data) > 1024 * 1024 or b"<!DOCTYPE" in data:
        raise SystemExit("Unexpected AppStream XML")
    return ET.fromstring(data)


with (share / 'metainfo' / f'{addon}.metainfo.xml').open('rb') as metadata:
    component = read_xml(metadata)
with gzip.open(share / 'app-info/xmls' / f'{addon}.xml.gz') as stream:
    catalog = read_xml(stream)
assert catalog.tag == 'components' and len(catalog) == 1
assert not (catalog.text or '').strip()
release, = catalog[0].findall("releases/release")
seconds = release.attrib.pop("timestamp")
assert seconds.isdecimal() and "date" not in release.attrib
release.set("date", datetime.fromtimestamp(int(seconds), timezone.utc).date().isoformat())
assert ET.tostring(component) == ET.tostring(catalog[0]).strip()
assert component.tag == 'component' and component.get('type') == 'addon'
assert component.findtext('id') == addon and component.findtext('extends') == app
developer, = component.findall('developer')
assert developer.attrib == {'id': 'com.biggo'}
assert len(developer) == 1 and developer.findtext('name') == 'Funmula Co., Limited'

manifest = configparser.ConfigParser(interpolation=None)
manifest.read(build / "metadata")
assert manifest["Runtime"]["name"] == addon
assert manifest["ExtensionOf"]["ref"] == f"app/{app}/{arch}/{branch}"
assert manifest["ExtensionOf"]["runtime"] == gnome_platform_ref
assert not manifest["Extra Data"].getboolean("NoRuntime", fallback=True)
gnome_platform, _, gnome_version = gnome_platform_ref.split("/")
related = manifest[f"Extension {gnome_platform}"]
assert related["version"] == gnome_version and related["directory"] == "gnome"
assert related.getboolean("no-autodownload") and not related.getboolean("autodelete", fallback=True)

assert f'Library={prefix}/lib/fcitx5/lib0c\n' in (share/'fcitx5/addon/0c.conf').read_text()
assert 'Addon=0c\n' in (share/'fcitx5/inputmethod/zuin.conf').read_text()
for status_icon in ("0c-english", "0c-zhuyin"):
    assert (share/f"icons/hicolor/scalable/status/{status_icon}.svg").is_file()
assert runtime_dir in (files/"bin/0c-update").read_text()
assert gnome_platform_ref in (files/"bin/0c-settings").read_text()
assert not (files/"webkit").exists()
runtime_libraries = ("libwebkit", "libjavascriptcoregtk", "webkitwebprocess",
                     "webkitnetworkprocess", "libmanette", "libevdev", "libhidapi")
for path in files.rglob("*"):
    if path.is_file():
        assert not path.name.lower().startswith(runtime_libraries), path
assert not list(share.rglob("*.desktop"))
licenses = share / "licenses"
for item in ("LICENSE", "MODIFICATIONS.txt", "internal/simplified/opencc/LICENSE", "nlohmann-json-COPYRIGHT",
             "legal/copyright", "legal/CC-BY-SA-4.0.txt", "legal/UNICODE-NOTICE.txt", "Go-LICENSE",
             "select/LICENSE", "punct/LICENSE"):
    assert (licenses / "0c-ime" / item).stat().st_size, item
notices = (licenses / "0c-settings/NOTICES.txt").read_text(encoding="utf-8")
crates = notices.split("=" * 78 + "\nRust crate ")[1:]
assert crates
for notice in crates:
    name, version = notice.splitlines()[0].split()
    assert f"https://static.crates.io/crates/{name}/{name}-{version}.crate" in notice
    assert len(notice.strip().splitlines()) > 5, name
for path in ("bin/0c-shortcut", "bin/0c-mcp", "share/man/man1/0c-mcp.1", "share/man/man1/0c-update.1"):
    assert not (files / path).exists(), path
assert '0c-shortcut' not in (files/'bin/0c-update').read_text()
dist = json.loads((share/'0c/distribution.json').read_text())
assert dist['updates'] == 'package-manager' and not dist['model_download']
for path in ['libexec/0c/0c-settings', 'libexec/0c/settings-launch',
             'lib/fcitx5/lib0c.so', 'bin/0c-settings', 'bin/0c-handover', 'bin/0c-server', 'bin/0c-update',
             'libexec/0c/0c-server', 'libexec/0c/0c-update', 'libexec/0c/0c-neural',
             'share/0c/data/lexicon.bin', 'share/0c/data/lm.bin',
             'share/0c/data/NOTICE.txt', 'share/0c/data/english/NOTICE.txt',
             'share/0c/neural/select/model.qsel', 'share/0c/neural/punct/model.qsel']:
    target = files / path
    assert target.is_file() and target.stat().st_size, path
    if path.startswith(("bin/", "libexec/")):
        assert target.stat().st_mode & 0o111, path
