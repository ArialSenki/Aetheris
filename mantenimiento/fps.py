"""Focus-based frame cap for Aetheris. No game input or title logging."""
import json
import os
from pathlib import Path
import re
import select
import signal
import socket
import stat
import subprocess
import time

HOME = Path.home()
CONFIG = HOME / ".config/aetheris/ventanas-extra.json"
CACHE = HOME / ".cache/aetheris/limites"
STATUS = CACHE / "estado.json"
HOOK = Path(__file__).with_name("proton_fps.py").absolute()
STEAM = HOME / ".local/share/Steam/steamapps/common"
APP = re.compile(r"[1-9][0-9]{0,9}")
EVENTS = {b"activewindowv2", b"closewindow", b"openwindow", b"movewindowv2", b"workspacev2",
          b"focusedmon", b"activespecial", b"configreloaded", b"fullscreen", b"monitorremoved"}


def preferences():
    try:
        cfg = json.loads(CONFIG.read_text())
        fps, delay = cfg.get("fps", 30), cfg.get("delay", 800)
        if type(fps) is int and 10 <= fps <= 120 and type(delay) is int and 0 <= delay <= 5000:
            return cfg.get("enabled") is True, fps, delay / 1000
    except (OSError, ValueError, AttributeError):
        pass
    return False, 30, .8


def integration(enabled):
    installed = skipped = 0
    for folder in STEAM.glob("Proton *"):
        if folder.is_symlink() or not (folder / "proton").is_file() or not (folder / "user_settings.sample.py").is_file():
            continue
        slot = folder / "user_settings.py"
        try:
            if slot.is_symlink() and slot.readlink() == HOOK:
                if not enabled:
                    slot.unlink()
                    continue
            elif slot.exists() or slot.is_symlink():
                skipped += 1
                continue
            elif enabled:
                slot.symlink_to(HOOK)
            else:
                continue
            installed += 1
        except OSError:
            skipped += 1
    return installed, skipped


def apply(app, limit):
    # Preserve the watched inode, including on rapid focus changes.
    if not APP.fullmatch(app):
        return
    try:
        fd = os.open(CACHE / (app + ".conf"), os.O_RDWR | os.O_NOFOLLOW | os.O_NONBLOCK)
        try:
            meta = os.fstat(fd)
            if not stat.S_ISREG(meta.st_mode) or meta.st_uid != os.getuid() or meta.st_nlink != 1:
                return
            data = f"no_display\nfps_limit={limit}\n".encode()
            if os.read(fd, 128) != data:
                os.pwrite(fd, data, 0)
                if meta.st_size != len(data):
                    os.ftruncate(fd, len(data))
        finally:
            os.close(fd)
    except FileNotFoundError:
        pass


def release():
    for path in CACHE.glob("*.conf"):
        apply(path.stem, 0)


def identify(pid):
    if type(pid) is not int or pid < 1:
        return None
    try:
        env = Path(f"/proc/{pid}/environ").read_bytes().split(b"\0")
        for entry in env:
            if entry.startswith(b"SteamAppId="):
                app = entry[11:].decode("ascii")
                if APP.fullmatch(app) and b"MANGOHUD=1" in env and os.fsencode(
                        "MANGOHUD_CONFIGFILE=" + str(CACHE / (app + ".conf"))) in env:
                    return app
    except (OSError, UnicodeError):
        pass
    return None


def classify(windows, lookup=identify):
    games, focused = set(), set()
    for w in windows:
        if not w.get("mapped") or w.get("class") in ("steam", "steamwebhelper"):
            continue
        if any(t in w.get("tags", []) for t in ("aetheris-mo2", "aetheris-mo2-dialog")):
            continue
        app = lookup(w.get("pid"))
        if app:
            games.add(app)
            if w.get("focusHistoryID") == 0 and not w.get("hidden") and not w.get("workspace", {}).get("name","").startswith("special:aetheris-min-"):
                focused.add(app)
    return games, focused


class Governor:
    def __init__(self):
        self.away = {}
        self.last = {}

    def update(self, now, games, focused, fps, delay):
        self.away = {k:self.away.get(k, now) for k in games - focused}
        limits = {k:fps if k in self.away and now >= self.away[k]+delay else 0 for k in games}
        for app in sorted(self.last.keys() | games, key=lambda a:limits.get(a, 0)):
            limit = limits.get(app, 0)
            if self.last.get(app) != limit:
                apply(app, limit)
        self.last = limits
        return min((v+delay for v in self.away.values() if v+delay > now), default=None)


def loop():
    CACHE.mkdir(mode=0o700, parents=True, exist_ok=True)
    release()
    sock = socket.socket(socket.AF_UNIX)
    sock.connect(os.environ["XDG_RUNTIME_DIR"] + "/hypr/" + os.environ["HYPRLAND_INSTANCE_SIGNATURE"] + "/.socket2.sock")
    state, old, scan, next_check, refresh = Governor(), None, 0, 0, 0
    config, deadline, partial, last_status = None, None, b"", None
    games, focused = set(), set()
    while True:
        now = time.monotonic()
        if now >= next_check:
            next_check = now + .6
            config = preferences()
            if config != old:
                old, scan, refresh = config, 0, 0
        enabled, fps, delay = config
        if now >= scan:
            installed, skipped = integration(enabled)
            scan = now + 30
        if now >= refresh:
            if enabled:
                try:
                    windows = json.loads(subprocess.check_output(["/usr/bin/hyprctl","-j","clients"],timeout=1))
                    games, focused = classify(windows)
                except (ValueError, subprocess.SubprocessError, OSError):
                    games, focused = set(), set()
            else:
                games, focused = set(), set()
            refresh = now + (5 if enabled else 30)
        deadline = state.update(now, games, focused, fps, delay)
        status = dict(installed=installed, skipped=skipped, games=len(games), limited=sum(v>0 for v in state.last.values()))
        if status != last_status:
            temp = STATUS.with_suffix(".tmp")
            temp.write_text(json.dumps(status)+"\n")
            temp.replace(STATUS)
            last_status = status
        wake = min(next_check, refresh, scan, deadline or next_check)
        if select.select([sock], [], [], max(0, wake-time.monotonic()))[0]:
            data = sock.recv(65536)
            if not data:
                break
            *lines, partial = (partial+data).split(b"\n")
            if enabled and any(line.partition(b">>")[0] in EVENTS for line in lines):
                refresh = min(refresh,time.monotonic()+.008)


if __name__ == "__main__":
    os.umask(0o077)
    def stop(*_):
        raise SystemExit
    signal.signal(signal.SIGTERM, stop)
    try:
        loop()
    finally:
        release()
        STATUS.unlink(missing_ok=True)
