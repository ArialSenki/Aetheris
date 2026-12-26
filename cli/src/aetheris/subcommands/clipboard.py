import subprocess
from argparse import Namespace


class Command:
    args: Namespace

    def __init__(self, args: Namespace) -> None:
        self.args = args

    def run(self) -> None:
        try:
            subprocess.run(
                ["qs", "-c", "aetheris", "ipc", "call", "clipboard", "toggle", "true" if self.args.delete else "false"],
                check=True, timeout=4,
            )
        except (OSError, subprocess.SubprocessError) as error:
            raise SystemExit("No se pudo abrir el portapapeles de Aetheris.") from error
