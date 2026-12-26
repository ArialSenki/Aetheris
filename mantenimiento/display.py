"""Modos y distribución de monitores de Aetheris. Vista previa supervisada por sesión."""
import os, sys, json, time, subprocess as sp, re, fcntl, tempfile, math
from pathlib import Path
base=Path.home()/'.config/aetheris'
session=re.sub('[^a-zA-Z0-9_-]','',os.environ.get('HYPRLAND_INSTANCE_SIGNATURE','local'))
state=Path(os.environ['XDG_RUNTIME_DIR'])/f'aetheris-preview-{session}.json'
conf=base/'hypr-user.lua'
def run(*a):
    return sp.check_output(['hyprctl',*a],text=True,timeout=4).strip()
def screens():
    return [m for m in json.loads(run('-j','monitors','all')) if not m['disabled']]
def info(m):
    modes=list(dict.fromkeys(s[:-2] for s in m['availableModes'] if re.fullmatch(r'\d+x\d+@\d+(?:\.\d+)?Hz',s)))
    res=f"{m['width']}x{m['height']}"
    mode=min((s for s in modes if s.startswith(res+'@')),key=lambda s:abs(float(s.split('@')[1])-m['refreshRate']),default=f"{res}@{m['refreshRate']}")
    return dict(name=m['name'],desc=' '.join(s for s in [m.get('make'),m.get('model')] if s) or m['description'].strip(),modes=modes,mode=mode,scale=m['scale'],rotation=m['transform'],pos=f"{m['x']}x{m['y']}",vrr=int(m['vrr']),cap=m.get('hardwareDetails',{}).get('vrrCapable',False),mirror=m.get('mirrorOf') or 'none')
def size(m):
    w,h=map(int,m['mode'].split('@')[0].split('x'))
    if m['rotation']%2:w,h=h,w
    return round(w/m['scale']),round(h/m['scale'])
def coords(m):
    return tuple(map(int,m['pos'].split('x')))
def place(m,anchor,side,align):
    x,y=coords(anchor)
    w,h=size(m)
    aw,ah=size(anchor)
    if re.fullmatch(r'offset:-?\d{1,6}',align):
        d=int(align.split(':')[1])
        if side in ('left','right'):
            return (x-w if side=='left' else x+aw,y+d)
        if side in ('above','below'):
            return (x+d,y-h if side=='above' else y+ah)
    if align not in ('start','center','end'):raise ValueError('Alineación no válida.')
    delta={'start':0,'center':.5,'end':1}[align]
    if side in ('left','right'):
        return (x-w if side=='left' else x+aw,y+math.floor((ah-h)*delta+.5))
    if side in ('above','below'):
        return (x+math.floor((aw-w)*delta+.5),y-h if side=='above' else y+ah)
    raise ValueError('Posición no disponible')
def plan(monitors,old,new,anchor='',side='keep',align='start'):
    new=new.copy()
    if side!='keep':
        ref=next((m for m in monitors if m['name']==anchor and m['mirror']=='none' and m['name']!=new['name']),None)
        if not ref:raise ValueError('Selecciona otra pantalla de referencia.')
        if side=='mirror':
            if any(m['mirror']==new['name'] for m in monitors):raise ValueError('Esta pantalla ya es el origen de otra copia.')
            new['mirror']=anchor
        else:
            new['mirror']='none'
            new['pos']='%dx%d'%place(new,ref,side,align)
    if new['mirror']=='none':
        x,y=coords(new)
        w,h=size(new)
        peers=[m for m in monitors if m['name']!=new['name'] and m['mirror']=='none']
        touching=False
        for other in peers:
            ox,oy=coords(other)
            ow,oh=size(other)
            dx=min(x+w,ox+ow)-max(x,ox)
            dy=min(y+h,oy+oh)-max(y,oy)
            if dx>0 and dy>0:raise ValueError('Las pantallas se solapan. Elige otra posición.')
            if min(dx,dy)==0 and max(dx,dy)>0:touching=True
        if peers and not touching and (new['pos']!=old['pos'] or size(new)!=size(old)):
            raise ValueError('Las pantallas deben compartir un borde. Selecciona dónde colocar la pantalla.')
    # Detaching the centre of a row must not leave an unreachable output.
    if side!='keep' or size(new)!=size(old):
        visible=[m for m in monitors if m['name']!=new['name'] and m['mirror']=='none']
        if new['mirror']=='none':visible.append(new)
        if not visible:raise ValueError('Falta una pantalla independiente.')
        connected=[visible.pop()]
        for a in connected:
            x,y=coords(a)
            w,h=size(a)
            for b in visible.copy():
                u,v=coords(b)
                bw,bh=size(b)
                dx,dy=min(x+w,u+bw)-max(x,u),min(y+h,v+bh)-max(y,v)
                if min(dx,dy)==0 and max(dx,dy)>0:
                    connected.append(b)
                    visible.remove(b)
        if visible:raise ValueError('Une todas las pantallas por un borde para poder pasar el puntero.')
    return new

