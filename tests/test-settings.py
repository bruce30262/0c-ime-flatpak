"""Exercise the installed GUI and its permission error in a private Xvfb session."""
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time

import gi
gi.require_version("Gdk", "3.0")
gi.require_version("GdkX11", "3.0")
from gi.repository import Gdk, GdkX11
from layout import app, branch, gnome_platform_ref, prefix, runtime_dir


def rendered(wm_class):
    tree = subprocess.check_output(["xwininfo", "-root", "-tree"], text=True)
    for line in tree.splitlines():
        if f'("{wm_class}"' not in line or not re.search(r'\d{3,}x\d{2,}', line):
            continue
        xid = int(line.split()[0], 16)
        win = GdkX11.X11Window.foreign_new_for_display(Gdk.Display.get_default(), xid)
        if not win or not win.is_viewable():
            continue
        if wm_class == "zenity":
            return "靈犀注音設定" in line
        # A failed WebKit renderer can leave a fully drawn sidebar and blank content.
        # Look for contrast inside the main pane, ignoring edges and the sidebar.
        w, h = win.get_width(), win.get_height()
        # Four-pixel alignment keeps RGB row padding out of the sample.
        pane = Gdk.pixbuf_get_from_window(win, w // 3, h // 10, (w // 8) * 4, h // 2)
        if pane:
            red = pane.get_pixels()[::pane.get_n_channels()]
            if max(red) - min(red) > 60:
                return True
    return False


def check_window(wm_class, command, *options):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        for part in ("home", "data", "config", "cache", "run" + runtime_dir):
            (root / part).mkdir(mode=0o700, parents=True)
        # Both launches lack access to the session bus. The GNOME entry point
        # should still work, and the KDE launcher should show its own error.
        with tempfile.TemporaryFile() as instance, tempfile.TemporaryFile() as log:
            fd = instance.fileno()
            args = [
                "flatpak", "run", "--sandbox", "--unshare=network", "--socket=x11",
                f"--instance-id-fd={fd}", f"--filesystem={tmp}", f"--env=HOME={tmp}/home",
                f"--env=XDG_DATA_HOME={tmp}/data", f"--env=XDG_CONFIG_HOME={tmp}/config",
                f"--env=XDG_CACHE_HOME={tmp}/cache", f"--env=XDG_RUNTIME_DIR={tmp}/run",
                *options, f"--command={prefix}/{command}", f"{app}//{branch}",
            ]
            proc = subprocess.Popen(args, pass_fds=(fd,), stdout=log, stderr=subprocess.STDOUT)
            try:
                until = time.monotonic() + 30
                while proc.poll() is None and time.monotonic() < until:
                    if rendered(wm_class):
                        if wm_class == "zenity":
                            log.seek(0)
                            diagnostic = log.read()
                            if (b"org.freedesktop.Flatpak" not in diagnostic or
                                    gnome_platform_ref.encode() not in diagnostic):
                                raise RuntimeError("Missing permission diagnostic")
                        print("PASS visible window", wm_class)
                        return
                    time.sleep(.25)
                raise RuntimeError(f"Did not see rendered {wm_class} window")
            except Exception:
                log.seek(0)
                print(log.read().decode(errors="replace")[-2000:], file=sys.stderr)
                raise
            finally:
                instance.seek(0)
                number = instance.read().strip()
                if number.isdigit():
                    subprocess.run(["flatpak", "kill", number], check=False, timeout=5)
                if proc.poll() is None:
                    proc.terminate()
                proc.wait(timeout=5)


if __name__ == "__main__":
    check_window("0c-settings", "libexec/0c/settings-launch", f"--runtime={gnome_platform_ref}")
    check_window("zenity", "bin/0c-settings")
