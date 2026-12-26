import fcntl
import json
import os
import re
import select
import signal
import shutil
import subprocess
import time
from argparse import Namespace
from contextlib import contextmanager, suppress
from datetime import datetime
from pathlib import Path

from aetheris.utils import hypr
from aetheris.utils.notify import close_notification, notify
from aetheris.utils.paths import atomic_dump, get_config, recording_notif_path, recording_path, recordings_dir

RECORDER = "gpu-screen-recorder"
STATE = recording_path.with_name("session.json")


def start_tick(pid: int) -> int:
    # Field 22, after the parenthesised process name (which can contain spaces).
    return int(Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[19])


def identity(pid: int, tick: int) -> bool:
    try:
        proc = Path("/proc") / str(pid)
        if pid <= 1 or proc.stat().st_uid != os.getuid() or start_tick(pid) != tick:
            return False
        argv = (proc / "cmdline").read_bytes().rstrip(b"\0").split(b"\0")
        target = os.readlink(proc / "exe").removesuffix(" (deleted)")
        return Path(target).name == RECORDER and argv[-2:] == [b"-o", os.fsencode(recording_path)]
    except (OSError, ValueError, IndexError):
        return False


@contextmanager
def session():
    # Keep the kernel process reference open through signal delivery. PID reuse
    # or a second unrelated recorder must never turn Stop into a broad kill.
    fd = None
    state = None
    try:
        try:
            row = json.loads(STATE.read_text())
            pid, tick = row["pid"], row["tick"]
            if isinstance(pid, int) and pid > 1:
                fd = os.pidfd_open(pid)
                if identity(pid, tick):
                    state = row
        except (OSError, KeyError, TypeError, ValueError, OverflowError):
            pass
        yield state, fd
    finally:
        if fd is not None:
            os.close(fd)


def status(state: dict | None) -> dict:
    if not state:
        return {"running": False}
    paused = state.get("paused")
    try:
        elapsed = int((paused or time.monotonic()) - state["start"] - state.get("breaks", 0))
    except (TypeError, ValueError, OverflowError, KeyError):
        elapsed = 0  # Corrupt timing data must not prevent a user from stopping capture.
    return {"running": True, "paused": bool(paused), "elapsed": max(0, elapsed),
            "source": state.get("source", ""), "sound": bool(state.get("sound"))}


def unlocked() -> bool:
    try:
        lock = hypr.message("locked")
    except (OSError, ValueError):
        return False
    return isinstance(lock, dict) and lock.get("locked") is False


# Handles the "Grabación guardada" notification actions in a tiny detached shell
# process, so `aetheris record` can exit as soon as the recording is saved.
_STOPPED_NOTIF_HANDLER = r"""
path=$1
uri=$2
directory=$3

action=$(notify-send -a Aetheris \
    --action=watch=Reproducir \
    "--action=open=Mostrar en carpeta" \
    "--action=delete=Mover a la papelera" \
    "Grabación guardada" \
    "$path") || exit 0

case "$action" in
    watch)
        if command -v mpv >/dev/null; then
            exec mpv -- "$path"
        elif command -v ffplay >/dev/null; then
            exec ffplay -autoexit -loglevel error "$path"
        fi
        exec xdg-open "$path"
        ;;
    open)
        if ! dbus-send --session \
            --dest=org.freedesktop.FileManager1 \
            --type=method_call \
            /org/freedesktop/FileManager1 \
            org.freedesktop.FileManager1.ShowItems \
            "array:string:$uri" \
            "string:"; then
            exec xdg-open "$directory"
        fi
        ;;
    delete)
        if ! gio trash -- "$path"; then
            notify-send -a Aetheris "No se pudo mover la grabación a la papelera" "$path"
        fi
        ;;
esac
"""


