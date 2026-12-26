#!/usr/bin/python -I
"""Proton user_settings.py and optional Steam launch wrapper for native Vulkan."""
import json
import os
from pathlib import Path
import re
import sys


def environment():
    app = os.getenv("SteamAppId", "")
    if not os.getenv("AETHERIS_SESSION") or not re.fullmatch(r"[1-9][0-9]{0,9}", app):
        return {}
    # ARC Raiders: keep the Vulkan layer off for the launcher and the game,
    # including when Steam itself inherited MANGOHUD=1.
    if app == "1808500":
        return {"DISABLE_MANGOHUD": "1"}
    if any(k in os.environ for k in ("MANGOHUD", "MANGOHUD_CONFIG", "MANGOHUD_CONFIGFILE",
                                     "MANGOHUD_FPS_LIMIT", "DISABLE_MANGOHUD")):
        return {}
    home = Path.home()
    prefs = json.loads((home / ".config/aetheris/ventanas-extra.json").read_text())
    folder = home / ".cache/aetheris/limites"
    if prefs.get("enabled") is not True or not (folder / "estado.json").exists():
        return {}
    if any(Path(arg.replace("\\", "/")).name.lower() in ("modorganizer.exe", "modorganizer2.exe")
           for arg in sys.argv[1:]):
        return {}
    # One diagnostic launch. Match the Steam target, never a prefix helper,
    # and consume the flag atomically before setting any MangoHud variables.
    if len(sys.argv) >= 3 and sys.argv[1] == "waitforexitandrun":
        exe = Path(sys.argv[2].replace("\\", "/")).name.lower()
        if re.fullmatch(r"[a-z0-9._ -]{1,160}\.exe", exe):
            try:
                (folder / f"{app}.{exe}.skip-once").unlink()
            except FileNotFoundError:
                pass
            else:
                return {}
    path = folder / (app + ".conf")
    # Start uncapped. The focus service writes only after a real game is mapped.
    fd = os.open(path, os.O_CREAT | os.O_WRONLY | os.O_NOFOLLOW | os.O_NONBLOCK, 0o600)
    with os.fdopen(fd, "w") as stream:
        if os.fstat(fd).st_nlink != 1:
            return {}
        stream.write("no_display\nfps_limit=0\n")
        stream.truncate()
    return {"MANGOHUD": "1", "MANGOHUD_CONFIGFILE": str(path)}


try:
    user_settings = environment()
except (OSError, ValueError, AttributeError):
    user_settings = {}

if __name__ == "__main__" and len(sys.argv) > 1:
    os.execvpe(sys.argv[1], sys.argv[1:], {**os.environ, **user_settings})
