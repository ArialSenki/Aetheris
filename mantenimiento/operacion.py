"""Transacción de escritorio. Solo Pacman pasa por polkit."""
import codecs
import contextlib
import fcntl
import json
import os
from pathlib import Path
import re
import runpy
import secrets
import select
import shutil
import subprocess as sp
import sys
import tempfile
import time

os.umask(0o077)
S = Path(__file__).resolve().parent
recipe = runpy.run_path(str(S / 'receta.py'))
require = recipe['check']
D = Path.home() / '.local/state/aetheris-respaldo'
STATUS = D / 'operacion.json'
GUARD = D / 'operacion.lock'
ANSWER = D / 'respuesta.json'
DB = Path('/var/lib/pacman/local')
BLOCK = Path('/var/lib/pacman/db.lck')
ACTIVE = ('running', 'question')
MAX_LOG = 131072
PKEXEC = ['/usr/bin/pkexec', '--disable-internal-agent', '/usr/bin/pacman',
          '--color', 'never', '--noprogressbar']
YESNO = re.compile(r'\[(?:Y/n|y/N|S/n|s/N)\]\s*$', re.I)
CHOICE = re.compile(r'\((?:default|por omisión)=[^)\n]*\):\s*$')
C_ENV = dict(recipe['CLEAN'], LC_ALL='C', LANG='C', LANGUAGE='C')


def atomic(file, data):
    tmp = file.with_suffix('.nuevo')
    tmp.write_text(json.dumps(data, ensure_ascii=False))
    tmp.replace(file)


@contextlib.contextmanager
def sealed(package, signature):
    # Pacman lee el mismo contenido revisado aunque la ruta de origen cambie
    # durante el diálogo de Polkit. No instala ningún ayudante privilegiado.
    require(package.stat().st_size <= 1024**3, 'El paquete excede el límite de 1 GiB para la instalación gráfica.')
    with os.fdopen(os.memfd_create('Aetheris-' + package.name, os.MFD_ALLOW_SEALING | os.MFD_CLOEXEC), 'w+b') as out:
        with package.open('rb') as src:
            shutil.copyfileobj(src, out, length=1048576)
        out.flush()
        out.seek(0)
        fcntl.fcntl(out, fcntl.F_ADD_SEALS, fcntl.F_SEAL_WRITE | fcntl.F_SEAL_SEAL |
                    fcntl.F_SEAL_GROW | fcntl.F_SEAL_SHRINK)
        path = Path('/proc') / str(os.getpid()) / 'fd' / str(out.fileno())
        require(recipe['digest'](path) == signature, 'El paquete ha cambiado. Repite la consulta.')
        yield str(path)


