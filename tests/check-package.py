"""Check extension layout before exporting the bundle."""
from pathlib import Path
import gzip
import json
import xml.etree.ElementTree as ET
import sys
from layout import app, addon, arch, branch, prefix, runtime_dir

if not __debug__:
    raise SystemExit("Run package checks without Python optimization")
build = Path(sys.argv[1])
# flatpak build-init creates var/run -> /run. Only files/ and metadata are exported.
if (build.is_symlink() or (build / 'metadata').is_symlink() or
        (build / 'files').is_symlink() or any(p.is_symlink() for p in (build / 'files').rglob("*"))):
    raise SystemExit("Unexpected symlink in extension")
files = build / 'files'
share = files / 'share'

# The small compressed catalog must contain exactly the public MetaInfo.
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
assert ET.tostring(component) == ET.tostring(catalog[0]).strip()
assert component.tag == 'component' and component.get('type') == 'addon'
assert component.findtext('id') == addon and component.findtext('extends') == app
developer, = component.findall('developer')
assert developer.attrib == {'id': 'com.biggo'}
assert len(developer) == 1 and developer.findtext('name') == 'Funmula Co., Limited'

assert f'ref=app/{app}/{arch}/{branch}' in (build/'metadata').read_text()
assert f'Library={prefix}/lib/fcitx5/lib0c\n' in (share/'fcitx5/addon/0c.conf').read_text()
assert 'Addon=0c\n' in (share/'fcitx5/inputmethod/zuin.conf').read_text()
for status_icon in ("0c-english", "0c-zhuyin"):
    assert (share/f"icons/hicolor/scalable/status/{status_icon}.svg").is_file()
assert f"name={addon}" in (build/"metadata").read_text()
assert runtime_dir in (files/"bin/0c-update").read_text()
assert f"{prefix}/webkit" in (files/"bin/0c-settings").read_text()
assert not list(share.rglob("*.desktop"))
assert not (files/"bin/0c-shortcut").exists()
assert '0c-shortcut' not in (files/'bin/0c-update').read_text()
dist = json.loads((share/'0c/distribution.json').read_text())
assert dist['updates'] == 'package-manager' and not dist['model_download']
for path in ['libexec/0c/0c-settings', 'webkit/libwebkit2gtk-4.1.so.0', 'webkit/WebKitWebProcess',
             'lib/fcitx5/lib0c.so', 'bin/0c-settings', 'bin/0c-server', 'bin/0c-update',
             'libexec/0c/0c-server', 'libexec/0c/0c-update', 'libexec/0c/0c-neural',
             'share/0c/data/lexicon.bin', 'share/0c/data/lm.bin',
             'share/0c/neural/select/model.qsel', 'share/0c/neural/punct/model.qsel']:
    assert (files/path).is_file() and (files/path).stat().st_size, path
