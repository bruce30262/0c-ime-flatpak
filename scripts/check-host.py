"""Validate the Fcitx extension point before downloading or compiling."""
import configparser
import sys

app, branch, directory = sys.argv[1:]
metadata = configparser.ConfigParser(interpolation=None, strict=False)
metadata.read_file(sys.stdin)
section = f"Extension {app}.Addon"
if not metadata.has_section(section):
    sys.exit(f"Missing [{section}] in Fcitx5 Flatpak metadata")
point = metadata[section]
versions = point.get("versions", point.get("version", branch)).split(";")
if (point.get("directory") != directory or not point.getboolean("subdirectories", False)
        or branch not in versions):
    sys.exit(f"Unsupported [{section}] layout: {dict(point)}. Check config.sh before building.")