def guard():
    file = GUARD.open('a')
    try:
        fcntl.flock(file, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        file.close()
        raise RuntimeError('Ya hay una actualización en curso.')
    return file


def read():
    if not STATUS.exists():
        return {}
    state = json.loads(STATUS.read_text())
    if state.get('status') in ACTIVE:
        try:
            with guard():
                state = json.loads(STATUS.read_text())
                if state.get('status') in ACTIVE:
                    state = dict(status='error', phase='Operación interrumpida. Comprueba Pacman y repite la búsqueda.')
        except RuntimeError:
            pass
    return state


def answer(arg):
    token, _, value = arg.partition(':')
    with (D / 'respuestas.lock').open('a') as mutex:
        fcntl.flock(mutex, fcntl.LOCK_EX)
        job = read()
        require(job.get('status') == 'question' and token == job['token'] and not ANSWER.exists()
                and value in ('yes', 'no'), 'Esa confirmación ya no está disponible.')
        atomic(ANSWER, dict(token=token, value=value))


def start(name):
    require(name == '' or recipe['NAME'].fullmatch(name), 'Paquete incorrecto.')
    require(not BLOCK.exists(), 'Pacman está ocupado.')
    require(os.getuid() != 0, 'Usa la cuenta del escritorio.')
    with guard() as fd:
        require(not (D / 'pendiente').exists(), 'Revisa primero la integración de Aetheris.')
        initial = dict(status='running', phase='Preparando la actualización…', name=name or 'Arch Linux')
        atomic(STATUS, initial)
        # Conserva la sesión gráfica de logind al cerrar Ajustes, sin depender de QML.
        sp.Popen(['/usr/bin/python', '-I', str(S / 'operacion.py'), str(fd.fileno()), name],
                 pass_fds=(fd.fileno(),), start_new_session=True, cwd='/',
                 stdin=sp.DEVNULL, stdout=sp.DEVNULL, stderr=sp.DEVNULL)


class Cancelled(Exception):
    pass


class Job:
    def __init__(self, name):
        self.name = name
        self.log = ''
        self.phase = ''
        self.last = 0
        self.changed = False

    def publish(self, phase, status='running', **extra):
        self.phase = phase
        self.last = time.monotonic()
        atomic(STATUS, dict(name=self.name or 'Arch Linux', phase=phase, status=status,
                            log=self.log, **extra))

    def append(self, text):
        self.log = (self.log + re.sub(r'[\x00-\x08\x0b-\x1f\x7f]', '', text.replace('\r', '\n')))[-MAX_LOG:]

    def ask(self, title, accept, detail, decline='Cancelar', alive=None, **extra):
        token = secrets.token_hex(16)
        ANSWER.unlink(missing_ok=True)
        self.publish(title, 'question', token=token, accept=accept, decline=decline, detail=detail, **extra)
        deadline = time.monotonic() + 1800
        while time.monotonic() < deadline:
            if alive and not alive():
                raise RuntimeError('Pacman se cerró antes de recibir la respuesta.')
            if ANSWER.exists():
                result = json.loads(ANSWER.read_text())
                ANSWER.unlink()
                if result['token'] == token:
                    return result['value'] == 'yes'
            time.sleep(.2)
        raise Cancelled('La confirmación ha caducado. Vuelve a buscar actualizaciones.')

    def pacman(self, args):
        self.publish('Autoriza Pacman en la ventana del sistema')
        env = {**C_ENV, 'LC_ALL': 'es_ES.UTF-8', 'LANG': 'es_ES.UTF-8', 'LANGUAGE': 'es'}
        # El agente gráfico de la sesión es el único que solicita la contraseña.
        with sp.Popen(PKEXEC + args, env=env, stdin=sp.PIPE, stdout=sp.PIPE,
                      stderr=sp.STDOUT, cwd='/') as p:
            code = self.interact(p)
        if code in (126, 127):
            raise RuntimeError('Autorización cancelada o denegada. Comprueba el agente gráfico de Polkit.')
        require(code == 0, 'Pacman no completó la operación. Revisa el registro y vuelve a buscar actualizaciones.')
        self.changed = True

    def interact(self, proc):
        decoder = codecs.getincrementaldecoder('utf-8')('replace')
        pending = ''
        confirmed = False
        rejected = False
        last_output = time.monotonic()
        try:
            while True:
                if not select.select([proc.stdout], [], [], 1)[0]:
                    if not confirmed and pending.rstrip().endswith(('?', ':', ']')) and time.monotonic() - last_output > 45:
                        raise RuntimeError('Pacman solicita una respuesta que Ajustes no reconoce. Revisa el registro.')
                    continue
                last_output = time.monotonic()
                chunk = os.read(proc.stdout.fileno(), 16384)
                if not chunk:
                    break
                data = decoder.decode(chunk)
                self.append(data)
                pending = (pending + data)[-4096:]
                question = YESNO.search(pending)
                choice = CHOICE.search(pending)
                if question or choice:
                    text = pending.strip().splitlines()[-1]
                    final = 'Proceed with installation?' in text or '¿Continuar con la instalación?' in text
                    title = 'Confirma la instalación' if final else 'Pacman necesita tu decisión'
                    ok = self.ask(title, 'Instalar' if final else 'Usar valor propuesto' if choice else 'Sí',
                                  'Revisa los paquetes y el tamaño de la operación antes de continuar.' if final
                                  else text.removeprefix(':: ').strip(), 'Cancelar' if choice or final else 'No',
                                  lambda: proc.poll() is None)
                    if choice and not ok:
                        raise Cancelled('Selección cancelada.')
                    if choice:
                        value = ''
                    else:
                        value = ('s' if question[0][1].lower() == 's' else 'y') if ok else 'n'
                    proc.stdin.write((value + '\n').encode())
                    proc.stdin.flush()
                    pending = ''
                    last_output = time.monotonic()
                    if final:
                        confirmed, rejected = ok, not ok
                    self.publish('Actualizando paquetes…' if confirmed else 'Comprobando paquetes…')
                elif time.monotonic() - self.last > .35 or self.phase.startswith('Autoriza'):
                    self.publish('Actualizando paquetes…' if confirmed else 'Comprobando paquetes…')
        finally:
            proc.stdin.close()
        code = proc.wait()
        if rejected and code:
            raise Cancelled('Instalación cancelada. Vuelve a buscar actualizaciones antes de continuar.')
        return code

    def backup(self, api):
        self.publish('Guardando y comprobando la copia de Aetheris…')
        with api['lock']():
            name = api['save']('sistema')
            api['verify_backup'](D / name)
        self.append('Copia de Aetheris · ' + name + '\n')

    def build(self, work, online):
        self.publish('Descargando y verificando fuentes…' if online else 'Compilando sin acceso a la red…')
        cmd = ['/usr/bin/systemd-run', '--user', '--wait', '--collect', '--pipe', '--quiet',
               '-p', 'RuntimeMaxSec=' + ('1200' if online else '5400'), '-p', 'NoNewPrivileges=yes',
               '-p', 'MemoryMax=8G', '-p', 'TasksMax=512', '-p', 'Nice=10', '-p', 'CPUQuota=400%',
               '-p', 'LimitFSIZE=4G', '--', *recipe['sandbox'](work, online)]
        env = {**recipe['CLEAN'], 'XDG_RUNTIME_DIR': '/run/user/' + str(os.getuid())}
        with sp.Popen(cmd, stdin=sp.DEVNULL, stdout=sp.PIPE, stderr=sp.STDOUT, env=env, cwd='/') as p:
            for chunk in iter(lambda: p.stdout.read1(8192), b''):
                self.append(chunk.decode('utf-8', 'replace'))
                if time.monotonic() - self.last > .5:
                    self.publish(self.phase)
            require(p.wait() == 0, 'Makepkg no pudo preparar el paquete. Revisa el registro.')

    def aur(self, api):
        cache = api['AUR_CACHE']
        data = json.loads(cache.read_text()) if cache.exists() else {}
        item = next((p for p in data.get('packages', []) if p['name'] == self.name), None)
        require(item and item.get('base') and item.get('version') and data['local'] == DB.stat().st_mtime_ns,
                'Vuelve a consultar las versiones de AUR.')
        self.publish('Comprobando primero los repositorios de Arch…')
        api['action']('consulta')
        require(not json.loads(api['CACHE'].read_text())['packages'], 'Actualiza primero los paquetes de Arch.')
        self.publish('Obteniendo la receta de ' + self.name + '…')
        rev, files = recipe['fetch'](item['base'])
        deps, source = recipe['review'](item, files)
        missing = recipe['missing'](deps)
        if missing:
            names = sorted({re.split('[<>=]', d)[0] for d in missing})
            existing = sp.run(['/usr/bin/pacman', '-Si', '--dbpath', api['H'] / '.cache/aetheris-actualizaciones', '--', *names], env=C_ENV,
                              capture_output=True, timeout=20)
            require(not existing.returncode, 'Dependencias que requieren revisión manual · ' + ', '.join(missing))
            if not self.ask('Faltan dependencias de Arch', 'Revisar con Pacman',
                            ', '.join(missing) + '. Se actualizará Arch y se añadirán estas dependencias. Después vuelve a consultar AUR. Revisa los archivos de la receta antes de continuar.', source=source):
                raise Cancelled('Instalación de dependencias cancelada.')
            self.backup(api)
            self.pacman(['-Syu', '--needed', '--', *names])
            return 'Dependencias procesadas. Vuelve a consultar AUR para continuar.'
        if not self.ask('Revisa la receta de ' + self.name, 'Compilar', item['change'] + ' · ' + rev[:12]
                        + '\nLa receta es código de la comunidad. Revisa todos los archivos antes de ejecutarla.'
                        + ' La descarga utiliza la red. Solo continúa si confías en el autor.', source=source):
            raise Cancelled('Compilación cancelada.')
        require(DB.stat().st_mtime_ns == data['local'], 'El sistema ha cambiado. Repite la consulta.')
        self.backup(api)
        with tempfile.TemporaryDirectory(dir=D, prefix='compilacion-') as name:
            folder = Path(name)
            work = folder / 'build'
            work.mkdir()
            recipe['prepare'](work, files)
            self.build(work, True)
            for filename, (content, executable) in files.items():
                path = work / filename
                require(not path.is_symlink() and path.is_file() and path.stat().st_size == len(content.encode())
                        and path.read_bytes() == content.encode(), 'La receta cambió al verificar las fuentes.')
            self.build(work, False)
            package = recipe['artifact'](work, item, folder)
            signature = recipe['digest'](package)
            if not self.ask('Paquete de AUR preparado', 'Revisar con Pacman', package.name +
                            '\nSHA-256 · ' + signature + '\nAl instalarlo, los scripts del paquete pueden ejecutarse como administrador.'):
                raise Cancelled('Instalación cancelada.')
            require(not BLOCK.exists() and DB.stat().st_mtime_ns == data['local'] and
                    not package.is_symlink(),
                    'El paquete o el sistema ha cambiado. Repite la consulta.')
            with sealed(package, signature) as fixed:
                self.pacman(['-U', '--', fixed])
        return self.name + ' actualizado. Vuelve a consultar AUR para ver el resto.'

    def execute(self, api):
        if self.name:
            return self.aur(api)
        cache = api['CACHE']
        data = json.loads(cache.read_text()) if cache.exists() else {}
        require(data.get('packages') and data.get('local') == DB.stat().st_mtime_ns,
                'Vuelve a consultar las actualizaciones de Arch.')
        self.backup(api)
        self.pacman(['-Syu'])
        return 'Actualización de Arch completada.'

    def run(self, api):
        try:
            message = self.execute(api)
            if self.changed:
                for key in ('CACHE', 'AUR_CACHE'):
                    api[key].unlink(missing_ok=True)
                try:
                    self.publish('Paquetes instalados. Comprobando la integración de Aetheris…')
                    sync = sp.run(['/usr/bin/systemctl', '--user', 'start', 'aetheris-conservar.service'],
                                  timeout=275, capture_output=True)
                    if sync.returncode or not (D / 'estado').read_text().startswith('Validado'):
                        message += ' Revisa la integración de Aetheris en Ajustes.'
                except (OSError, sp.TimeoutExpired):
                    message += ' Revisa la integración de Aetheris en Ajustes.'
            self.publish(message, 'done')
        except Cancelled as exc:
            self.publish(str(exc), 'cancelled')
        except (RuntimeError, OSError, sp.SubprocessError, ValueError, KeyError) as exc:
            self.publish(str(exc)[:600] or 'No se pudo completar la operación.', 'error')
        finally:
            ANSWER.unlink(missing_ok=True)


if __name__ == '__main__':
    with os.fdopen(int(sys.argv[1]), 'a') as inherited:
        require(os.getuid() != 0 and os.path.samefile(inherited.fileno(), GUARD), 'Sesión incorrecta.')
        fcntl.flock(inherited, fcntl.LOCK_EX | fcntl.LOCK_NB)
        Job(sys.argv[2]).run(runpy.run_path(str(S / 'gestion')))
