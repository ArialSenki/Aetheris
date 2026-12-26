"""Versiones locales de Aetheris, independientes de los paquetes del sistema."""
import os
import subprocess
from pathlib import Path
from importlib.metadata import PackageNotFoundError, version


def print_version() -> None:
    try:
        cli = version("aetheris")
    except PackageNotFoundError:
        cli = "1.0.0 (fuentes)"
    print(f"aetheris-cli {cli}")
    lib = os.getenv("AETHERIS_LIB_DIR") or os.getenv("CAELESTIA_LIB_DIR")
    if lib and (Path(lib) / "version").is_file():
        subprocess.run([Path(lib) / "version", "-s"], check=True)
