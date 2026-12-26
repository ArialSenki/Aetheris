"""Revisión de una versión publicada en AUR y construcción sin privilegios."""
import hashlib
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess as sp
import tempfile
import unicodedata

NAME = re.compile(r"[a-z0-9@_+][a-z0-9@_.+-]{0,127}")
DEP = re.compile(NAME.pattern + r"(?:[<>=]{1,2}[A-Za-z0-9+.:_~@-]+)?")
CLEAN = dict(PATH='/usr/bin', HOME='/nonexistent', LANG='C.UTF-8', LC_ALL='C.UTF-8',
             GIT_CONFIG_NOSYSTEM='1', GIT_TERMINAL_PROMPT='0', GIT_ALLOW_PROTOCOL='https')


def check(ok, msg):
    if not ok:
        raise RuntimeError(msg)


def git(cwd, *args):
    r = sp.run(['/usr/bin/git', '-c', 'core.hooksPath=/dev/null', '-c', 'credential.helper=',
                '-c', 'http.followRedirects=false', *args], env=CLEAN, cwd=cwd,
               stdin=sp.DEVNULL, capture_output=True, timeout=50)
    check(not r.returncode, 'No se pudo leer la receta de AUR. Comprueba la red y vuelve a consultar.')
    return r.stdout


def fetch(base):
    check(NAME.fullmatch(base), 'Nombre de receta incorrecto.')
    with tempfile.TemporaryDirectory() as repo:
        git(repo, 'clone', '--no-checkout', '--depth=1', '--quiet', '--single-branch',
            'https://aur.archlinux.org/' + base + '.git', '.')
        rev = git(repo, 'rev-parse', '--verify', 'HEAD').decode().strip()
        files = {}
        remaining = 128 * 1024
        for line in git(repo, 'ls-tree', '-zl', 'HEAD').split(b'\0'):
            if not line:
                continue
            meta, name = line.decode().split('\t', 1)
            mode, kind, obj, size = meta.split()
            check(mode in ('100644', '100755') and kind == 'blob' and
                  re.fullmatch(r'[A-Za-z0-9_@.][A-Za-z0-9_@.+-]{0,149}', name)
                  and name not in ('.', '..', '.git') and len(files) < 64,
                  'La receta contiene archivos que requieren una revisión manual.')
            remaining -= int(size)
            check(remaining >= 0, 'Receta demasiado grande para revisarla aquí.')
            text = git(repo, 'cat-file', 'blob', obj).decode('utf-8')
            check(all(c in '\t\n' or unicodedata.category(c) not in ('Cc', 'Cf') for c in text),
                  'Receta con datos binarios o caracteres de control.')
            files[name] = (text, mode == '100755')
        return rev, files


def review(package, files):
    check({'PKGBUILD', '.SRCINFO'} <= files.keys(), 'Falta PKGBUILD o .SRCINFO.')
    metadata = {}
    for line in files['.SRCINFO'][0].splitlines():
        key, sep, value = line.strip().partition(' = ')
        if sep:
            metadata.setdefault(key, []).append(value)
    try:
        version = (metadata.get('epoch', [''])[0] + ':').lstrip(':')
        version += metadata['pkgver'][0] + '-' + metadata['pkgrel'][0]
        check(package['name'] in metadata['pkgname'] and metadata['pkgbase'] == [package['base']]
              and version == package['version'], 'La versión ha cambiado. Vuelve a consultar AUR.')
    except (KeyError, IndexError):
        raise RuntimeError('No se puede comprobar la versión de la receta.')
    deps = sorted({d for k in ('depends', 'makedepends', 'checkdepends')
                   for suffix in ('', '_x86_64') for d in metadata.get(k + suffix, [])})
    check(all(DEP.fullmatch(d) for d in deps), 'Dependencias no compatibles.')
    order = sorted(files, key=lambda x: (x != 'PKGBUILD', x))
    return deps, '\n\n'.join('━━ ' + k + ' ━━\n' + files[k][0] for k in order)


def missing(deps):
    if not deps:
        return []
    r = sp.run(['/usr/bin/pacman', '-T', '--', *deps], capture_output=True,
               env=CLEAN, timeout=15, text=True)
    lines = r.stdout.splitlines()
    check(r.returncode == 0 or (r.returncode == 127 and lines and set(lines) <= set(deps)),
          'No se pudieron comprobar las dependencias.')
    return lines


def prepare(work, files):
    for name, (content, executable) in files.items():
        dest = work / name
        dest.write_text(content)
        dest.chmod(0o755 if executable else 0o644)


def sandbox(work, online):
    # Ningún directorio del perfil, socket gráfico o agente de claves se comparte.
    cmd = ['/usr/bin/bwrap', '--unshare-all', '--die-with-parent', '--new-session',
           '--cap-drop', 'ALL', '--clearenv', '--setenv', 'PATH', '/usr/bin',
           '--setenv', 'HOME', '/tmp/home', '--setenv', 'LANG', 'C.UTF-8',
           '--setenv', 'MAKEFLAGS', '-j4', '--proc', '/proc', '--dev', '/dev',
           '--tmpfs', '/tmp', '--dir', '/tmp/home', '--dir', '/run']
    for src in ('/usr', '/etc/makepkg.conf', '/etc/makepkg.conf.d',
                '/etc/passwd',
                '/etc/group', '/etc/ssl/certs', '/etc/ca-certificates', '/etc/nsswitch.conf',
                '/etc/hosts', '/etc/resolv.conf', '/etc/ld.so.cache', '/etc/localtime',
                '/var/lib/pacman/local',):
        if Path(src).exists():
            cmd += ['--ro-bind', src, src]
    cmd += ['--ro-bind', str(Path(__file__).resolve().with_name('pacman-consulta.conf')), '/etc/pacman.conf']
    for name in ('bin', 'sbin', 'lib', 'lib64'):
        cmd += ['--symlink', 'usr/' + name, '/' + name]
    if online:
        cmd.append('--share-net')
    cmd += ['--bind', str(work), '/build', '--chdir', '/build', '--', '/usr/bin/makepkg',
            '--nocolor']
    return cmd + (['--verifysource'] if online else ['--holdver', '--cleanbuild', '--clean'])


def artifact(work, package, output):
    # No se pasa a Pacman una ruta que pueda elegir la receta.
    matches = []
    for path in work.glob('*.pkg.tar.*'):
        st = path.lstat()
        if (not stat.S_ISREG(st.st_mode) or st.st_nlink != 1
                or not re.fullmatch(r'[A-Za-z0-9@_.:+~-]+\.pkg\.tar\.(zst|xz|gz)', path.name)):
            continue
        r = sp.run(['/usr/bin/pacman', '-Qp', '--', path], capture_output=True, text=True,
                   env=CLEAN, timeout=30)
        if r.returncode or r.stdout.split() != [package['name'], package['version']]:
            continue
        matches.append(path)
    check(len(matches) == 1, 'El paquete generado no coincide con la versión revisada. Revisa la receta.')
    target = output / matches[0].name
    shutil.move(matches[0], target)
    target.chmod(0o600)
    return target


def digest(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()
