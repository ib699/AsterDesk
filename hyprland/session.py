#!/usr/bin/env python3
"""Manage the external services and desktop palette of the Hyprland session."""

import json
import os
from pathlib import Path
import platform
import shlex
import signal
import socket
import subprocess
import sys

from gi.repository import Gio, GLib, GLibUnix

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / "scripts/hardware"), str(ROOT / "settings")]
from desktop_theme import THEME_STATE, palette_colors, saved_desktop
from power_settings import IDLE_STATE, number

CONFIG = ROOT / "hyprland"


def launch(*args):
    return subprocess.Popen(args)


class Session:
    def __init__(self):
        self.runtime = Path(os.environ["XDG_RUNTIME_DIR"]) / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"]
        os.environ["ASTERDESK_DIR"] = str(ROOT)
        os.environ["ASTERDESK_HYPR_RUNTIME"] = str(self.runtime)
        os.environ["ASTERDESK_HOST"] = socket.gethostname()
        os.environ["ASTERDESK_OS"] = platform.freedesktop_os_release().get("NAME", "Linux")
        self.loop = GLib.MainLoop()
        self.pending = 0
        self.background = self.idle = self.shell = None
        self.palette = self.wallpaper = self.timeout = None
        THEME_STATE.parent.mkdir(parents=True, exist_ok=True)
        self.monitor = Gio.File.new_for_path(str(THEME_STATE.parent)).monitor_directory(
            Gio.FileMonitorFlags.WATCH_MOVES, None)
        self.monitor.connect("changed", self.state_changed)

    def write(self, name, contents):
        path = self.runtime / name
        pending = path.with_suffix(path.suffix + ".tmp")
        pending.write_text(contents)
        pending.replace(path)

    def state_changed(self, _monitor, file, other, _event):
        if self.pending:
            return
        if any(path and path.get_basename() in (THEME_STATE.name, IDLE_STATE.name) for path in (file, other)):
            self.pending = GLib.timeout_add(60, self.refresh)

    @staticmethod
    def stop(process):
        if process and process.poll() is None:
            process.terminate()

    def update_palette(self, palette):
        colors = palette_colors(palette)
        colors.setdefault("accent", colors.get("blue", "#91aec9"))
        self.write("asterdesk-palette.json", json.dumps(colors))
        bg = colors.get("black", "#25282d")
        fg = colors.get("white", "#e6edf3")
        accent = colors["accent"]
        selection = colors.get("grey", "#353c4b")
        muted = colors.get("muted", "#b8c2ce")
        launcher = {
            "background": bg, "text": fg, "prompt": accent, "input": fg, "match": accent,
            "selection": selection, "selection-text": fg, "selection-match": accent, "counter": muted,
            "border": selection,
        }
        fuzzel = "".join(f"{key}={value.removeprefix('#')}ff\n" for key, value in launcher.items())
        self.write("asterdesk-fuzzel.ini", (CONFIG / "fuzzel.ini").read_text() + "\n[colors]\n" + fuzzel)

    def update_idle(self, seconds):
        lock = shlex.quote(str(ROOT / "hyprland/action.sh")) + " lock"
        text = f"general {{\n  lock_cmd = {lock}\n  before_sleep_cmd = loginctl lock-session\n  inhibit_sleep = 3\n}}\n"
        if seconds:
            off = shlex.quote('hl.dsp.dpms({action="off"})')
            on = shlex.quote('hl.dsp.dpms({action="on"})')
            text += (f"listener {{\n  timeout = {seconds}\n  on-timeout = hyprctl dispatch {off}\n"
                     f"  on-resume = hyprctl dispatch {on}\n}}\n")
        self.write("asterdesk-hypridle.conf", text)
        self.stop(self.idle)
        self.idle = launch("hypridle", "-c", self.runtime / "asterdesk-hypridle.conf")

    def refresh(self):
        self.pending = 0
        palette, wallpaper = saved_desktop()
        if palette != self.palette:
            self.update_palette(palette)
            self.palette = palette
        if wallpaper != self.wallpaper:
            new_background = launch("swaybg", "-i", wallpaper, "-m", "fill")
            self.stop(self.background)
            self.background = new_background
            self.wallpaper = wallpaper
        seconds = number(IDLE_STATE)
        seconds = 600 if seconds is None else seconds
        if seconds != self.timeout:
            self.update_idle(seconds)
            self.timeout = seconds
        return GLib.SOURCE_REMOVE

    def quit(self):
        self.loop.quit()
        return GLib.SOURCE_REMOVE

    def run(self):
        GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, self.quit)
        GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGINT, self.quit)
        try:
            self.refresh()
            # A notification sent early in login can start the old D-Bus service.
            if subprocess.run(["systemctl", "--user", "is-active", "--quiet", "mako.service"]).returncode == 0:
                subprocess.run(["systemctl", "--user", "stop", "mako.service"], check=False)
            self.shell = launch("quickshell", "--no-duplicate", "--path", ROOT / "hyprland/quickshell")
            self.loop.run()
        finally:
            self.monitor.cancel()
            for process in (self.shell, self.background, self.idle):
                self.stop(process)


if __name__ == "__main__":
    Session().run()
