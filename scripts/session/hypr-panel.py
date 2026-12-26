#!/usr/bin/env python3
"""KestrelDesk's Wayland bar and Quick Settings surfaces."""

import datetime
import json
import os
from pathlib import Path
import platform
import re
import socket
import shutil
import shlex
import signal
import subprocess
import sys
from threading import Thread

import cairo
import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
gi.require_version("GtkLayerShell", "0.1")
from gi.repository import Gdk, Gio, GLib, GLibUnix, Gtk, GtkLayerShell as Layer, Pango

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path[:0] = [str(ROOT / "scripts/hardware"), str(ROOT / "settings")]
from theme_settings import palette_colors, saved_desktop
from power_settings import IDLE_STATE, battery_info, number

ACTION = ROOT / "scripts/session/hypr-action.sh"
PANEL = ROOT / "scripts/session/panel-menu.sh"
RADIOS = ROOT / "config/eww/scripts"
QUICK_CSS = ROOT / "config/hyprland/quick-settings.css"
BAR_HEIGHT = 31
TAB_HEIGHT = 23
QUICK_TOP_MARGIN = 5
QUICK_SIDE_MARGIN = 6
LAYOUTS = {"dwindle": ("󰕮", "Tiled"), "master": ("󰕭", "Master"), "monocle": ("󰹟", "Monocle")}


def run(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.DEVNULL, timeout=3).strip()


