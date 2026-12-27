"""Load the same layout as the builder without writing any generated files."""
from pathlib import Path
from subprocess import check_output

config = Path(__file__).resolve().parents[1] / 'config.sh'
app, addon, prefix, runtime_dir, arch, branch, platform, gnome_platform_ref = check_output(
    ['bash', '-eu', '-c', 'source "$1"; printf "%s\\n" "$app" "$id" "$prefix" '
     '"$runtime_dir" "$arch" "$branch" "$platform_ref" "$gnome_platform_ref"',
     'layout', str(config)], text=True
).splitlines()
