"""Guardar las preferencias y aplicar solo las reglas de ventana de Aetheris."""
import fcntl
import json
import os
from pathlib import Path
import re
import subprocess as sp
import sys
import tempfile

folder = Path.home()/'.config/aetheris'
path = folder/'ventanas.conf'
default = '0 0 0 1'


def read():
    value = path.read_text().strip() if path.exists() else default
    return value if re.fullmatch(r'[012] [01] [01] [01](?: [01]){0,11}',value) else default


def apply(value):
    # No external text, paths or window titles enter the Lua expression.
    if not re.fullmatch(r'[012] [01] [01] [01](?: [01]){0,11}',value):
        raise ValueError()
    expression = 'assert(aetheris_windows, "Aetheris"); aetheris_windows("' + value + '")'
    if sp.check_output(['/usr/bin/hyprctl','eval',expression], text=True, timeout=4).strip() != 'ok':
        raise RuntimeError()


def change(args):
    with (folder/'ventanas.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        old = read()
        if args == ['status']:
            return old
        if (len(args) != 2 or args[0] not in ('0','1','2','3','4','5','6','7','8','9','10','11','12','13','14') or
                args[1] not in (('0','1','2') if args[0]=='0' else ('0','1'))):
            raise ValueError()
        values = old.split()
        while len(values)<=int(args[0]):
            values.append('1' if len(values) not in (11,12) else '0')
        values[int(args[0])] = args[1]
        new = ' '.join(values)
        if int(args[0]) == 0:
            # El foco al pasar el ratón solo viene activado en el modo original.
            new = values[0] + {'0':' 0 0 ', '1':' 0 1 ', '2':' 1 0 '}[values[0]] + ' '.join(values[3:])
        with tempfile.TemporaryDirectory(dir=folder) as td:
            out = Path(td)/'settings'
            out.write_text(new+'\n')
            try:
                apply(new)
                os.replace(out,path)
            except Exception:
                try: apply(old)
                except Exception: pass
                raise
        return new


if __name__ == '__main__':
    os.umask(0o077)
    try:
        print(json.dumps({'settings':change(sys.argv[1:])}))
    except Exception:
        print(json.dumps({'settings': read(), 'error': 'No se pudo aplicar. Se conserva la configuración anterior.'}))
