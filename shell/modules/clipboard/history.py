"""One user action per process. No clipboard payload in argv, files or diagnostics."""
import hashlib
import json
import re
import subprocess as sp
import sys


def run(cmd, data=b"", timeout=4):
    return sp.run(cmd, input=data, timeout=timeout, check=True, stdout=sp.PIPE, stderr=sp.DEVNULL).stdout


def unlocked():
    return json.loads(run(["hyprctl", "-j", "locked"], timeout=1)).get("locked") is False


def request(action, selected):
    if not unlocked():
        return {"locked": True}
    listing = sp.run(["cliphist", "list"], capture_output=True, timeout=4)
    if listing.returncode and b"please store something first" not in listing.stderr:
        listing.check_returncode()
    lines = listing.stdout.split(b"\n")
    items = []
    for line in lines:
        idx, sep, preview = line.partition(b"\t")
        if not sep or not re.fullmatch(rb"[0-9]{1,20}", idx):
            continue
        token = hashlib.sha256(line).hexdigest()
        if action == "list":
            label = preview.decode("utf-8", "replace")
            label = re.sub(r"[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]", " ", label)
            items.append(dict(key=token, text=label[:260], binary=label.startswith("[[ binary data ")))
        elif selected == token:
            if action == "delete":
                if not unlocked():
                    return {"locked": True}
                run(["cliphist", "delete"], line + b"\n")
                return request("list", "")
            if action == "copy":
                content = run(["cliphist", "decode"], line + b"\n")
                if not content or not unlocked():
                    return {"locked": True}
                run(["wl-copy"], content)
                return {"copied": True}
    if action != "list":
        return {"error": "La entrada cambió. Vuelve a abrir el historial."}
    return {"items": items} if unlocked() else {"locked": True}


if __name__ == "__main__":
    try:
        args = json.loads(sys.stdin.buffer.readline(256))
        result = request(args["action"], args.get("key", ""))
    except (OSError, sp.SubprocessError, KeyError, TypeError, ValueError, AttributeError):
        result = {"error": "No se pudo completar la operación. Vuelve a intentarlo."}
    print(json.dumps(result, separators=(",", ":")))