def start(*args):
    return subprocess.Popen(args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def ipc(query):
    return json.loads(run("hyprctl", "-j", query))


def dispatch(action):
    start("hyprctl", "dispatch", action)


def rgb(cr, color, alpha=1):
    tone = bytes.fromhex(color.lstrip("#"))
    cr.set_source_rgba(*(byte / 255 for byte in tone), alpha)


def surface(monitor, layer, anchors, namespace="kestreldesk"):
    window = Gtk.Window()
    Layer.init_for_window(window)
    Layer.set_namespace(window, namespace)
    Layer.set_monitor(window, monitor)
    Layer.set_layer(window, layer)
    for edge in anchors:
        Layer.set_anchor(window, edge, True)
    return window


def button(label, callback=None, tooltip=None):
    item = Gtk.Button() if label is None else Gtk.Button(label=label)
    item.set_relief(Gtk.ReliefStyle.NONE)
    if tooltip:
        item.set_tooltip_text(tooltip)
    if callback is not None:
        item.connect("clicked", lambda _: callback())
    return item


def radio_connected(data):
    return next((entry["name"] for entry in data.get("devices", ())
                 if entry["connected"] and not entry.get("wired")), "")


def quick_label(text, *classes, **properties):
    label = Gtk.Label(label=text, **properties)
    for css_class in classes:
        label.get_style_context().add_class(css_class)
    return label


class QuickDevice(Gtk.ListBoxRow):
    def __init__(self, kind, device, action):
        super().__init__(activatable=False, selectable=False)
        self.kind, self.device, self.action = kind, device, action
        self.connected = False
        self.control = button(None, self.activate_device)
        self.control.get_style_context().add_class("qs-device-row")
        self.control.connect("button-press-event", self.open_context_menu)
        contents = Gtk.Box(spacing=8)
        self.icon = quick_label("", "qs-icon", "qs-device-icon", valign=Gtk.Align.CENTER)
        contents.add(self.icon)
        labels = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=1, hexpand=True, valign=Gtk.Align.CENTER)
        self.name = quick_label("", "qs-device-name", xalign=0, ellipsize=Pango.EllipsizeMode.END,
                                max_width_chars=24)
        self.caption = quick_label("", "qs-caption", xalign=0)
        labels.add(self.name)
        labels.add(self.caption)
        contents.add(labels)
        self.detail = quick_label("", "qs-caption", xalign=1, valign=Gtk.Align.CENTER)
        contents.add(self.detail)
        self.control.add(contents)
        self.add(self.control)

    def update(self, entry, busy):
        self.connected = entry["connected"]
        if self.kind == "wifi":
            signal = entry.get("signal", 0)
            glyph = ("󰤟", "󰤢", "󰤥", "󰤨")[min(3, signal // 25)]
            caption = "Secured" if entry.get("secured") else "Open network"
            detail = f"{signal}%"
        else:
            glyph = ""
            paired = entry.get("paired")
            caption = "Paired" if paired else "Nearby"
            detail = "Connect" if paired else "Pair"
        self.icon.set_text("" if self.connected else glyph)
        self.name.set_text(entry["name"])
        self.caption.set_text("Connected" if self.connected else caption)
        self.detail.set_text("⋯" if self.connected else detail)
        self.control.set_tooltip_text(entry["name"])
        self.control.get_accessible().set_name(f'{entry["name"]} · {self.caption.get_text()}')
        self.control.set_sensitive(not busy)
        style = self.control.get_style_context()
        (style.add_class if self.connected else style.remove_class)("qs-device-connected")

    def activate_device(self):
        if self.connected:
            self.show_disconnect()
        else:
            self.action(self.kind, "connect", self.device)

    def open_context_menu(self, _, event):
        if event.button != 3 or not self.connected:
            return False
        self.show_disconnect()
        return True

    def show_disconnect(self):
        menu = Gtk.Popover.new(self.control)
        menu.get_style_context().add_class("qs-device-menu")
        item = button("Disconnect", lambda: self.action(self.kind, "disconnect", self.device))
        item.connect("clicked", lambda _: menu.popdown())
        menu.add(item)
        menu.connect("closed", lambda _: menu.destroy())
        menu.show_all()
        menu.popup()


class QuickRadios(Gtk.Box):
    def __init__(self, desktop, select, list_limit):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        self.desktop = desktop
        self.kind = None
        self.results = None
        self.list_limit = list_limit
        self.rows = {}
        self.tiles = {}
        self.busy = set()
        self.scanning = set()
        tiles = Gtk.Box(spacing=8, homogeneous=True)
        self.add(tiles)
        for kind, name in (("wifi", "Wi-Fi"), ("bluetooth", "Bluetooth")):
            tile = Gtk.Box()
            tile.get_style_context().add_class("qs-radio-tile")
            toggle = button(None, lambda key=kind: self.action(key, "toggle-power"))
            toggle.get_style_context().add_class("qs-radio-main")
            content = Gtk.Box(spacing=8, valign=Gtk.Align.CENTER)
            icon = quick_label("", "qs-icon", "qs-radio-icon", valign=Gtk.Align.CENTER)
            caption = quick_label(name, "qs-control-label", xalign=0, hexpand=True,
                                  ellipsize=Pango.EllipsizeMode.END, max_width_chars=14)
            content.add(icon)
            content.add(caption)
            toggle.add(content)
            expand = button("›", lambda key=kind: select(key), f"Show {name} list")
            expand.get_style_context().add_class("qs-radio-arrow")
            tile.pack_start(toggle, True, True, 0)
            tile.pack_end(expand, False, False, 0)
            tiles.add(tile)
            self.tiles[kind] = (name, tile, toggle, expand, icon, caption)

        self.details = Gtk.Revealer(transition_type=Gtk.RevealerTransitionType.NONE)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        box.get_style_context().add_class("qs-card")
        box.get_style_context().add_class("qs-section")
        self.details.add(box)
        header = Gtk.Box(spacing=8)
        self.notice = quick_label("", "qs-control-label", xalign=0, hexpand=True)
        header.add(self.notice)
        self.scan = button("Refresh", lambda: self.action(self.kind, "scan"))
        self.scan.get_style_context().add_class("qs-refresh")
        header.add(self.scan)
        box.add(header)
        self.list = Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE)
        self.listing = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER,
                                          vscrollbar_policy=Gtk.PolicyType.AUTOMATIC, overlay_scrolling=False)
        self.listing.get_style_context().add_class("qs-device-list")
        self.listing.add(self.list)
        box.add(self.listing)
        self.empty = Gtk.ListBoxRow(activatable=False, selectable=False)
        self.empty_label = quick_label("", "qs-caption", "qs-empty")
        self.empty.add(self.empty_label)
        self.list.add(self.empty)
        self.empty.show_all()
        self.empty.set_no_show_all(True)
        self.feedback = quick_label("", "qs-caption", "qs-feedback", xalign=0, wrap=True,
                                    max_width_chars=42, no_show_all=True)
        box.add(self.feedback)
        self.details.show_all()
        self.details.set_no_show_all(True)
        self.details.hide()
        self.add(self.details)
        self.update()

    def select(self, kind):
        if self.kind == kind:
            return
        self.kind = kind
        self.results = None
        for row in self.rows.values():
            row.destroy()
        self.rows.clear()
        self.listing.get_vadjustment().set_value(0)
        self.set_message("")
        self.details.set_visible(self.kind is not None)
        self.details.set_reveal_child(self.kind is not None)
        self.update()
        if self.kind == "bluetooth" and self.desktop.radios.get(kind, {}).get("state") == "On":
            self.action(kind, "scan")

    def update(self):
        for kind, (name, tile, toggle, expand, icon, caption) in self.tiles.items():
            data = self.desktop.radios.get(kind, {})
            connected = radio_connected(data)
            state = data.get("state", "Reading status…")
            caption.set_text(connected or name)
            if kind == "wifi":
                icon.set_text("" if state == "On" else "󰤭")
            else:
                icon.set_text("" if state == "On" else "󰂲")
            toggle.set_tooltip_text(f"{connected or name} · {state}")
            toggle.get_accessible().set_name(f"{name} · {state}")
            toggle.set_sensitive(kind not in self.busy and state in ("On", "Off"))
            expanded = kind == self.kind
            expand.set_label("⌄" if expanded else "›")
            expand.set_tooltip_text(f'{"Hide" if expanded else "Show"} {name} list')
            style = tile.get_style_context()
            for name, enabled in (("qs-radio-on", state == "On"), ("qs-radio-connected", bool(connected)),
                                  ("qs-radio-expanded", expanded)):
                (style.add_class if enabled else style.remove_class)(name)
        if not self.kind:
            return
        data = self.desktop.radios.get(self.kind, {})
        self.notice.set_text("Wi-Fi networks" if self.kind == "wifi" else "Bluetooth devices")
        self.scan.set_sensitive(self.kind not in self.busy and self.kind not in self.scanning
                                and data.get("state") == "On")
        self.scan.set_label("Scan" if self.kind == "bluetooth" else "Refresh")
        devices = [entry for entry in data.get("devices", ()) if entry["id"] and not entry.get("wired")
                   and data.get("state") == "On"]
        results = (self.kind, devices, data.get("state"), self.kind in self.busy)
        if results == self.results:
            return
        self.results = results
        visible_ids = {entry["id"] for entry in devices}
        for device in self.rows.keys() - visible_ids:
            self.rows.pop(device).destroy()
        for entry in devices:
            device = entry["id"]
            if device not in self.rows:
                row = self.rows[device] = QuickDevice(self.kind, device, self.action)
                self.list.add(row)
                row.show_all()
            self.rows[device].update(entry, self.kind in self.busy)
        self.empty.set_visible(not devices)
        if not devices:
            radio = "Bluetooth" if self.kind == "bluetooth" else "Wi-Fi"
            message = {"On": "No devices found" if self.kind == "bluetooth" else "No Wi-Fi networks found",
                       "Off": f"{radio} is off", "Blocked": f"{radio} is blocked",
                       "Unavailable": f"{radio} is unavailable"}.get(data.get("state"), "Reading status…")
            self.empty_label.set_text(message)
        viewport_height = 0
        for row in self.list.get_children():
            if not row.get_visible():
                continue
            row_height = row.get_preferred_height()[1]
            if viewport_height + row_height > self.list_limit:
                break
            viewport_height += row_height
        self.listing.set_min_content_height(max(34, viewport_height))

    def set_message(self, message):
        self.feedback.set_text(message)
        self.feedback.set_visible(bool(message))

    def action(self, kind, action, *arguments):
        jobs = self.scanning if action == "scan" else self.busy
        if not kind or kind in self.busy or kind in jobs:
            return
        args = [str(RADIOS / kind), "--settings", action, *arguments]
        if kind == "wifi" and action == "connect":
            args.insert(1, "--dialog")
        try:
            process = Gio.Subprocess.new(args, Gio.SubprocessFlags.STDOUT_SILENCE | Gio.SubprocessFlags.STDERR_PIPE)
        except GLib.Error as error:
            self.set_message(error.message)
            return
        jobs.add(kind)
        self.set_message({"scan": "Scanning…", "connect": "Connecting…",
                          "disconnect": "Disconnecting…", "toggle-power": "Changing radio power…"}[action])
        self.update()

        def finish(proc, result):
            jobs.remove(kind)
            if self.get_mapped():
                try:
                    _, _, error = proc.communicate_utf8_finish(result)
                    message = "" if proc.get_successful() else (error or "Could not complete the action.").strip()
                    if self.kind == kind and kind not in self.busy:
                        self.set_message(message)
                except GLib.Error as error:
                    if self.kind == kind and kind not in self.busy:
                        self.set_message(error.message)
                self.update()
            self.desktop.refresh_radios()

        process.communicate_utf8_async(None, None, finish)