MARK=' -- Aetheris: monitor principal'
def primary_pref():
    if conf.exists():
        for line in conf.read_text().splitlines():
            if line.endswith(MARK):
                m=re.search(r'default_monitor = "([a-zA-Z0-9._-]+)"',line)
                if m:return m[1]
    return ''
def primary_rule(name):
    if name and not re.fullmatch('[a-zA-Z0-9._-]+',name):
        raise ValueError('Pantalla principal no válida.')
    return 'hl.config({ cursor = { default_monitor = "'+name+'" } })'
def x_primary():
    if not os.environ.get('DISPLAY') or not Path('/usr/bin/xrandr').exists():return None
    data=sp.check_output(['/usr/bin/xrandr','--query'],stderr=sp.DEVNULL,text=True,timeout=3)
    result=re.search(r'^([a-zA-Z0-9._-]+) connected primary ',data,re.M)
    return result[1] if result else ''
def set_x_primary(name):
    if name is None:return
    primary_rule(name)
    args=['--output',name,'--primary'] if name else ['--noprimary']
    sp.run(['/usr/bin/xrandr',*args],stderr=sp.DEVNULL,check=True,timeout=3)
    if x_primary()!=name:raise ValueError('XWayland no confirmó la pantalla principal.')
def primary_apply(name,xname):
    if run('eval',primary_rule(name))!='ok':raise ValueError('No se pudo elegir la pantalla principal.')
    set_x_primary(xname)
def rule(m):
    for k in ('name','mirror'):
        if not re.fullmatch('[a-zA-Z0-9._-]+',m[k]):raise ValueError('Conector desconocido')
    if not re.fullmatch(r'\d+x\d+@\d+(?:\.\d+)?',m['mode']) or not re.fullmatch(r'-?\d+x-?\d+',m['pos']):
        raise ValueError('Configuración no válida')
    mirror=', mirror = "'+m['mirror']+'"' if m['mirror']!='none' else ''
    return 'hl.monitor({ output = "%s", mode = "%s", position = "%s", scale = %g, transform = %d, vrr = %d%s })'%(m['name'],m['mode'],m['pos'],m['scale'],m['rotation'],m['vrr'],mirror)
def apply(m):
    if run('eval',rule(m))!='ok':raise ValueError('Hyprland rechazó este modo')
def restore(p):
    try:
        if p.get('modeChange',True) and any(m['name']==p['old']['name'] for m in screens()):
            apply(p['old'])
            time.sleep(.25)
            if not matches(p['old']):run('reload')
        if 'oldPrimary' in p:
            before=p['oldX']
            if before and not any(m['name']==before for m in screens()):before=''
            primary_apply(p['oldPrimary'],before)
    except Exception:run('reload')
    finally:state.unlink(missing_ok=True)
def matches(m):
    cur=next((info(x) for x in screens() if x['name']==m['name']),{})
    keys=['mode','rotation','scale','mirror']
    if m['mirror']=='none':keys.append('pos')
    return all(cur.get(k)==m[k] for k in keys)
def write(path,text):
    with tempfile.NamedTemporaryFile('w',dir=path.parent,delete=False) as t:
        t.write(text)
        t.flush()
        os.fsync(t.fileno())
    os.replace(t.name,path)
def watchdog():
    sp.Popen([sys.executable,__file__,'guard'],start_new_session=True,stdin=sp.DEVNULL,stdout=sp.DEVNULL,stderr=sp.DEVNULL)
