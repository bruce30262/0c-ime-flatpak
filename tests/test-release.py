"""Exercise the release command against a local remote and offline release metadata."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.repo = self.root / "repo"
        self.repo.mkdir()
        self.env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        self.env.update(HOME=str(self.root), PYTHONPATH=str(self.root),
                        GIT_CONFIG_NOSYSTEM="1", GIT_ALLOW_PROTOCOL="file")
        (self.root / "sitecustomize.py").write_text(
            "import urllib.request, pathlib\n"
            "urllib.request.urlopen = lambda *a, **k: pathlib.Path(__file__).with_name('release.json').open()\n"
        )
        self.command("git", "init", "-b", "main")
        self.command("git", "init", "--bare", "../origin")
        self.command("git", "remote", "add", "origin", "../origin")
        self.command("git", "config", "user.name", "Test")
        self.command("git", "config", "user.email", "test@example.invalid")
        (self.repo / "scripts").mkdir()
        for name in ("release.sh", "scripts/update-version.py"):
            shutil.copy(ROOT / name, self.repo / name)
        (self.repo / "config.sh").write_text("version=1.9.0-1\nsource_sha256=a\nmodels_sha256=b\n")
        self.command("git", "add", ".")
        self.command("git", "commit", "-m", "Initial")
        self.command("git", "push", "origin", "main")
        self.initial = self.command("git", "ls-remote", "origin")

    def command(self, *args, fail=False):
        result = subprocess.run(args, cwd=self.repo, env=self.env, text=True, capture_output=True)
        self.assertEqual(result.returncode != 0, fail, result.stderr)
        return result.stdout.strip()

    def upstream(self, version, missing=False):
        assets = [{"name": f"{name}-{version}.tar.xz", "digest": "sha256:" + "c" * 64}
                  for name in ("0c-ime", "0c-ime-models")]
        (self.root / "release.json").write_text(json.dumps({
            "tag_name": "v" + version, "assets": assets[:1] if missing else assets
        }))

    def test_newer_only(self):
        self.upstream("1.10.0-1")
        self.command("./release.sh", "--dry-run")
        self.assertEqual(self.initial, self.command("git", "ls-remote", "origin"))
        self.assertFalse(self.command("git", "status", "--porcelain"))
        self.command("./release.sh")
        head = self.command("git", "rev-parse", "HEAD")
        refs = self.command("git", "ls-remote", "origin")
        self.assertIn(head + "\trefs/heads/main", refs)
        self.assertIn(head + "\trefs/tags/v1.10.0-1", refs)
        self.assertIn("version=1.10.0-1", (self.repo / "config.sh").read_text())
        self.command("./release.sh")
        self.upstream("1.9.0-2")
        self.command("./release.sh")
        self.assertEqual(refs, self.command("git", "ls-remote", "origin"))

    def test_plain_version_then_revision(self):
        self.upstream("1.9.1")
        self.assertIn("v1.9.1", self.command("./release.sh", "--dry-run"))
        self.command("./release.sh")
        refs = self.command("git", "ls-remote", "origin")
        self.assertIn("refs/tags/v1.9.1", refs)
        self.command("./release.sh")
        self.assertEqual(refs, self.command("git", "ls-remote", "origin"))
        self.upstream("1.9.1-1")
        self.command("./release.sh")
        revised = self.command("git", "ls-remote", "origin")
        self.assertIn("refs/tags/v1.9.1-1", revised)
        self.upstream("1.9.1")
        self.command("./release.sh")
        self.assertEqual(revised, self.command("git", "ls-remote", "origin"))

    def test_plain_current(self):
        self.upstream("1.9.2")
        self.command("python3", "scripts/update-version.py", "1.9.2")
        self.command("git", "commit", "-am", "Set version without revision")
        self.command("git", "push", "origin", "main")
        self.command("./release.sh", "--current")
        self.assertIn("refs/tags/v1.9.2", self.command("git", "ls-remote", "origin"))

    def test_invalid_version(self):
        for version in ("1.9.1-rc1", "1.9", "1.9.1-", "1.9.1.2"):
            self.upstream(version)
            self.command("./release.sh", fail=True)
        self.assertEqual(self.initial, self.command("git", "ls-remote", "origin"))

    def test_rebuild_keeps_upstream_pins_and_original_tag(self):
        self.command("./release.sh", "--current")
        original = self.command("git", "rev-parse", "v1.9.0-1")
        pins = (self.repo / "config.sh").read_text()
        self.command("git", "commit", "--allow-empty", "-m", "Packaging update")
        self.command("git", "push", "origin", "main")
        self.command("./release.sh", "--rebuild=2")
        self.assertEqual(original, self.command("git", "rev-parse", "v1.9.0-1"))
        self.assertEqual(self.command("git", "rev-parse", "HEAD"),
                         self.command("git", "rev-parse", "v1.9.0-2"))
        self.assertEqual(pins, (self.repo / "config.sh").read_text())
        for revision in ("1", "2", "", "0", "-1", "01", "a"):
            self.command("./release.sh", "--rebuild=" + revision, fail=True)
        self.upstream("1.9.1")
        self.command("./release.sh")
        self.assertIn("refs/tags/v1.9.1", self.command("git", "ls-remote", "origin"))

    def test_numeric_rebuild_of_plain_version(self):
        self.upstream("1.9.1")
        self.command("./release.sh")
        pins = (self.repo / "config.sh").read_text()
        self.assertIn("v1.9.1-2", self.command("./release.sh", "--rebuild=2", "--dry-run"))
        self.command("./release.sh", "--rebuild=2")
        self.command("./release.sh", "--rebuild=10")
        self.command("git", "tag", "-d", "v1.9.1-10")
        self.command("./release.sh", "--rebuild=3", fail=True)
        self.upstream("1.9.1-2")
        self.command("./release.sh", fail=True)
        self.assertEqual(pins, (self.repo / "config.sh").read_text())

    def test_current_and_duplicate(self):
        self.command("./release.sh", "--current")
        self.assertIn("refs/tags/v1.9.0-1", self.command("git", "ls-remote", "origin"))
        self.command("./release.sh", "--current", fail=True)

    def test_missing_digest_and_dirty_tree(self):
        self.upstream("1.9.0-2", missing=True)
        self.command("./release.sh", fail=True)
        self.assertFalse(self.command("git", "status", "--porcelain"))
        self.upstream("1.9.0-2")
        (self.repo / "README.md").write_text("unfinished")
        self.command("./release.sh", fail=True)
        self.assertEqual(self.initial, self.command("git", "ls-remote", "origin"))
        self.assertEqual("unfinished", (self.repo / "README.md").read_text())


if __name__ == "__main__":
    unittest.main()
