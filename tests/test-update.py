"""Run inside Fcitx5's sandbox with a disposable settings directory."""
import json
import subprocess
import sys
from pathlib import Path

updater = Path(sys.argv[1]) / "bin/0c-update"
phase = sys.argv[2]


def run(*args, error=None):
    result = subprocess.run([updater, *args], capture_output=True, text=True, timeout=15)
    if error:
        if not result.returncode or json.loads(result.stdout)["error"]["code"] != error:
            raise RuntimeError(f"Unexpected response for {args[0]}")
    else:
        result.check_returncode()
    return result.stdout


status = json.loads(run("status", "--json"))
if status["updates"] != "package-manager":
    raise RuntimeError("Self-update enabled")
if phase == "seed":
    run("profile", "copy", "0c", "--name", "Migration")
    run("set", "mixed-input", "on", "selection", "statistical")
    run("vocab", "add", "zcflatpaktest")
elif phase == "verify":
    if status["installed"] != sys.argv[3]:
        raise RuntimeError("Unexpected installed version")
    for command in ("check", "download", "apply", "schedule", "auto", "rollback"):
        run(command, "--json", error="package_managed")
    run("models", "download", "--json", error="unavailable")
    if json.loads(run("api", "status", "--json"))["enabled"]:
        raise RuntimeError("Vocabulary API enabled without explicit opt-in")
    if "zcflatpaktest" not in run("vocab", "list"):
        raise RuntimeError("Vocabulary missing")
    print("PASS package-managed updates, bundled models, API off by default and preserved vocabulary")
else:
    raise SystemExit("Expected seed or verify")
