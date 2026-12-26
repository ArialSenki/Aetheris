import json
import select
import sys
import os
import subprocess
import time
from pathlib import Path
from argparse import Namespace

from aetheris.utils.io import fatal
from aetheris.utils.paths import c_cache_dir


class Command:
    args: Namespace

    def __init__(self, args: Namespace) -> None:
        self.args = args

    @staticmethod
    def check_privileges() -> None:
        # PAM puede necesitar unix_chkpwd con su grupo efectivo al desbloquear.
        status = Path("/proc/self/status").read_text().splitlines()
        if not any(row.split() == ["NoNewPrivs:", "0"] for row in status):
            fatal("Inicio cancelado. Ejecuta Aetheris desde la sesión de Hyprland para conservar el acceso a PAM.")

    def check_unlocked(self) -> None:
        try:
            locked = json.loads(subprocess.check_output(["hyprctl", "-j", "locked"], timeout=4))
            if locked["locked"] is not False:
                fatal("No se detendrá el escritorio mientras la sesión esté bloqueada.")
            if self.instance_pids():
                state = subprocess.check_output(
                    ["qs", "-c", "aetheris", "ipc", "call", "lock", "isLocked"], text=True, timeout=4
                )
                if state.strip() != "false":
                    fatal("Desbloquea la sesión antes de detener Aetheris.")
        except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError):
            fatal("No se pudo confirmar que la sesión esté desbloqueada.")

    @staticmethod
    def check_restart_memory() -> None:
        # Only a voluntary hot restart may be postponed. A cold start and
        # watchdog recovery must remain available, including without NVIDIA.
        cards = Path("/proc/driver/nvidia/gpus")
        try:
            if not cards.is_dir():
                return
            active = [p for p in cards.iterdir() if
                      (Path("/sys/bus/pci/devices")/p.name/"power/runtime_status").read_text().strip() == "active"]
            if not active:
                return
            result = subprocess.check_output(
                ["/usr/bin/nvidia-smi", "-i", ",".join(p.name for p in active),
                 "--query-gpu=memory.free", "--format=csv,noheader,nounits"],
                timeout=2, text=True, stderr=subprocess.DEVNULL,
            )
            available = [int(value) for value in result.splitlines() if value.strip().isdigit()]
        except (OSError, subprocess.SubprocessError, ValueError):
            return
        # The dual-output configuration uses ~400 MiB once settled. Reserve
        # headroom for initial surfaces and concurrent game allocations.
        if available and min(available) < 512:
            fatal("Poca memoria gráfica libre. Se conserva la barra actual. Vuelve a intentarlo después de cerrar el juego.")

    def restart_shell(self) -> None:
        self.check_privileges()
        self.check_unlocked()
        pids = self.instance_pids()
        if pids:
            self.check_restart_memory()
        # A missing IPC socket does not mean the driver has released the old
        # process's EGL contexts yet. Follow the original processes by pidfd.
        poller = select.poll()
        descriptors = []
        try:
            for pid in pids:
                try:
                    fd = os.pidfd_open(pid)
                except OSError:
                    continue
                descriptors.append(fd)
                poller.register(fd, select.POLLIN)
            self.stop_instances()
            until = time.monotonic() + 2
            pending = set(descriptors)
            while pending and time.monotonic() < until:
                for fd, _ in poller.poll(max(1, int((until-time.monotonic()) * 1000))):
                    poller.unregister(fd)
                    pending.discard(fd)
        finally:
            for fd in descriptors:
                os.close(fd)
        self.start_shell()

    def run(self) -> None:
        if self.args.show:
            # Print the ipc
            self.print_ipc()
        elif self.args.log:
            # Print the log
            self.print_log()
        elif self.args.kill:
            # Kill the shell
            self.stop_instances()
        elif self.args.restart:
            self.restart_shell()
        elif self.args.message:
            # Send a message
            self.message(*self.args.message)
        else:
            # Start the shell
            self.start_shell()

    def shell(self, *args: str) -> str:
        return subprocess.check_output(["qs", "-c", "aetheris", *args], text=True)

    def start_shell(self) -> None:
        self.check_privileges()
        # No competir por la barra, los atajos o el bloqueo de la misma sesión.
        if not (Path.home()/".config/quickshell/aetheris/shell.qml").is_file():
            fatal("Falta el perfil local de Aetheris.")
        old = subprocess.run(["qs", "-c", "caelestia", "list", "-j"], capture_output=True, text=True, timeout=5)
        if old.returncode == 0 and not old.stdout.startswith("No running instances") and old.stdout.strip() != "[]":
            fatal("Caelestia sigue en ejecución. Cambia de escritorio al iniciar una nueva sesión.")
        args = ["qs", "-c", "aetheris", "-n"]
        if self.args.log_rules:
            args.extend(["--log-rules", self.args.log_rules])
        if self.args.daemon:
            args.append("-d")
            subprocess.run(args, check=True)
            prefix = os.environ.get("AETHERIS_SESSION")
            if prefix and os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
                watcher = Path(prefix)/"lib/mantenimiento/vigilar-shell"
                if watcher.is_file():
                    for row in self.list_instances():
                        if row["config_path"] == str(Path.home()/".config/quickshell/aetheris/shell.qml"):
                            subprocess.Popen([sys.executable, "-I", str(watcher), str(row["pid"]), row["id"]],
                                             start_new_session=True, stdin=subprocess.DEVNULL,
                                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        else:
            shell = subprocess.Popen(args, stdout=subprocess.PIPE, universal_newlines=True)

            # Ensure stdout is not None for the type checker
            if shell.stdout:
                for line in shell.stdout:
                    if self.filter_log(line):
                        print(line, end="")

    def list_instances(self) -> list[dict]:
        proc = subprocess.run(["qs", "-c", "aetheris", "list", "-j"], check=False, capture_output=True, text=True)
        if proc.returncode != 0:
            fatal(f"failed to list shell instances: {(proc.stderr or proc.stdout).strip()}")

        # `qs list` exits 0 and prints a plain text notice instead of JSON when
        # there are no instances, so only treat that exact case as empty
        out = proc.stdout.strip()
        if out.startswith("No running instances"):
            return []

        try:
            return json.loads(out)
        except json.JSONDecodeError:
            fatal(f"failed to parse shell instance list: {out}")

    def instance_pids(self) -> list[int]:
        return [instance["pid"] for instance in self.list_instances()]

    def wait_for_exit(self, timeout: float) -> bool:
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            if not self.list_instances():
                return True
            time.sleep(0.1)
        return False

    def stop_instances(self) -> None:
        self.check_unlocked()
        pids = self.instance_pids()
        if not pids:
            return

        # Without `--pid`, `qs kill` only kills one instance, so ask each one to
        # exit. A kill that fails is not fatal here: the force kill below is the
        # fallback for any instance that does not go away.
        for pid in pids:
            subprocess.run(["qs", "-c", "aetheris", "kill", "--pid", str(pid)], check=False, stdout=subprocess.DEVNULL)

        # Teardown is not instant, so wait for the instances to actually disappear
        if self.wait_for_exit(5):
            return

        fatal("La instancia no respondió. Se cancela el reinicio sin forzar su cierre.")

    def filter_log(self, line: str) -> bool:
        return f"Cannot open: file://{c_cache_dir}/imagecache/" not in line

    def print_ipc(self) -> None:
        print(self.shell("ipc", "show"), end="")

    def print_log(self) -> None:
        if self.args.log_rules:
            log = self.shell("log", "-r", self.args.log_rules)
        else:
            log = self.shell("log")
        # FIXME: remove when logging rules are added/warning is removed
        for line in log.splitlines():
            if self.filter_log(line):
                print(line)

    def message(self, *args: list[str]) -> None:
        print(self.shell("ipc", "call", *args), end="")