def get_levels():
    levels = {}
    try:
        volume = run("env", "LC_ALL=C", "pactl", "get-sink-volume", "@DEFAULT_SINK@")
        if percentage := re.search(r"(\d+)%", volume):
            levels["volume"] = int(percentage[1])
        levels["muted"] = run("env", "LC_ALL=C", "pactl", "get-sink-mute", "@DEFAULT_SINK@").endswith("yes")
    except (OSError, subprocess.SubprocessError):
        pass
    try:
        brightness = run("brightnessctl", "-c", "backlight", "-m").splitlines()[0]
        levels["brightness"] = int(brightness.split(",")[3].rstrip("%"))
    except (IndexError, OSError, ValueError, subprocess.SubprocessError):
        pass
    return levels


class QuickSettings(Gtk.Box):
    def __init__(self, desktop, list_limit):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=10, border_width=14, width_request=368)
        self.get_style_context().add_class("qs-dashboard")
        self.desktop = desktop
        self.section = None
        self.sliders = {}
        self.pending = {}

        header = Gtk.Box(spacing=8, margin_bottom=3)
        identity = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=1, hexpand=True, valign=Gtk.Align.CENTER)
        host = quick_label(socket.gethostname(), "qs-host", xalign=0, ellipsize=Pango.EllipsizeMode.END,
                           max_width_chars=16)
        identity.add(host)
        try:
            os_name = platform.freedesktop_os_release().get("NAME", "Linux")
        except OSError:
            os_name = "Linux"
        identity.add(quick_label(os_name, "qs-caption", xalign=0))
        header.add(identity)
        self.battery = Gtk.Box(spacing=4, valign=Gtk.Align.CENTER)
        self.battery.get_style_context().add_class("qs-battery")
        self.battery.add(quick_label("", "qs-icon"))
        self.battery_value = Gtk.Label()
        self.battery.add(self.battery_value)
        self.battery.show_all()
        self.battery.set_no_show_all(True)
        self.show_battery(desktop.battery_percent)
        header.add(self.battery)
        close = button("", desktop.close_quick, "Close Quick Settings")
        close.get_style_context().add_class("qs-close")
        close.get_style_context().add_class("qs-icon")
        close.set_valign(Gtk.Align.CENTER)
        header.add(close)
        self.add(header)

        self.radios = QuickRadios(desktop, self.select, list_limit)
        self.add(self.radios)

        audio = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        audio.get_style_context().add_class("qs-card")
        audio.get_style_context().add_class("qs-levels")
        self.mute = button("", self.toggle_mute, "Mute")
        self.mute.get_style_context().add_class("qs-icon")
        self.mute.get_style_context().add_class("qs-level-icon")
        sunlight = quick_label("", "qs-icon", "qs-level-icon")
        for key, title, lower, icon in (("volume", "Volume", 0, self.mute), ("brightness", "Brightness", 1, sunlight)):
            row = Gtk.Box(spacing=8)
            row.get_style_context().add_class(f"qs-{key}")
            icon.set_valign(Gtk.Align.CENTER)
            row.add(icon)
            meter = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3, hexpand=True)
            labels = Gtk.Box(spacing=5)
            labels.add(quick_label(title, "qs-control-label", xalign=0, hexpand=True))
            value = quick_label("", "qs-caption", xalign=1, valign=Gtk.Align.CENTER)
            labels.add(value)
            meter.add(labels)
            slider = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, lower, 100, 1)
            slider.get_style_context().add_class("qs-scale")
            slider.set_draw_value(False)
            slider.get_accessible().set_name(title)
            meter.add(slider)
            handler = slider.connect("value-changed", self.level_changed, key, value)
            self.sliders[key] = (slider, value, handler, row)
            row.add(meter)
            audio.add(row)
        self.add(audio)

        settings = button(None, lambda: self.launch(ROOT / "settings/kestreldesk-settings.py", "--connections"))
        settings.get_style_context().add_class("qs-settings-link")
        settings.get_style_context().add_class("qs-card")
        settings.get_accessible().set_name("KestrelDesk Settings")
        link = Gtk.Box(spacing=8)
        link.add(quick_label("", "qs-icon", "qs-accent"))
        link.add(Gtk.Label(label="KestrelDesk Settings", xalign=0, hexpand=True))
        link.add(quick_label("󰏌", "qs-icon", "qs-caption"))
        settings.add(link)
        self.add(settings)

        footer = Gtk.Box(spacing=8, homogeneous=True)
        footer.add(self.power_button("", "Lock", lambda: self.launch(ACTION, "lock")))
        self.power_arrow = quick_label("›", "qs-caption")
        self.power_toggle = self.power_button("", "Power", lambda: self.select("power"), self.power_arrow)
        footer.add(self.power_toggle)
        self.add(footer)

        self.power = Gtk.Revealer(transition_type=Gtk.RevealerTransitionType.NONE)
        self.power_content = Gtk.Stack(hhomogeneous=False, vhomogeneous=False)
        self.power_content.get_style_context().add_class("qs-card")
        self.power_content.get_style_context().add_class("qs-section")
        actions = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        sleep = Gtk.Box(spacing=6, homogeneous=True)
        sleep.add(self.power_button("󰤄", "Suspend", lambda: self.launch(ACTION, "suspend")))
        sleep.add(self.power_button("󰒲", "Hibernate", lambda: self.launch(ACTION, "hibernate")))
        actions.add(sleep)
        system = Gtk.Box(spacing=6, homogeneous=True)
        system.add(self.power_button("󰑐", "Restart", lambda: self.confirm_power("reboot", "Restart")))
        system.add(self.power_button("", "Power off", lambda: self.confirm_power("poweroff", "Power off")))
        actions.add(system)
        self.power_content.add_named(actions, "actions")
        confirm = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        self.confirm_message = quick_label("", "qs-control-label", xalign=0)
        confirm.add(self.confirm_message)
        confirm_actions = Gtk.Box(spacing=6, homogeneous=True)
        confirm_actions.add(button("Cancel", lambda: self.power_content.set_visible_child_name("actions")))
        self.confirm_button = button("", lambda: self.launch(PANEL, self.power_action))
        self.confirm_button.get_style_context().add_class("qs-danger")
        confirm_actions.add(self.confirm_button)
        confirm.add(confirm_actions)
        self.power_content.add_named(confirm, "confirm")
        self.power.add(self.power_content)
        self.power.show_all()
        self.power.set_no_show_all(True)
        self.power.hide()
        self.add(self.power)
        self.update()

    def power_button(self, icon, title, action, trailing=None):
        control = button(None, action)
        control.get_style_context().add_class("qs-action")
        control.get_accessible().set_name(title)
        row = Gtk.Box(spacing=5, halign=Gtk.Align.CENTER)
        row.add(quick_label(icon, "qs-icon", "qs-accent"))
        row.add(Gtk.Label(label=title))
        if trailing is not None:
            row.add(trailing)
        control.add(row)
        return control

    def show_battery(self, percent):
        self.battery.set_visible(percent is not None)
        if percent is not None:
            self.battery_value.set_text(f"{percent}%")

    def confirm_power(self, action, label):
        self.power_action = action
        self.confirm_message.set_text(f"{label} the system?")
        self.confirm_button.set_label(label)
        self.power_content.set_visible_child_name("confirm")

    def select(self, section):
        self.show_section(None if self.section == section else section)

    def show_section(self, section):
        self.section = section
        self.radios.select(section if section in ("wifi", "bluetooth") else None)
        self.power.set_visible(section == "power")
        self.power.set_reveal_child(section == "power")
        self.power_arrow.set_text("⌄" if section == "power" else "›")
        style = self.power_toggle.get_style_context()
        if section == "power":
            style.add_class("qs-power-open")
            self.power_content.set_visible_child_name("actions")
        else:
            style.remove_class("qs-power-open")
        self.focus_audio()

    def focus_audio(self):
        if self.section == "audio" and self.get_mapped():
            self.sliders["volume"][0].grab_focus()

    def launch(self, *args):
        self.desktop.close_quick()
        start(*args)

    def toggle_mute(self):
        start(PANEL, "mute")
        self.desktop.levels["muted"] = not self.desktop.levels.get("muted", False)
        self.update()

    def level_changed(self, slider, key, label):
        value = round(slider.get_value())
        label.set_text(f"{value}%")
        if key in self.pending:
            GLib.source_remove(self.pending[key])

        def apply():
            self.pending.pop(key)
            self.desktop.levels[key] = value
            start(PANEL, key, str(value))
            return GLib.SOURCE_REMOVE

        self.pending[key] = GLib.timeout_add(75, apply)

    def update(self):
        self.radios.update()
        levels = self.desktop.levels
        muted = levels.get("muted", False)
        for key, (slider, label, handler, row) in self.sliders.items():
            is_muted = muted and key == "volume"
            style = row.get_style_context()
            (style.add_class if is_muted else style.remove_class)("qs-muted")
            if key in self.pending or slider.get_state_flags() & Gtk.StateFlags.ACTIVE:
                continue
            value = levels.get(key)
            slider.set_sensitive(value is not None)
            label.set_text("Muted" if is_muted else (f"{value}%" if value is not None else "—"))
            if value is not None:
                with slider.handler_block(handler):
                    slider.set_value(value)
        self.mute.set_sensitive("muted" in levels)
        self.mute.set_label("󰝟" if muted else "")
        mute_action = "Unmute" if muted else "Mute"
        self.mute.set_tooltip_text(mute_action)
        self.mute.get_accessible().set_name(mute_action)


