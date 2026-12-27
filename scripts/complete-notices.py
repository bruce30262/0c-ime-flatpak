"""Add source links and the texts missing from some published Rust archives."""
from pathlib import Path
import re
import sys

licenses = Path(__file__).resolve().parents[1] / "licenses"
header = re.compile(r"(?m)^={78}\nRust crate ([\w-]+) ([\w.+-]+)\n={78}\n\n")
parts = header.split(Path(sys.argv[1]).read_text(encoding="utf-8"))
if len(parts) == 1:
    raise SystemExit("No Rust notices found")
for name, version, body in zip(parts[1::3], parts[2::3], parts[3::3]):
    package = f"{name}-{version}"
    # Only use reviewed texts for the exact crate version. Prefer the archive
    # itself when upstream starts shipping a license file.
    if len(body.strip().splitlines()) <= 1:
        extra = licenses / f"{package}.txt"
        if not extra.is_file():
            raise SystemExit(f"Review missing license text for {package}")
        body = body.strip() + "\n\n" + extra.read_text(encoding="utf-8")
    print("=" * 78, f"Rust crate {name} {version}", "=" * 78, sep="\n")
    print(f"https://static.crates.io/crates/{name}/{package}.crate\n")
    print(body.strip(), end="\n\n")