class Command:
    args: Namespace

    def __init__(self, args: Namespace) -> None:
        self.args = args

    def run(self) -> None:
        if self.args.status:
            with session() as (current, _):
                print(json.dumps(status(current)))
            return
        try:
            recording_path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
            with STATE.with_suffix(".lock").open("a") as lock:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                with session() as (current, fd):
                    if self.args.pause:
                        if current:
                            if current.get("paused") and not unlocked():
                                raise ValueError("Desbloquea la sesión para continuar.")
                            signal.pidfd_send_signal(fd, signal.SIGUSR2)
                            now = time.monotonic()
                            if current.get("paused"):
                                current["breaks"] += now - current.pop("paused")
                            else:
                                current["paused"] = now
                            atomic_dump(STATE, current)
                    elif current:
                        if not self.args.start:
                            self.stop(fd)
                    elif not self.args.stop:
                        self.start()
        except BlockingIOError:
            raise SystemExit("Otra operación de grabación sigue en curso.") from None
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            message = str(error) if isinstance(error, ValueError) else "Revisa el grabador y la carpeta de vídeos."
            with suppress(OSError, subprocess.SubprocessError):
                notify("No se pudo completar la grabación", message)
            raise SystemExit(message) from None

    def intersects(self, a: tuple[int, int, int, int], b: tuple[int, int, int, int]) -> bool:
        return a[0] < b[0] + b[2] and a[0] + a[2] > b[0] and a[1] < b[1] + b[3] and a[1] + a[3] > b[1]

    def start(self) -> None:
        args = ["-w"]

        if not unlocked():
            raise ValueError("Desbloquea la sesión antes de grabar.")
        if recording_path.exists() or recording_path.is_symlink():
            raise ValueError(f"Hay una grabación pendiente en {recording_path}. Consérvala antes de iniciar otra.")
        region = ""
        if self.args.region is not None:
            if self.args.region == "slurp":
                picker = subprocess.run(
                    ["slurp", "-f", "%wx%h+%x+%y"],
                    text=True,
                    stdin=subprocess.DEVNULL,
                    stdout=subprocess.PIPE,
                )
                if picker.returncode or not picker.stdout.strip():
                    return
                region = picker.stdout.strip()
            else:
                region = self.args.region.strip()
                if not region:
                    raise ValueError("La zona de grabación está vacía.")
        monitors = [m for m in hypr.message("monitors") if not m.get("disabled") and m.get("dpmsStatus", True)]
        if region:
            match = re.fullmatch(r"(\d+)x(\d+)\+(-?\d+)\+(-?\d+)", region)
            if not match:
                raise ValueError("La zona de grabación no es válida.")
            width, height, x, y = map(int, match.groups())
            if width < 2 or height < 2:
                raise ValueError("La zona es demasiado pequeña.")
            rates = []
            for monitor in monitors:
                w, h = monitor["width"], monitor["height"]
                if monitor.get("transform", 0) % 2:
                    w, h = h, w
                scale = monitor.get("scale", 1) or 1
                rect = monitor["x"], monitor["y"], round(w / scale), round(h / scale)
                if self.intersects(rect, (x, y, width, height)):
                    rates.append(round(monitor["refreshRate"]))
            if not rates:
                raise ValueError("La zona queda fuera de las pantallas activas.")
            source = "Región"
            args += ["region", "-region", region, "-f", str(max(1, max(rates)))]
        else:
            name = self.args.monitor
            monitor = next((m for m in monitors if (m["name"] == name if name is not None else m["focused"])), None)
            if not monitor:
                raise ValueError("La pantalla seleccionada ya no está disponible.")
            source = monitor["name"]
            args += [source, "-f", str(max(1, round(monitor["refreshRate"])))]

        if self.args.sound:
            args += ["-a", "default_output"]

        config = get_config()
        options = config.get("record") if isinstance(config, dict) else None
        extra = options.get("extraArgs", []) if isinstance(options, dict) else []
        if not isinstance(extra, list) or not all(isinstance(v, str) for v in extra) or any(flag in extra for flag in ("-o", "-w", "-region")):
            raise ValueError("Revisa los argumentos adicionales del grabador.")
        args += extra
        if not unlocked():
            raise ValueError("Se canceló la grabación al bloquear la sesión.")
        # The recorder outlives this command, so it must not inherit our stdio
        proc = subprocess.Popen(
            [RECORDER, *args, "-o", str(recording_path)],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )

        try:
            state = {"pid": proc.pid, "tick": start_tick(proc.pid), "start": time.monotonic(), "breaks": 0,
                     "sound": self.args.sound, "source": source}
            if not identity(proc.pid, state["tick"]):
                raise ValueError("No se pudo identificar al grabador.")
            atomic_dump(STATE, state)
        except BaseException:
            if proc.poll() is None:
                proc.terminate()
            raise
        try:
            proc.wait(0.65)
        except subprocess.TimeoutExpired:
            if not unlocked():
                with session() as (current, fd):
                    if current:
                        self.stop(fd)
                return
            with suppress(OSError, subprocess.SubprocessError):
                recording_notif_path.write_text(notify("-p", "Grabación iniciada", source))
        else:
            STATE.unlink(missing_ok=True)
            if recording_path.is_file() and not recording_path.stat().st_size:
                recording_path.unlink()
            raise ValueError("El grabador se cerró antes de comenzar.")

    def stop(self, fd: int) -> None:
        signal.pidfd_send_signal(fd, signal.SIGTERM)
        done = select.poll()
        done.register(fd, select.POLLIN)
        if not done.poll(15000):
            raise ValueError("El grabador sigue guardando el vídeo. Espera unos segundos.")
        STATE.unlink(missing_ok=True)
        recordings_dir.mkdir(exist_ok=True, parents=True)
        stamp = datetime.now().strftime("%Y%m%d_%H-%M-%S")
        new_path = recordings_dir / f"recording_{stamp}.mp4"
        if new_path.exists():
            new_path = recordings_dir / f"recording_{stamp}_{time.time_ns()}.mp4"
        shutil.move(recording_path, new_path)

        # Close start notification
        try:
            close_notification(recording_notif_path.read_text())
        except (OSError, subprocess.SubprocessError):
            pass

        if self.args.clipboard:
            file_uri = Path(new_path).resolve().as_uri() + "\n"
            subprocess.run(["wl-copy", "--type", "text/uri-list"], input=file_uri.encode())

        recording = new_path.resolve()

        # The action notification's lifetime is the user's interaction with it,
        # not this command's, so hand it off to a detached lightweight handler
        subprocess.Popen(
            [
                "sh",
                "-c",
                _STOPPED_NOTIF_HANDLER,
                "sh",
                str(recording),
                recording.as_uri(),
                str(recording.parent),
            ],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
            cwd="/",
        )
