"""Adapter for editing KestrelDesk's Hyprland bindings in the shortcut editor."""

import os
from pathlib import Path
import re
import subprocess

from keybindings import Binding, KeyConfig, Shortcut

DEFAULTS = Path(__file__).resolve().parents[1] / "config/hyprland/bindings.tsv"
STATE = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "KestrelDesk/hyprland/bindings.tsv"
MODIFIERS = {"ALT": "Mod1Mask", "CTRL": "ControlMask", "SHIFT": "ShiftMask", "SUPER": "Mod4Mask"}


def source():
    return STATE.read_text() if STATE.is_file() else ""


class HyprKeys:
    aliases = {"MODKEY": "Mod1Mask"}
    modifiers = KeyConfig.modifiers
    _modifiers = KeyConfig._modifiers

    def __init__(self, content):
        self.source = content
        self.bindings, self.ids = [], []
        self.overrides = dict(line.split("\t", 1) for line in content.splitlines() if line)
        for line in DEFAULTS.read_text().splitlines():
            identifier, default, category, label = line.split("\t")
            keys = [part.strip() for part in self.overrides.get(identifier, default).split("+")]
            masks = [MODIFIERS[name] for name in keys[:-1]]
            key = keys[-1]
            symbol = "XF86XK_" + key[4:] if key.startswith("XF86") else "XK_" + key
            self.bindings.append(Binding(Shortcut("|".join(masks) or "0", symbol), f"hypr:{category}", label))
            self.ids.append(identifier)

    def render(self, changes):
        result = dict(self.overrides)
        for index, shortcut in changes.items():
            masks = self.modifiers(shortcut.modifiers)
            keys = [label for label, mask in MODIFIERS.items() if mask in masks]
            key = shortcut.key
            if key.startswith("XF86XK_"):
                key = "XF86" + key[7:]
            elif key.startswith("XK_"):
                key = key[3:]
            else:
                raise ValueError("This key has no name that Hyprland can use.")
            if len(keys) != len(masks) or not re.fullmatch(r"[a-zA-Z0-9_]+", key):
                raise ValueError("This shortcut uses modifiers or keys unavailable in Hyprland.")
            result[self.ids[index]] = " + ".join([*keys, key])
        return "".join(f"{identifier}\t{key}\n" for identifier, key in result.items())


def save(original, updated, atomic_write):
    if source() != original:
        raise ValueError("The Hyprland bindings changed on disk. Reopen Settings to load them.")
    STATE.parent.mkdir(parents=True, exist_ok=True)
    atomic_write(STATE, updated)
    try:
        result = subprocess.run(["hyprctl", "reload"], text=True, capture_output=True, timeout=5, check=True)
        if result.stdout.strip() != "ok":
            raise ValueError(result.stdout.strip() or "Hyprland could not reload shortcuts.")
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        atomic_write(STATE, original)
        subprocess.run(["hyprctl", "reload"], capture_output=True, check=False)
        raise ValueError(str(error)) from error
