#!/usr/bin/env python3
"""X11 smoke test. Deliver events only to the private GTK test entry."""
import os
import sys
import time
from pathlib import Path

os.environ.update(GTK_IM_MODULE="fcitx", GDK_BACKEND="x11")
import dbus
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk, GLib

bus = dbus.SessionBus()
from layout import app, platform, prefix
ctrl = dbus.Interface(bus.get_object(app, "/controller"), "org.fcitx.Fcitx.Controller1")
daemon = dbus.Interface(bus.get_object("org.freedesktop.DBus", "/org/freedesktop/DBus"), "org.freedesktop.DBus")
proc = Path("/proc") / str(daemon.GetConnectionUnixProcessID(app))
assert platform in (proc / "root/.flatpak-info").read_text()
lib = f"{prefix}/lib/fcitx5/lib0c.so"
maps = (proc / "maps").read_text()
ims = {str(i[0]) for i in ctrl.AvailableInputMethods()}
if sys.argv[1] == "clean":
    assert lib not in maps and "lib0c.so" not in maps and "zuin" not in ims
    assert not (proc / f"root{prefix}").exists()
    print("PASS clean Fcitx5 without 0C")
    sys.exit()
assert lib in maps and "zuin" in ims, "Missing ZeroC extension"
print("PASS", lib)
window = Gtk.Window(title="0C · X11 GTK 測試")
entry = Gtk.Entry()
window.add(entry)
loop = GLib.MainLoop()


def wait(ms):
    GLib.timeout_add(ms, loop.quit)
    loop.run()


def select(name):
    ctrl.SetCurrentIM(name)
    wait(350)
    assert ctrl.CurrentInputMethod() == name, ctrl.CurrentInputMethod()


def check(keys, expected):
    entry.set_text("")
    for symbol in keys.split():
        key = Gdk.keyval_from_name(symbol)
        ok, codes = Gdk.Keymap.get_for_display(window.get_display()).get_entries_for_keyval(key)
        assert ok, symbol
        for pressed in (True, False):
            if not window.is_active() or not entry.is_focus():
                raise RuntimeError("Test window lost focus")
            event = Gdk.Event.new(Gdk.EventType.KEY_PRESS if pressed else Gdk.EventType.KEY_RELEASE)
            event.window = entry.get_window()
            event.keyval = key
            event.hardware_keycode = codes[0].keycode
            event.time = int(time.monotonic() * 1000) % 2**32
            event.set_device(window.get_display().get_default_seat().get_keyboard())
            entry.event(event)
            wait(55)
    wait(300)
    assert entry.get_text() == expected, (keys, entry.get_text(), expected)
    print("PASS", keys, expected)


window.show_all()
window.present()
entry.grab_focus()
window.get_window().focus(Gdk.CURRENT_TIME)
try:
    wait(700)
    select("zuin")
    check("s u 3 c l 3 Return", "你好")
    if sys.argv[1] == "extended":
        check("s u 3 Escape c l 3 Return", "好")
        check("s u 3 c l 3 BackSpace c l 3 Return", "你好")
        check("s u 3 c l 3 Down Escape Return", "你好")
        check("s u 3 c l 3 Down 2 Return", "妳好")
        check("Shift_R a b c Shift_R s u 3 c l 3 Return", "abc你好")
        check("s u 3 c l 3 t e s t Return", "你好test")
        select("keyboard-us")
        check("a b c", "abc")
        select("zuin")
finally:
    window.destroy()