def main(a):
    with state.with_suffix('.lock').open('w') as lock:
        fcntl.flock(lock,fcntl.LOCK_EX)
        return action(a)
def action(a):
    p=json.loads(state.read_text()) if state.exists() else None
    if p and p['until']<=time.monotonic():
        restore(p)
        p=None
    if a[0]=='guard':return {}
    if a[0]=='sync':
        pref=primary_pref()
        if pref and not p and x_primary() is not None:
            available=[m['name'] for m in screens() if (m.get('mirrorOf') or 'none')=='none']
            if available:set_x_primary(pref if pref in available else available[0])
        return {}
    if a[0]=='status':
        monitors=[info(m) for m in screens()]
        pref=p.get('primary',primary_pref()) if p else primary_pref()
        return dict(monitors=monitors,primary=pref,left=math.ceil(p['until']-time.monotonic()) if p else 0,testing=p['new']['name'] if p else '')
    if a[0]=='test':
        if p:raise ValueError('Ya hay una prueba activa')
        _,name,mode,scale,rot,vrr,*layout=a
        monitors=[info(m) for m in screens()]
        old=next((m for m in monitors if m['name']==name),None)
        if not old:raise ValueError('Pantalla desconectada')
        if mode not in old['modes'] or float(scale) not in [1,1.25,1.5,1.6,1.75,2,old['scale']] or int(rot) not in range(4) or vrr not in ['0','1'] or (int(vrr)!=old['vrr'] and not old['cap']):raise ValueError('Modo no disponible')
        if len(layout)>4:raise ValueError('Distribución no válida.')
        new=plan(monitors,old,dict(old,mode=mode,scale=float(scale),rotation=int(rot),vrr=int(vrr)),*layout[:3])
        current=primary_pref()
        primary=layout[3] if len(layout)==4 else current
        if new['mirror']!='none' and primary==name:primary=new['mirror']
        active=[m['name'] for m in monitors if m['name']!=name and m['mirror']=='none']
        if new['mirror']=='none':active.append(name)
        if primary and primary not in active and primary!=current:raise ValueError('Elige una pantalla principal activa.')
        primary_rule(primary)
        p=dict(old=old,new=new,modeChange=new!=old,primary=primary,until=time.monotonic()+20)
        if primary!=current:
            p.update(oldPrimary=current,oldX=x_primary())
        write(state,json.dumps(p))
        try:
            watchdog()
            if p['modeChange']:
                apply(new)
                time.sleep(.65)
            if 'oldPrimary' in p:
                primary_apply(primary,primary if p['oldX'] is not None else None)
            if not matches(new):raise ValueError('Modo incompatible. Se restauró la pantalla.')
        except Exception:
            restore(p)
            raise
        return dict(left=math.ceil(p['until']-time.monotonic()))
    if not p:raise ValueError('La prueba ha terminado')
    if a[0]=='save':
        m=p['new']
        if not matches(m):
            restore(p)
            raise ValueError('La pantalla cambió durante la prueba')
        lines=conf.read_text().splitlines() if conf.exists() else []
        if p.get('modeChange',True):
            prefix='hl.monitor({ output = "'+m['name']+'",'
            lines=[l for l in lines if not l.startswith(prefix)]+[rule(m)]
        if 'oldPrimary' in p:
            name=p['primary']
            if (name and not any(x['name']==name and (x.get('mirrorOf') or 'none')=='none' for x in screens())) or (p['oldX'] is not None and x_primary()!=name):
                restore(p)
                raise ValueError('La pantalla principal cambió durante la prueba.')
            lines=[l for l in lines if not l.endswith(MARK)]
            if name:lines.append(primary_rule(name)+MARK)
        text='\n'.join(lines)+'\n'
        sp.run(['/usr/bin/luac','-p','-'],input=text,check=True,text=True,timeout=4)
        write(conf,text)
        state.unlink()
        return dict(message='Cambios guardados')
    if a[0]!='undo':raise ValueError('Acción desconocida')
    restore(p)
    return dict(message='Configuración anterior restaurada')
if __name__=='__main__':
    if sys.argv[1]=='guard':time.sleep(20.1)
    try: print(json.dumps(main(sys.argv[1:])))
    except Exception as e: print(json.dumps(dict(error=str(e) or 'Pantalla desconectada')))
