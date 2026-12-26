"""Recognize X11 child dialogs that don't advertise the modal state to Hyprland."""
import ast
import json
import os
from pathlib import Path
import re
import subprocess as sp
import sys


def output(*args):
    return sp.check_output(args, timeout=1.5, stderr=sp.DEVNULL, encoding="utf-8",
                           errors="replace", env={**os.environ, "LC_ALL": "C.UTF-8"})


def is_dialog(props, pid, title, xids):
    owner = re.search(r"^_NET_WM_PID = (\d+)$", props, re.M)
    name = re.search(r'^_NET_WM_NAME = (".*")$', props, re.M)
    parent = re.search(r"^WM_TRANSIENT_FOR: window id # (0x[\da-f]+)$", props, re.M)
    if not owner or int(owner[1]) != pid or not name or not parent or parent[1] not in xids:
        return False
    if not re.search(r"^_NET_WM_WINDOW_TYPE = _NET_WM_WINDOW_TYPE_DIALOG\b", props, re.M):
        return False
    try:
        return ast.literal_eval(name[1]) == title
    except (ValueError, SyntaxError):
        return False


def organizer_process(pid):
    try:
        # Only the executable, never the arguments or environment.
        with (Path("/proc") / str(pid) / "cmdline").open("rb") as stream:
            exe = stream.read(4096).split(b"\0", 1)[0].replace(b"\\", b"/")
        return exe.rsplit(b"/", 1)[-1].lower() == b"modorganizer.exe"
    except OSError:
        return False


def main_window(client):
    return bool(re.search(r"Mod Organizer 2: Revamped v\d+\.\d+\.\d+[\w.+-]*(?: \(.*\))?$",
                          client.get("title", "")))


def inspect(address, stable, pid):
    if not re.fullmatch(r"0x[\da-f]{1,16}", address) or not re.fullmatch(r"[\da-f]{1,16}", stable) or pid <= 0:
        return
    clients = json.loads(output("/usr/bin/hyprctl", "-j", "clients"))
    group = [c for c in clients if c["pid"] == pid and c["xwayland"] and c["mapped"]]
    target = next((c for c in group if c["address"] == address and c["stableId"] == stable), None)
    if not target or target.get("contentType") == "game":
        return
    cls = target.get("class", "")
    if cls == "gamescope":
        return
    mo2 = (bool(re.fullmatch(r"steam_app_\d+|steam_proton", cls))
           and any((main_window(c) or c.get("title") == "ModOrganizer") and c.get("class") == cls for c in group)
           and organizer_process(pid))
    if cls.startswith("steam_app_") and not mo2:
        return
    if target.get("fullscreen", 0) >= 2 and not (
            mo2 and main_window(target) and "+aetheris" in target["title"]):
        return
    if mo2 and main_window(target):
        output("/usr/bin/hyprctl", "eval", f'aetheris_mo2("{address}","{stable}",{pid},false)')
        return
    if len(group) < 2 or (not mo2 and not target["floating"]) or target["fullscreen"]:
        return
    title = target["title"]
    if not title or sum(c["title"] == title for c in group) != 1:
        return
    # Wine publishes the early restore prompt as NORMAL without
    # WM_TRANSIENT_FOR before the organizer's main window exists.
    if (mo2 and title == "Game settings restored" and any(
            c.get("title") == "ModOrganizer" and c.get("class") == cls for c in group)):
        output("/usr/bin/hyprctl", "eval", f'aetheris_mo2("{address}","{stable}",{pid},true)')
        return
    xids = re.findall(r"0x[\da-f]+", output("/usr/bin/xprop", "-root", "_NET_CLIENT_LIST"))
    for xid in reversed(xids[-128:]):
        try:
            props = output("/usr/bin/xprop", "-id", xid, "-notype", "_NET_WM_PID",
                           "WM_TRANSIENT_FOR", "_NET_WM_WINDOW_TYPE", "_NET_WM_NAME", "_NET_WM_STATE")
        except sp.CalledProcessError:
            continue  # Window closed while the event was queued.
        # Wine can present its own modal child as a NORMAL transient.
        if mo2 and "_NET_WM_STATE_MODAL" in props:
            props = props.replace("_NET_WM_WINDOW_TYPE_NORMAL", "_NET_WM_WINDOW_TYPE_DIALOG")
        if is_dialog(props, pid, title, xids):
            # Neither titles nor X11 properties enter the dispatcher expression.
            expr = (f'aetheris_mo2("{address}","{stable}",{pid},true)' if mo2
                    else f'aetheris_dialog("{address}","{stable}",{pid})')
            output("/usr/bin/hyprctl", "eval", expr)
            return


if __name__ == "__main__":
    try:
        inspect(sys.argv[1], sys.argv[2], int(sys.argv[3]))
    except (OSError, sp.SubprocessError, ValueError, KeyError, IndexError, TypeError):
        pass