class StatusMeters(Gtk.Box):
    def __init__(self):
        super().__init__(spacing=4)
        self.usb = Gtk.Label(label="", no_show_all=True, valign=Gtk.Align.CENTER)
        self.add(self.usb)
        self.meters = []

    def update(self, meters, usb_mounted):
        self.usb.set_visible(usb_mounted)
        while len(self.meters) > len(meters):
            row, _, _ = self.meters.pop()
            row.destroy()
        while len(self.meters) < len(meters):
            row = Gtk.Box(spacing=8)
            row.get_style_context().add_class("status-meter")
            icon = Gtk.Label(valign=Gtk.Align.CENTER)
            value = Gtk.Label(valign=Gtk.Align.CENTER)
            row.add(icon)
            row.add(value)
            self.add(row)
            row.show_all()
            self.meters.append((row, icon, value))
        for (_, icon, value), (markup, text) in zip(self.meters, meters):
            icon.set_markup(markup)
            value.set_text(text)


class MonocleTabs:
    def __init__(self, monitor, move):
        self.window = surface(monitor, Layer.Layer.TOP, (Layer.Edge.BOTTOM, Layer.Edge.LEFT, Layer.Edge.RIGHT),
                              "kestreldesk-monocle")
        self.window.get_style_context().add_class("monocle-tabs")
        Layer.auto_exclusive_zone_enable(self.window)
        self.workspace = None
        self.active = None
        self.buttons = {}
        layout = Gtk.Box(spacing=6, height_request=TAB_HEIGHT)
        self.titles = Gtk.Box(spacing=1)
        layout.pack_start(self.titles, True, True, 0)
        actions = Gtk.Box(spacing=2, margin_end=6)
        self.controls = []
        for css_class, title, action in (
            ("tab-previous", "Move selected tab left", lambda: move(self.workspace, self.active, -1)),
            ("tab-next", "Move selected tab right", lambda: move(self.workspace, self.active, 1)),
            ("tab-close", "Close selected window", self.close_selected),
        ):
            dot = button("", action, title)
            dot.get_style_context().add_class("tab-dot")
            dot.get_style_context().add_class(css_class)
            dot.get_accessible().set_name(title)
            actions.add(dot)
            self.controls.append(dot)
        layout.pack_end(actions, False, False, 0)
        self.window.add(layout)
        self.window.show_all()

    def close_selected(self):
        if self.active is not None:
            target = json.dumps("address:" + self.active)
            dispatch(f"hl.dsp.window.close({{window={target}}})")

    def update(self, workspace, entries, order, active):
        self.workspace = workspace
        self.active = active if active in entries else None
        for address in self.buttons.keys() - entries.keys():
            self.buttons.pop(address).destroy()
        for position, address in enumerate(order):
            entry = entries[address]
            name = entry["title"] or entry["class"] or "Window"
            if address not in self.buttons:
                target = json.dumps("address:" + address)
                tab = button(name, lambda selector=target: dispatch(f"hl.dsp.focus({{window={selector}}})"), name)
                caption = tab.get_child()
                caption.set_ellipsize(Pango.EllipsizeMode.END)
                caption.set_max_width_chars(28)
                self.titles.pack_start(tab, False, False, 0)
                self.buttons[address] = tab
                tab.show_all()
            tab = self.buttons[address]
            if tab.get_label() != name:
                tab.set_label(name)
                tab.set_tooltip_text(name)
            if self.titles.child_get_property(tab, "position") != position:
                self.titles.reorder_child(tab, position)
            style = tab.get_style_context()
            (style.add_class if address == self.active else style.remove_class)("selected")
        for dot in self.controls:
            dot.set_sensitive(self.active is not None)


