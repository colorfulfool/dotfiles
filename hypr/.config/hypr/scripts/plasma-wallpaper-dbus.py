#!/usr/bin/env python3
"""Minimal org.kde.plasmashell D-Bus shim.

KDE apps (Dolphin's "Set as Wallpaper", plasma-apply-wallpaperimage) call
org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.{setWallpaper,evaluateScript}.
Under Hyprland that service does not exist, so the call fails with
"The name is not activatable".

This shim owns the name for the Hyprland session and forwards the requested
image to wallpaper.sh, which applies it with swaybg.
"""

import os
import re
import subprocess
import sys
import urllib.parse

import dbus
import dbus.mainloop.glib
import dbus.service
from dbus.exceptions import DBusException, NameExistsException
from gi.repository import GLib

BUS_NAME = "org.kde.plasmashell"
OBJECT_PATH = "/PlasmaShell"
INTERFACE = "org.kde.PlasmaShell"
WALLPAPER_SCRIPT = os.path.expanduser("~/.config/hypr/scripts/wallpaper.sh")


def notify(message: str) -> None:
    if subprocess.run(
        ["sh", "-c", "command -v notify-send"], capture_output=True
    ).returncode == 0:
        subprocess.run(
            ["notify-send", "-t", "2000", "Wallpaper", message],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    else:
        print(f"wallpaper: {message}", file=sys.stderr)


def to_local_path(value: str) -> str:
    """Convert a QUrl/file:// URI to a local path."""
    value = str(value)
    if value.startswith("file://"):
        return urllib.parse.unquote(urllib.parse.urlparse(value).path)
    return value


# KDE's "Set as Wallpaper" builds a Plasma script containing something like
#   d.writeConfig('Image', 'file:///home/user/Pictures/foo.jpg');
# Extract that URL (or the writeConfig argument if it is a plain path).
IMAGE_URL_RE = re.compile(r"file://[^'\"]+")
WRITE_CONFIG_RE = re.compile(
    r"writeConfig\(\s*['\"]Image['\"]\s*,\s*['\"]([^'\"]+)['\"]"
)


def image_from_script(script: str) -> str | None:
    match = IMAGE_URL_RE.search(script)
    if match:
        return to_local_path(match.group(0))
    match = WRITE_CONFIG_RE.search(script)
    if match:
        return to_local_path(match.group(1))
    return None


def apply_image(image) -> None:
    if not image:
        raise DBusException("Missing image path", name="org.kde.plasmashell.Error")

    path = to_local_path(image)
    result = subprocess.run(
        [WALLPAPER_SCRIPT, "set", path],
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        message = (result.stderr or result.stdout or "failed").strip()
        notify(message)
        raise DBusException(message, name="org.kde.plasmashell.Error")


class PlasmaShell(dbus.service.Object):
    @dbus.service.method(INTERFACE, in_signature="sa{sv}u", out_signature="")
    def setWallpaper(self, wallpaper_plugin, parameters, screen_num):
        image = parameters.get("Image")
        if not image:
            raise DBusException(
                "Missing Image parameter", name="org.kde.plasmashell.Error"
            )
        apply_image(image)

    @dbus.service.method(INTERFACE, in_signature="s", out_signature="s")
    def evaluateScript(self, script):
        image = image_from_script(str(script))
        if image is None:
            print(f"plasma-wallpaper-dbus: no image in script: {script}", file=sys.stderr)
            return ""
        apply_image(image)
        return ""


def main() -> int:
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()

    try:
        # Keep the reference alive: BusName releases the name when garbage collected.
        bus_name = dbus.service.BusName(BUS_NAME, bus, do_not_queue=True)
    except NameExistsException:
        # Real plasmashell (or another shim) is already running.
        print(f"{BUS_NAME} is already owned, not starting", file=sys.stderr)
        return 0

    PlasmaShell(bus, OBJECT_PATH)
    GLib.MainLoop().run()
    return 0


if __name__ == "__main__":
    sys.exit(main())
