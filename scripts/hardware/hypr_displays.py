"""Hyprland display backend for the shared Displays page."""

import argparse
import fcntl
import json
import os
from pathlib import Path
import re
import selectors
import subprocess
import sys
import tempfile
import time

sys.dont_write_bytecode = True
import display_layout as displays

displays.STATE = displays.STATE.with_name("hyprland") / "displays.json"
MONITOR_RULES = displays.STATE.with_name("monitors.lua")


def request(*args):
    result = subprocess.run(["hyprctl", *args], text=True, capture_output=True, check=True, timeout=5)
    if args[0] == "eval" and "error" in result.stdout.lower():
        raise ValueError(result.stdout.strip())
    return result.stdout


def connected():
    data = json.loads(request("-j", "monitors", "all"))
    devices = []
    for output in data:
        if not re.fullmatch(r"[A-Za-z0-9_.-]+", output["name"]):
            continue
        modes = list(dict.fromkeys(match[0] for mode in output.get("availableModes", [])
                                  if (match := re.match(r"\d+x\d+", mode))))
        mode = f'{output["width"]}x{output["height"]}'
        if not modes and not output.get("disabled"):
            modes = [mode]
        scale = output.get("scale") or 1
        rect = (round(output["width"] / scale), round(output["height"] / scale),
                output["x"], output["y"]) if not output.get("disabled") else ()
        if modes:
            devices.append(displays.Monitor(name=output["name"], connection="connected",
                                            primary=bool(output.get("focused")), geometry=rect,
                                            modes=modes, preferred=modes[0], mode=mode if rect else ""))
    return devices, {entry["name"]: entry for entry in data}


def rule(output, **options):
    fields = {"output": output, **options}
    return "hl.monitor({" + ", ".join(f"{key}={json.dumps(value)}" for key, value in fields.items()) + "})"


def scale_for(mode, zoom):
    width, height = displays.size(mode)
    requested = zoom * 1.2
    supported = [step for step in range(60, 241) if width * 120 % step == height * 120 % step == 0]
    return min(supported, key=lambda step: abs(step - requested), default=120) / 120


def rules(monitors, settings):
    primary = displays.layout_primary(monitors, settings)
    if not primary:
        return []
    layout = settings.get("layout", "extend")
    ordered = [primary] + [item for item in monitors if item is not primary]
    if layout == "extend" and settings.get("external_side") == "left":
        ordered = ordered[1:] + ordered[:1]
    result = []
    x = 0
    shared = displays.shared_modes(monitors)
    mirror = settings.get("mirror", {})
    shared_mode = mirror.get("resolution")
    if layout == "mirror" and shared and shared_mode not in shared:
        shared_mode = shared[0]
    else:
        shared_mode = shared_mode if shared_mode in shared else None
    for monitor in ordered:
        if monitor is not primary and layout not in ("extend", "mirror"):
            continue
        preference = settings.get("monitors", {}).get(monitor.name, {})
        mode = preference.get("resolution", "auto")
        mode = mode if mode in monitor.modes else monitor.preferred
        zoom = preference.get("zoom", settings.get("zoom", 0)) or 100
        if layout == "mirror" and shared_mode:
            mode = shared_mode
            zoom = mirror.get("zoom") or 100
        scale = scale_for(mode, zoom)
        options = {"mode": mode, "scale": scale, "position": f"{x}x0"}
        if layout == "mirror" and shared_mode:
            if monitor is not primary:
                options["mirror"] = primary.name
        else:
            x += round(displays.size(mode)[0] / scale)
        result.append(rule(monitor.name, **options))
    if layout not in ("extend", "mirror"):
        result.extend(rule(monitor.name, disabled=True) for monitor in monitors if monitor is not primary)
    return result


def current_rules(outputs):
    active, disabled = [], []
    for name, output in outputs.items():
        if not re.fullmatch(r"[A-Za-z0-9_.-]+", name):
            continue
        if output.get("disabled"):
            disabled.append(rule(name, disabled=True))
            continue
        values = {
            "mode": f'{output["width"]}x{output["height"]}@{output["refreshRate"]}',
            "position": f'{output["x"]}x{output["y"]}', "scale": output["scale"],
            "transform": output.get("transform", 0),
        }
        mirror = output.get("mirrorOf")
        if isinstance(mirror, str) and mirror and mirror != "none":
            values["mirror"] = mirror
        active.append(rule(name, **values))
    return active + disabled


def apply(plan):
    if plan:
        request("eval", "\n".join(plan))


def save_rules(plan):
    MONITOR_RULES.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=MONITOR_RULES.parent, delete=False) as pending:
        path = Path(pending.name)
        try:
            pending.write("\n".join(plan) + "\n")
            pending.flush()
            os.replace(path, MONITOR_RULES)
        finally:
            path.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group(required=True)
    for name in ("status", "preview", "configure", "hotplug"):
        action.add_argument(f"--{name}", action="store_true")
    parser.add_argument("--layout", choices=displays.LAYOUTS)
    parser.add_argument("--external-side", choices=("left", "right"))
    parser.add_argument("--output")
    parser.add_argument("--resolution")
    parser.add_argument("--zoom", type=int)
    parser.add_argument("--all-displays", action="store_true")
    args = parser.parse_args()
    if args.zoom is not None and args.zoom != 0 and not 50 <= args.zoom <= 200:
        parser.error("Zoom must be between 50 and 200 percent, or 0 for automatic.")

    runtime = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
    with open(f"{runtime}/kestreldesk-hypr-displays.lock", "a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | (fcntl.LOCK_NB if args.hotplug else 0))
        settings = displays.load_settings()
        monitors, outputs = connected()
        if args.status:
            print(json.dumps(displays.describe(monitors, settings, {
                name: entry.get("description", name) for name, entry in outputs.items()
            })))
            return
        if args.hotplug:
            if settings:
                plan = rules(monitors, settings)
                apply(plan)
                if plan:
                    save_rules(plan)
            return
        displays.configure(settings, monitors, args)
        plan = rules(monitors, settings)
        if args.configure:
            apply(plan)
            displays.save_settings(settings)
            save_rules(plan)
            return
        restore = current_rules(outputs)
        keep = False
        try:
            apply(plan)
            deadline = time.monotonic() + displays.PREVIEW_SECONDS
            print(json.dumps({"deadline": deadline}), flush=True)
            with selectors.DefaultSelector() as selector:
                selector.register(sys.stdin, selectors.EVENT_READ)
                if selector.select(max(0, deadline - time.monotonic())):
                    if os.read(sys.stdin.fileno(), 16) == b"keep\n" and time.monotonic() < deadline:
                        displays.save_settings(settings)
                        save_rules(plan)
                        keep = True
        finally:
            if not keep:
                apply(restore)


if __name__ == "__main__":
    try:
        main()
    except BlockingIOError:
        pass
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        sys.exit(str(error))
