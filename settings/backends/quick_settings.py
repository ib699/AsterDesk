"""Keep Eww in sync when the Settings app edits a connection."""

import os
import subprocess


def update_panel(**values):
    if not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        try:
            subprocess.run(["eww", "update", *(f"{name}={value}" for name, value in values.items())],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
        except FileNotFoundError:
            pass
