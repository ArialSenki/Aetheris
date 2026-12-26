"""Migración inicial de preferencias dentro de un directorio vacío."""
from pathlib import Path
import shutil, os, subprocess as sp
WINDOW_SETUP="""
-- Aetheris: ajustes de ventanas y selector de aplicaciones
local aetherisPrefix = os.getenv("AETHERIS_SESSION")
if aetherisPrefix then
    local config = aetherisPrefix .. "/lib/mantenimiento/ventanas.lua"
    local file = io.open(config, "r")
    if file then
        file:close()
        dofile(config)
    end
end
"""

def migrate(h,prefix,settings,state):
    old=h/'.config/caelestia'
    for name in ['shell.json','hypr-vars.lua','hypr-user.lua']:
        shutil.copy2(old/name,settings/name)
    for f in old.glob('monitors/*/shell.json'):
        out=settings/f.relative_to(old)
        out.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(f,out)
    if (old/'cli.json').exists():
        raise RuntimeError('Revisar cli.json antes de migrar las integraciones de aplicaciones.')
    hypr=settings/'hypr'
    shutil.copytree(h/'.config/hypr',hypr,symlinks=True)
    for f in hypr.rglob('*'):
        if f.is_symlink():raise RuntimeError('Enlace externo en el perfil de Hyprland.')
    for f in hypr.rglob('*.lua'):
        data=f.read_text().replace('/.config/hypr','/.config/aetheris/hypr').replace('/.config/caelestia','/.config/aetheris')
        data=data.replace('"caelestia ','"'+str(prefix/'bin/aetheris')+' ').replace('|| caelestia ','|| '+str(prefix/'bin/aetheris')+' ')
        if f==hypr/'hyprland/execs.lua':
            start=f'hl.exec_cmd("{prefix}/bin/aetheris shell -d")'
            if data.count(start)!=1:raise RuntimeError('No se encontró un único arranque de Aetheris')
            data=data.replace(start,start+f'\n    hl.exec_cmd("{prefix}/bin/servicios")')
        if f==hypr/'hyprland.lua':
            data=data.replace('package.path = package.path .. ";" .. home', 'package.path = hypr .. "/?.lua;" .. hypr .. "/?/init.lua;" .. home')
            data=data.replace('"/.config/aetheris/?.lua"', '"/.config/aetheris/?.lua;" .. package.path')
            data += WINDOW_SETUP
        f.write_text(data)
        sp.run(['/usr/bin/luac','-p',f],check=True)
    sp.run(['/usr/bin/luac','-p',settings/'hypr-user.lua'],check=True)
    sp.run(['/usr/bin/luac','-p',settings/'hypr-vars.lua'],check=True)
    prev=h/'.local/state/caelestia'
    for name in ['scheme.json','sequences.txt']:
        if (prev/name).is_file():shutil.copy2(prev/name,state/name)
    w=state/'wallpaper'
    w.mkdir()
    original=prev/'wallpaper/current'
    target=prefix/'share/aetheris/shell/assets/wallpaper.webp'
    if original.is_file() and not original.resolve().is_relative_to('/etc/xdg/quickshell/caelestia'):
        target=original.resolve()
    (w/'current').symlink_to(target)
    (w/'path.txt').write_text(str(target))
    if (prev/'wallpaper/thumbnail.jpg').is_file():shutil.copy2(prev/'wallpaper/thumbnail.jpg',w/'thumbnail.jpg')
