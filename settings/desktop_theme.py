"""Read the desktop palette and wallpaper shared by both sessions."""

import os
from pathlib import Path
import re


PROJECT = Path(__file__).resolve().parents[1]
PALETTES = PROJECT / "themes/bar"
DEFAULT_WALLPAPER = PROJECT / "assets/wallpapers/asterdesk.png"
THEME_STATE = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "AsterDesk/theme"


def saved_desktop():
    try:
        lines = THEME_STATE.read_text().splitlines()
    except OSError:
        lines = []
    palette = lines[0] if lines and re.fullmatch(r"[a-z0-9_-]+", lines[0]) else "tundra"
    if not (PALETTES / palette).is_file():
        palette = "tundra"
    wallpaper = Path(lines[1]) if len(lines) > 1 else DEFAULT_WALLPAPER
    return palette, wallpaper.resolve() if wallpaper.is_file() else DEFAULT_WALLPAPER


def palette_colors(palette):
    return dict(re.findall(r"^(\w+)=(#[0-9a-fA-F]{6})$", (PALETTES / palette).read_text(), re.M))
