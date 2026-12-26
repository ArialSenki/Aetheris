"""Consulta manual de metadatos de AUR. No descarga recetas ni instala paquetes."""
from urllib.parse import urlencode
from http.client import HTTPSConnection
import json
import re
import subprocess as sp
import time

NAME = re.compile(r"[a-z0-9@_+][a-z0-9@_.+-]{0,127}")
VERSION = re.compile(r"[a-zA-Z0-9+.:_~@][a-zA-Z0-9+.:_~@-]{0,159}")


def candidates():
    result = sp.run(["/usr/bin/pacman", "-Qm"], capture_output=True, text=True, timeout=8)
    if result.returncode and (result.returncode != 1 or result.stderr.strip()):
        raise RuntimeError("No se pudieron leer los paquetes externos.")
    return {name: ver for line in result.stdout.splitlines() if len(parts := line.split()) == 2
            for name, ver in [parts] if NAME.fullmatch(name) and VERSION.fullmatch(ver)
            and not name.startswith(("aetheris", "caelestia"))}


def fetch(names):
    conn = HTTPSConnection("aur.archlinux.org", timeout=10)
    try:
        conn.request("GET", "/rpc/v5/info?" + urlencode({"arg[]": names}, doseq=True),
                     headers={"User-Agent": "Aetheris/1.0"})
        resp = conn.getresponse()
        if resp.status != 200:
            raise ValueError()
        data = resp.read(1048577)
        if len(data) > 1048576:
            raise ValueError()
        payload = json.loads(data)
        if payload["type"] != "multiinfo" or not isinstance(payload["results"], list):
            raise ValueError()
        return payload["results"]
    finally:
        conn.close()


def query(local, request=fetch):
    deadline = time.monotonic() + 35
    versions = {}
    names = sorted(local)
    for i in range(0, len(names), 25):
        if time.monotonic() > deadline:
            raise TimeoutError()
        group = names[i:i+25]
        for record in request(group):
            name, version = record['Name'], record['Version']
            if name in group and VERSION.fullmatch(version):
                base = record.get("PackageBase", name)
                if NAME.fullmatch(base):
                    versions[name] = version, base
    found = []
    for name, (version, base) in sorted(versions.items()):
        cmp = sp.check_output(["/usr/bin/vercmp", version, local[name]], text=True, timeout=3)
        if int(cmp) > 0:
            found.append(dict(name=name, base=base, version=version, change=local[name] + " → " + version))
    return dict(packages=found, missing=len(local)-len(versions), total=len(local))