class Dots(Gtk.DrawingArea):
    def __init__(self):
        super().__init__(width_request=162, height_request=BAR_HEIGHT)
        self.active = 1
        self.windows = set()
        self.colors = {}
        self.add_events(Gdk.EventMask.BUTTON_PRESS_MASK)
        self.connect("draw", self.paint)
        self.connect("button-press-event", self.select)
        self.set_tooltip_text("Switch workspace")

    def select(self, _, event):
        if event.button == 1:
            workspace = min(6, int(event.x // (self.get_allocated_width() / 6)) + 1)
            dispatch(f'hl.dsp.focus({{ workspace = "{workspace}" }})')

    def update(self, active, windows, colors):
        if (active, windows, colors) != (self.active, self.windows, self.colors):
            self.active, self.windows, self.colors = active, windows, colors
            self.queue_draw()

    def paint(self, _, cr):
        colors = self.colors
        if not colors:
            return
        y = self.get_allocated_height() / 2
        slot = self.get_allocated_width() / 6
        for workspace in range(1, 7):
            x = slot * (workspace - 0.5)
            if workspace == self.active:
                rgb(cr, colors.get("accent", "#91aec9"))
                cr.set_line_cap(cairo.LINE_CAP_ROUND)
                cr.set_line_width(7)
                cr.move_to(x - 6, y)
                cr.line_to(x + 6, y)
                cr.stroke()
                continue
            occupied = workspace in self.windows
            rgb(cr, colors.get("accent" if occupied else "white", "#91aec9"), 0.8 if occupied else 0.45)
            cr.arc(x, y, 3.5 if occupied else 2.5, 0, 6.2832)
            cr.fill()


class Desktop(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="io.github.ib699.KestrelDeskPanel",
                         flags=Gio.ApplicationFlags.HANDLES_COMMAND_LINE)
        self.bars = []
        self.quick = self.background = self.idle = None
        self.backdrop = self.quick_monitor = self.quick_content = None
        self.tabs = {}
        self.tab_order = {}
        self.wallpaper = self.timeout = self.palette = None
        self.visible = True
        self.css = Gtk.CssProvider()
        self.ready = False
        self.refresh_pending = False
        self.radios = {}
        self.levels = {}
        self.battery_percent = None
        self.radio_refresh_pending = False
        self.usb_mounted = False

    def do_command_line(self, request):
        self.activate()
        args = request.get_arguments()[1:]
        if args and args[0] == "quick":
            section = args[1] if len(args) > 1 and args[1] in ("wifi", "bluetooth", "audio", "power") else None
            self.toggle_quick(section=section)
        elif args and args[0] == "bar":
            self.visible = not self.visible
            for window, *_ in self.bars:
                window.set_visible(self.visible)
            self.refresh_bar()
        return 0

    def do_activate(self):
        if self.ready:
            return
        self.ready = True
        self.hold()
        Gtk.Settings.get_default().set_property("gtk-enable-animations", False)
        GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, self.stop)
        display = Gdk.Display.get_default()
        display.connect("monitor-added", self.rebuild)
        display.connect("monitor-removed", self.rebuild)
        Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), self.css,
                                                 Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        self.rebuild()
        GLib.timeout_add_seconds(2, self.refresh)
        GLib.timeout_add_seconds(4, self.refresh_radios)
        self.refresh_radios()
        Thread(target=self.events, daemon=True).start()

    def stop(self):
        self.quit()
        return GLib.SOURCE_REMOVE

    def do_shutdown(self):
        for process in (self.background, self.idle):
            if process and process.poll() is None:
                process.terminate()
        Gtk.Application.do_shutdown(self)

    def refresh_radios(self):
        if self.radio_refresh_pending:
            return GLib.SOURCE_CONTINUE
        self.radio_refresh_pending = True

        def fetch():
            data = {}
            for kind in ("wifi", "bluetooth"):
                try:
                    data[kind] = json.loads(run(RADIOS / kind, "--settings", "status"))
                except (OSError, ValueError, subprocess.SubprocessError):
                    data[kind] = {"state": "Unavailable"}
            try:
                mounted = subprocess.run([ROOT / "scripts/hardware/usb-media.py", "status"],
                                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3).returncode == 0
            except (OSError, subprocess.SubprocessError):
                mounted = False
            levels = get_levels()

            def finish():
                self.radio_refresh_pending = False
                self.radios, self.usb_mounted = data, mounted
                self.levels = levels
                if self.quick_content:
                    self.quick_content.update()
                return GLib.SOURCE_REMOVE

            GLib.idle_add(finish)

        Thread(target=fetch, daemon=True).start()
        return GLib.SOURCE_CONTINUE

    def events(self):
        path = Path(os.environ["XDG_RUNTIME_DIR"]) / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"] / ".socket2.sock"
        try:
            with socket.socket(socket.AF_UNIX) as connection:
                connection.connect(str(path))
                for line in connection.makefile():
                    if line.startswith(("workspace", "focusedmon", "activewindow", "openwindow", "closewindow",
                                        "movewindow", "fullscreen", "configreloaded", "activelayout",
                                        "custom>>kestreldesk-layout")):
                        if not self.refresh_pending:
                            self.refresh_pending = True
                            GLib.timeout_add(35, self.refresh_once)
        except OSError:
            pass

    def refresh_once(self):
        self.refresh_pending = False
        self.refresh_bar()
        return GLib.SOURCE_REMOVE

    def rebuild(self, *_):
        self.close_quick()
        for tabs in self.tabs.values():
            tabs.window.destroy()
        self.tabs.clear()
        for window, *_ in self.bars:
            window.destroy()
        self.bars.clear()
        display = Gdk.Display.get_default()
        for index in range(display.get_n_monitors()):
            monitor = display.get_monitor(index)
            window = surface(monitor, Layer.Layer.TOP, (Layer.Edge.TOP, Layer.Edge.LEFT, Layer.Edge.RIGHT))
            window.get_style_context().add_class("desktop-bar")
            Layer.auto_exclusive_zone_enable(window)
            layout = Gtk.Box(spacing=10, height_request=BAR_HEIGHT)
            start_box = Gtk.Box(spacing=4, margin_start=4)
            arch = button("", lambda output=monitor: self.toggle_quick(output), "Quick Settings")
            arch.get_style_context().add_class("arch-button")
            start_box.add(arch)
            dots = Dots()
            start_box.add(dots)
            mode = button("󰕮", tooltip="Window layout")
            mode.connect("clicked", self.cycle_layout)
            start_box.add(mode)
            clock = Gtk.Label()
            right = Gtk.Box(margin_end=6)
            status = StatusMeters()
            right.add(status)
            language = button("US", lambda: start(ACTION, "keyboard"), "Keyboard layout")
            language.get_style_context().add_class("keyboard-layout")
            language.set_margin_start(2)
            right.add(language)
            status_actions = Gtk.Box(spacing=4, margin_start=4)
            status_actions.get_style_context().add_class("status-actions")
            bluetooth = button("󰂲", lambda output=monitor: self.toggle_quick(output, "bluetooth"), "Bluetooth")
            bluetooth.get_style_context().add_class("bluetooth-button")
            wifi = button("󰤭", lambda output=monitor: self.toggle_quick(output, "wifi"), "Wi-Fi")
            status_actions.add(bluetooth)
            status_actions.add(wifi)
            audio = button("", lambda output=monitor: self.toggle_quick(output, "audio"), "Audio")
            status_actions.add(audio)
            status_actions.add(button("", lambda output=monitor: self.toggle_quick(output, "power"), "Power"))
            right.add(status_actions)
            layout.pack_start(start_box, False, False, 0)
            layout.set_center_widget(clock)
            layout.pack_end(right, False, False, 0)
            window.add(layout)
            window.show_all()
            window.set_visible(self.visible)
            self.bars.append((window, monitor, dots, mode, clock, status, language, bluetooth, wifi, audio))
        self.refresh()

    def cycle_layout(self, mode):
        if not hasattr(mode, "workspace"):
            return
        workspace, current = mode.workspace
        next_layout = {"dwindle": "monocle", "monocle": "master", "master": "dwindle"}.get(current, "dwindle")
        start("hyprctl", "eval", f'hl.workspace_rule({{workspace="{workspace}", layout="{next_layout}"}}); '
              'hl.dispatch(hl.dsp.event("kestreldesk-layout"))')

    def move_tab(self, workspace, active, offset):
        order = self.tab_order.get(workspace, [])
        if active not in order or len(order) < 2:
            return
        current = order.index(active)
        neighbor = (current + offset) % len(order)
        source = json.dumps("address:" + active)
        target = json.dumps("address:" + order[neighbor])
        try:
            result = run("hyprctl", "eval", f"hl.dispatch(hl.dsp.focus({{window={source}}})); "
                         f"hl.dispatch(hl.dsp.window.swap({{target={target}}}))")
        except (OSError, subprocess.SubprocessError):
            return
        if result == "ok":
            order[current], order[neighbor] = order[neighbor], order[current]
            self.refresh_bar()

    def update_tabs(self, monitor, workspace, entries, active):
        tabs = self.tabs.get(monitor)
        if len(entries) < 2 or not self.visible:
            if tabs:
                tabs.window.destroy()
                del self.tabs[monitor]
            return
        entries_by_address = {entry["address"]: entry for entry in entries}
        order = [address for address in self.tab_order.get(workspace, ()) if address in entries_by_address]
        known = set(order)
        order.extend(address for address in entries_by_address if address not in known)
        self.tab_order[workspace] = order
        if not tabs:
            tabs = self.tabs[monitor] = MonocleTabs(monitor, self.move_tab)
        tabs.update(workspace, entries_by_address, order, active)

    def refresh_bar(self):
        try:
            monitors = ipc("monitors")
            spaces = {entry["id"]: entry for entry in ipc("workspaces")}
            window = ipc("activewindow")
            keys = ipc("devices").get("keyboards", [])
            monocle = {entry["activeWorkspace"]["id"] for entry in monitors
                       if spaces.get(entry["activeWorkspace"]["id"], {}).get("tiledLayout") == "monocle"}
            clients = ipc("clients") if monocle else []
        except (OSError, ValueError, subprocess.SubprocessError):
            return
        keyboard = next((entry for entry in keys if entry.get("main")), {})
        language = "IR" if "Persian" in keyboard.get("active_keymap", "") else "US"
        now = datetime.datetime.now().strftime("%a %d %b - %H:%M")
        meters = []
        percentages = []
        for battery in battery_info()["batteries"]:
            percent = battery["percent"]
            if percent is None:
                continue
            percentages.append(percent)
            glyph = ""[min(4, percent // 20)]
            icon = "" if battery["status"] == "Charging" else f'<span size="165%">{glyph}</span>'
            meters.append((icon, f"{percent}%"))
        self.battery_percent = round(sum(percentages) / len(percentages)) if percentages else None
        if self.quick_content:
            self.quick_content.show_battery(self.battery_percent)
        with open("/proc/meminfo") as memory:
            mem = {parts[0].rstrip(":"): int(parts[1]) for line in memory if len(parts := line.split()) >= 2}
        used_ram = (mem["MemTotal"] - mem["MemAvailable"]) / 1048576
        meters.insert(0, ('<span size="155%"></span>', f"{used_ram:.1f}G"))
        bluetooth_data, wifi_data = self.radios.get("bluetooth", {}), self.radios.get("wifi", {})
        for _, monitor, dots, mode, clock, status, key, bluetooth, wifi, audio in self.bars:
            geometry = monitor.get_geometry()
            output = next((entry for entry in monitors if (entry["x"], entry["y"]) == (geometry.x, geometry.y)), {})
            active = output.get("activeWorkspace", {}).get("id", 1)
            space = spaces.get(active, {})
            dots.update(active if 1 <= active <= 6 else 1,
                        {idx for idx, item in spaces.items() if item.get("windows")}, self.colors)
            layout_name = space.get("tiledLayout", "dwindle")
            glyph, layout_title = LAYOUTS.get(layout_name, LAYOUTS["dwindle"])
            mode.workspace = (active, layout_name)
            mode.set_label(glyph)
            mode.set_tooltip_text(f"{layout_title} · Click to change layout")
            clock.set_text(now)
            status.update(meters, self.usb_mounted)
            key.set_label(language)
            bluetooth.set_label("" if bluetooth_data.get("state") == "On" else "󰂲")
            bluetooth.set_tooltip_text(radio_connected(bluetooth_data) or "Bluetooth")
            wifi.set_label("" if radio_connected(wifi_data) else "󰤭")
            wifi.set_tooltip_text(radio_connected(wifi_data) or "Wi-Fi")
            audio.set_label("󰖁" if self.levels.get("muted") else "")
            entries = [item for item in clients if item["workspace"]["id"] == active and not item["floating"]]
            if any(item.get("fullscreen", 0) & 2 for item in entries):
                entries = []
            selected = window.get("address") if output.get("focused") else space.get("lastwindow")
            self.update_tabs(monitor, active, entries, selected)

    def refresh(self):
        palette, wallpaper = saved_desktop()
        if palette != self.palette:
            self.palette = palette
            self.colors = palette_colors(palette)
            bg = self.colors.get("black", "#25282d")
            fg = self.colors.get("white", "#e6edf3")
            surface_color = self.colors.get("grey", "#353c4b")
            accent = self.colors.get("accent", "#91aec9")
            quick_accent = self.colors.get("accent", self.colors.get("blue", accent))
            muted = self.colors.get("muted", "#b8c2ce")
            green = self.colors.get("green", "#89b482")
            yellow = self.colors.get("yellow", "#ebcf9c")
            red = self.colors.get("red", "#ec6b64")
            css = f"""
            @define-color qs_bg {bg};
            @define-color qs_fg {fg};
            @define-color qs_caption {muted};
            @define-color qs_accent {quick_accent};
            .desktop-bar, .monocle-tabs {{ background: {bg}; color: {fg}; }}
            .desktop-bar, .monocle-tabs {{ font-family: "JetBrainsMono Nerd Font Mono"; font-size: 13px; }}
            .desktop-bar {{ border-radius: 0; }}
            .desktop-bar button {{ min-width: 23px; min-height: 23px; padding: 0 3px; font-size: 19px; color: {accent}; }}
            .desktop-bar button.arch-button {{ min-width: 17px; padding: 0 1px; border-width: 0; font-size: 19px; }}
            .desktop-bar .status-actions button, .desktop-bar .status-meter {{ padding: 0 5px; }}
            .desktop-bar .status-actions button {{ min-width: 17px; border-width: 0; }}
            .desktop-bar .status-actions button.bluetooth-button {{ font-size: 14px; }}
            .desktop-bar button.keyboard-layout {{ font-size: 14px; font-weight: 700; }}
            .desktop-bar button:hover, .monocle-tabs button:hover {{ background: {surface_color}; color: {fg}; }}
            .monocle-tabs button {{ min-height: 20px; padding: 0 8px; border-width: 0; border-radius: 0;
                                    font-size: 12px; color: {fg}; }}
            .monocle-tabs button.selected {{ background: {surface_color}; color: {accent}; box-shadow: inset 0 2px {accent}; }}
            .monocle-tabs button.tab-dot {{ min-width: 14px; padding: 0 2px; font-size: 10px; }}
            .monocle-tabs button.tab-previous {{ color: {green}; }}
            .monocle-tabs button.tab-next {{ color: {yellow}; }}
            .monocle-tabs button.tab-close {{ color: {red}; }}
            .monocle-tabs button.tab-dot:disabled {{ opacity: 0.45; }}
            .quick-dismiss {{ background-color: transparent; background-image: none; }}
            """
            self.css.load_from_data((css + QUICK_CSS.read_text()).encode())
        if wallpaper != self.wallpaper:
            new_background = start("swaybg", "-i", wallpaper, "-m", "fill")
            self.wallpaper = wallpaper
            if self.background and self.background.poll() is None:
                self.background.terminate()
            self.background = new_background
        seconds = number(IDLE_STATE)
        seconds = 600 if seconds is None else seconds
        if seconds != self.timeout:
            self.timeout = seconds
            if self.idle and self.idle.poll() is None:
                self.idle.terminate()
            self.idle = None
            if shutil.which("hypridle"):
                runtime = Path(os.environ["XDG_RUNTIME_DIR"]) / "hypr" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"]
                config = runtime / "kestreldesk-hypridle.conf"
                lock = shlex.quote(str(ACTION)) + " lock"
                text = (f"general {{\n  lock_cmd = {lock}\n"
                        "  before_sleep_cmd = loginctl lock-session\n  inhibit_sleep = 3\n}\n")
                if seconds:
                    off = shlex.quote('hl.dsp.dpms({action="off"})')
                    on = shlex.quote('hl.dsp.dpms({action="on"})')
                    text += (f"listener {{\n  timeout = {seconds}\n"
                             f"  on-timeout = hyprctl dispatch {off}\n"
                             f"  on-resume = hyprctl dispatch {on}\n}}\n")
                config.write_text(text)
                self.idle = start("hypridle", "-c", config)
            elif seconds:
                self.idle = start("swayidle", "-w", "timeout", str(seconds),
                                  """hyprctl dispatch 'hl.dsp.dpms({action="off"})'""",
                                  "resume", """hyprctl dispatch 'hl.dsp.dpms({action="on"})'""")
        self.refresh_bar()
        return GLib.SOURCE_CONTINUE

    def close_quick(self, *_):
        if self.quick is not None:
            window, self.quick = self.quick, None
            backdrop, self.backdrop = self.backdrop, None
            self.quick_monitor = self.quick_content = None
            window.destroy()
            backdrop.destroy()
        return False

    def toggle_quick(self, monitor=None, section=None):
        display = Gdk.Display.get_default()
        if monitor is None:
            try:
                position = ipc("cursorpos")
                monitor = display.get_monitor_at_point(position["x"], position["y"])
            except (OSError, KeyError, ValueError, subprocess.SubprocessError):
                monitor = display.get_primary_monitor() or display.get_monitor(0)
        if self.quick is not None:
            if monitor == self.quick_monitor:
                if section is None or section == self.quick_content.section:
                    self.close_quick()
                else:
                    self.quick_content.show_section(section)
                return
            self.close_quick()
        if monitor is None:
            return
        self.quick_monitor = monitor
        top = next((bar.get_allocated_height() for bar, output, *_ in self.bars if output == monitor), BAR_HEIGHT)
        if not self.visible:
            top = 0
        edges = (Layer.Edge.TOP, Layer.Edge.RIGHT, Layer.Edge.BOTTOM, Layer.Edge.LEFT)
        backdrop = self.backdrop = surface(monitor, Layer.Layer.OVERLAY, edges, "kestreldesk-dismiss")
        Layer.set_exclusive_zone(backdrop, -1)
        Layer.set_margin(backdrop, Layer.Edge.TOP, top)
        backdrop.get_style_context().add_class("quick-dismiss")
        backdrop.add_events(Gdk.EventMask.BUTTON_PRESS_MASK)
        backdrop.connect("button-press-event", self.close_quick)
        backdrop.show_all()

        window = self.quick = surface(monitor, Layer.Layer.OVERLAY, edges[:2], "kestreldesk-quick")
        Layer.set_exclusive_zone(window, -1)
        Layer.set_margin(window, Layer.Edge.TOP, top + QUICK_TOP_MARGIN)
        Layer.set_margin(window, Layer.Edge.RIGHT, QUICK_SIDE_MARGIN)
        Layer.set_keyboard_mode(window, Layer.KeyboardMode.EXCLUSIVE)
        window.get_style_context().add_class("quick-panel")
        list_limit = max(60, min(260, monitor.get_geometry().height - top - 320))
        self.quick_content = QuickSettings(self, list_limit)
        window.add(self.quick_content)
        self.quick_content.show_section(section)

        def escape(_, event):
            if event.keyval == Gdk.KEY_Escape:
                self.close_quick()
                return True
            return False

        window.connect("key-press-event", escape)
        window.show_all()
        self.quick_content.focus_audio()
        start(RADIOS / "wifi", "warm")
        self.refresh_radios()


if __name__ == "__main__":
    sys.exit(Desktop().run(sys.argv))
