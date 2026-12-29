"""Scan the staged Flatpak, a native tarball, or tracked source files for leaks."""
import argparse
import gzip
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import tarfile
import zlib

# Match distinctive formats. Do not search for arbitrary usernames in model data.
HOME = os.fsencode(Path.home())
PATTERNS = [
    rb"/(?:home|Users)/[^/\0\r\n]{1,128}/",
    rb"/root/(?:\.\w|[\w.-]+/)",
    rb"\\Users\\[^\\\0\r\n]{1,128}\\",
    rb"-----BEGIN (?:[A-Z0-9]+ ){0,3}PRIVATE KEY(?: BLOCK)?-----",
    rb"gh[pousr]_[a-zA-Z0-9]{36}\b|github_pat_[a-zA-Z0-9_]{82}\b",
]
if HOME not in (b"/", b"/root", b"/app"):
    PATTERNS.append(re.escape(HOME) + rb"(?:/|[\s\0]|$)")
LEAK = re.compile(b"|".join(PATTERNS))
PRIVATE = {".env", ".git", ".ssh", ".gnupg", ".aws", ".netrc", ".npmrc",
           ".git-credentials", ".pypirc", "id_rsa", "id_ed25519", "id_ecdsa",
           "user.json", "settings.json", "__pycache__", "signing.pass", "recovery.pass",
           "ci-signing-subkey.asc", "offline-backup.tar.gpg", "revoke.rev"}


def check(data):
    if LEAK.search(data):
        # Never echo the match, which could itself be a credential.
        raise SystemExit("Possible build host path or credential in scanned files")


def check_name(name):
    check(os.fsencode(name))
    if name.is_absolute() or ".." in name.parts:
        raise SystemExit("Unsafe archive member path")
    for part in name.parts:
        if part in PRIVATE or (part.startswith(".env.") and part != ".env.example"):
            raise SystemExit("Private file or directory included in scan target")


def scan(stream):
    tail = b""
    while chunk := stream.read(1024 * 1024):
        data = tail + chunk
        check(data)
        tail = data[-max(512, len(HOME) + 1):]


def check_file(stream):
    # Include gzip header fields and the decompressed catalog.
    compressed = stream.peek(2).startswith(b"\x1f\x8b")
    scan(stream)
    if compressed:
        stream.seek(0)
        with gzip.GzipFile(fileobj=stream) as unpacked:
            scan(unpacked)


def check_tree(root, source):
    if source:
        if not (root / ".git").exists():
            print("SKIP tracked source check outside a Git checkout")
            return
        names = subprocess.check_output(["git", "ls-files", "-z"], cwd=root)
        paths = (root / os.fsdecode(n) for n in names.split(b"\0") if n)
    else:
        paths = root.rglob("*")
    for path in paths:
        name = path.relative_to(root)
        check_name(name)
        if source and name.parts[0] in {".local", ".cache", "out"}:
            raise SystemExit("Local build files tracked in Git")
        if path.is_symlink() or (source and path.resolve() != path):
            raise SystemExit("Unexpected symlink in build or source tree")
        if path.is_file():
            with path.open("rb") as stream:
                check_file(stream)
        elif source or not path.is_dir():
            raise SystemExit("Missing or unsupported file type")
    print("PASS tracked source privacy check" if source else "PASS build tree privacy check")


def check_tar(target):
    with tarfile.open(target, "r:gz") as archive:
        for member in archive:
            # git archive names UID/GID 0 as root. Other exporters leave the names empty.
            if member.uid or member.gid or member.uname not in ("", "root") or member.gname not in ("", "root"):
                raise SystemExit("Unexpected archive owner")
            name = PurePosixPath(member.name)
            check_name(name)
            for value in member.pax_headers.values():
                check(os.fsencode(value))
            if member.issym():
                # A native updater can link from bin/ to ../libexec/.
                link = PurePosixPath(member.linkname)
                check(os.fsencode(link))
                if link.is_absolute() or os.path.normpath(name.parent / link).split("/")[0] == "..":
                    raise SystemExit("Unsafe archive symlink")
            elif member.isfile():
                with archive.extractfile(member) as stream:
                    check_file(stream)
            elif not member.isdir():
                raise SystemExit("Unexpected archive entry type")
    print("PASS archive privacy check")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", action="store_true")
    parser.add_argument("target", type=Path)
    args = parser.parse_args()
    try:
        if args.target.is_symlink():
            raise SystemExit("Refusing to scan symlink target")
        if args.source or args.target.is_dir():
            check_tree(args.target.resolve(), args.source)
        else:
            check_tar(args.target)
    except (OSError, EOFError, zlib.error, tarfile.TarError):
        raise SystemExit("Cannot read scan target or compressed data") from None
