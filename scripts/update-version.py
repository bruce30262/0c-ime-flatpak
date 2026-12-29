"""Refresh release pins explicitly so normal builds never trust mutable metadata."""
import argparse
import json
from pathlib import Path
import re
from urllib.request import urlopen

parser = argparse.ArgumentParser(description=__doc__)
group = parser.add_mutually_exclusive_group(required=True)
group.add_argument("version", nargs="?", help="upstream release version, e.g. 0.9.9 or 0.9.9-1")
group.add_argument("--latest", action="store_true", help="print a newer stable version without writing")
args = parser.parse_args()
config = Path(__file__).resolve().parents[1] / "config.sh"
text = config.read_text()


def version_key(value):
    match = re.fullmatch(r"([0-9]+)\.([0-9]+)\.([0-9]+)(?:-([0-9]+))?", value)
    if not match:
        parser.error("expected a version like 0.9.9 or 0.9.9-1")
    # X.Y.Z precedes every numeric upstream revision, including X.Y.Z-0.
    return tuple(map(int, match.groups(default="-1")))


endpoint = "latest"
if not args.latest:
    version = args.version.removeprefix("v")
    version_key(version)
    endpoint = f"tags/v{version}"
url = f"https://api.github.com/repos/0c-biggo/0c-ime/releases/{endpoint}"
with urlopen(url, timeout=30) as response:
    release = json.load(response)
if args.latest:
    version = release["tag_name"].removeprefix("v")
    current, = re.findall(r"^version=(.+)$", text, re.MULTILINE)
    if version_key(version) <= version_key(current):
        raise SystemExit(0)
if release.get("draft") or release.get("prerelease"):
    raise SystemExit("Expected a stable upstream release")
if release["tag_name"] != f"v{version}":
    raise SystemExit("Unexpected release tag")

pins = {"version": version}
if "version=" + version not in text.splitlines():
    pins["pkgrel"] = "1"
for key, prefix in (("source_sha256", "0c-ime"), ("models_sha256", "0c-ime-models")):
    filename = f"{prefix}-{version}.tar.xz"
    matches = [a.get("digest") for a in release["assets"] if a["name"] == filename]
    if len(matches) != 1 or not re.fullmatch(r"sha256:[0-9a-f]{64}", matches[0] or ""):
        raise SystemExit(f"Missing or invalid SHA-256 for {filename}")
    pins[key] = matches[0].removeprefix("sha256:")

if args.latest:
    print(version)
    raise SystemExit(0)

for key, value in pins.items():
    text, count = re.subn(rf"^{key}=.*$", f"{key}={value}", text, flags=re.MULTILINE)
    if count != 1:
        raise SystemExit(f"Expected exactly one {key} in config.sh")
if text != config.read_text():
    config.write_text(text)
    print("Review the new pins with git diff -- config.sh")
else:
    print("Release pins are up to date")
