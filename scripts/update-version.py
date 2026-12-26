"""Refresh release pins explicitly so normal builds never trust mutable metadata."""
import argparse
import json
from pathlib import Path
import re
from urllib.request import urlopen

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("version", help="upstream release version, e.g. 0.9.8-1")
version = parser.parse_args().version.removeprefix("v")
if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+-[0-9]+", version):
    parser.error("expected a version like 0.9.8-1")

url = f"https://api.github.com/repos/0c-biggo/0c-ime/releases/tags/v{version}"
with urlopen(url, timeout=30) as response:
    release = json.load(response)
if release["tag_name"] != f"v{version}":
    raise SystemExit("Unexpected release tag")

pins = {"version": version}
for key, prefix in (("source_sha256", "0c-ime"), ("models_sha256", "0c-ime-models")):
    filename = f"{prefix}-{version}.tar.xz"
    matches = [a.get("digest") for a in release["assets"] if a["name"] == filename]
    if len(matches) != 1 or not re.fullmatch(r"sha256:[0-9a-f]{64}", matches[0] or ""):
        raise SystemExit(f"Missing or invalid SHA-256 for {filename}")
    pins[key] = matches[0].removeprefix("sha256:")

config = Path(__file__).resolve().parents[1] / "config.sh"
text = config.read_text()
for key, value in pins.items():
    text, count = re.subn(rf"^{key}=.*$", f"{key}={value}", text, flags=re.MULTILINE)
    if count != 1:
        raise SystemExit(f"Expected exactly one {key} in config.sh")
if text != config.read_text():
    config.write_text(text)
    print("Review the new pins with git diff -- config.sh")
else:
    print("Release pins are up to date")
