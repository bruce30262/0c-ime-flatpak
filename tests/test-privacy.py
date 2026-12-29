"""Exercise the build privacy gate without touching the developer's Git index."""
import gzip
import io
import os
from pathlib import Path
import subprocess
import sys
import tarfile
import tempfile
import unittest
from unittest.mock import patch

CHECK = Path(__file__).with_name("check-build-paths.py").resolve()
PRIVATE = b"/" + b"home/" + b"fixture-account/work/"
KEY = b"-----BEGIN " + b"OPENSSH PRIVATE KEY-----"


class PrivacyTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)

    def scan(self, *, reject=False, source=False, target=None):
        args = ["--source"] if source else []
        run = subprocess.run([sys.executable, "-B", CHECK, *args, target or self.root],
                             capture_output=True)
        self.assertEqual(run.returncode, 1 if reject else 0)
        self.assertNotIn(b"Traceback", run.stderr)
        self.assertNotIn(PRIVATE, run.stderr + run.stdout)
        self.assertNotIn(KEY, run.stderr + run.stdout)

    def test_payload(self):
        path = self.root / "payload"
        for data in (PRIVATE, KEY, gzip.compress(PRIVATE), gzip.compress(KEY),
                     b"x" * (1024 * 1024 - 4) + PRIVATE, b"\x1f\x8btruncated"):
            path.write_bytes(data)
            self.scan(reject=True)
        path.write_bytes(gzip.compress(b"<components/>"))
        self.scan()

    def test_private_files_and_links(self):
        path = self.root / ".env"
        path.touch()
        self.scan(reject=True)
        path.unlink()
        (self.root / "link").symlink_to("../outside")
        self.scan(reject=True)

    # Never allow git add in the fixture to use an inherited work tree/index.
    @patch.dict(os.environ, {k: v for k, v in os.environ.items() if not k.startswith("GIT_")},
                clear=True)
    def test_tracked_source(self):
        subprocess.run(["git", "init", "-q"], cwd=self.root, check=True)
        (self.root / "code").write_bytes(b"ok")
        (self.root / ".env").write_bytes(KEY)
        subprocess.run(["git", "add", "-f", "code"], cwd=self.root, check=True)
        self.scan(source=True)
        subprocess.run(["git", "add", "-f", ".env"], cwd=self.root, check=True)
        self.scan(source=True, reject=True)

    def test_tar(self):
        target = self.root / "archive.tar.gz"
        for name, owner, link, data, reject in [
                ("bin/tool", "", "", b"ok", False),
                ("bin/tool", "root", "", b"ok", False),
                ("bin/tool", "", "../libexec/tool", b"", False),
                ("bin/tool", "fixture", "", b"ok", True),
                ("bin/tool", "", "../../outside", b"", True),
                ("../outside", "", "", b"ok", True),
                ("bin/tool", "", "", gzip.compress(PRIVATE), True)]:
            info = tarfile.TarInfo(name)
            info.uname = info.gname = owner
            if link:
                info.type = tarfile.SYMTYPE
                info.linkname = link
            info.size = len(data)
            with tarfile.open(target, "w:gz") as archive:
                archive.addfile(info, io.BytesIO(data))
            self.scan(target=target, reject=reject)


if __name__ == "__main__":
    unittest.main()
