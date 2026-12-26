"""Publish only the gaps between accessible controls in a window's top row.

Run outside the compositor. Never fetch labels, text or pixels. Unsupported
clients keep their own title handling and the common Aetheris grip.
"""
import os
from pathlib import Path
import re
import sys
import gi

gi.require_version("Atspi", "2.0")
from gi.repository import Atspi as A, Gio, GLib

BARS = {A.Role.MENU_BAR, A.Role.TITLE_BAR, A.Role.TOOL_BAR}
ROOTS = {A.Role.WINDOW, A.Role.FRAME, A.Role.DIALOG}
CONTAINERS = ROOTS | {A.Role.PANEL, A.Role.FILLER, A.Role.ROOT_PANE, A.Role.LAYERED_PANE, A.Role.GROUPING}
WATCH = ("object:children-changed", "object:state-changed:showing", "object:bounds-changed")


def free_parts(box, controls, width):
    x, y, w, h = box
    if not (0 <= y <= 10 and 15 <= h <= 72 and w >= width*.55 and 0 <= x < width):
        return []
    top, bottom = max(1, y+1), min(72, y+h-1)
    left, right = max(6, x+2), min(width-6, x+w-2)
    if top >= bottom:
        return []
    out = []
    for cx, cy, cw, ch in sorted(controls):
        if cw <= 0 or ch <= 0:
            return []
        if cy >= bottom or cy+ch <= top or cx+cw <= left:
            continue
        end = min(right, cx-4)
        if end-left >= 22:
            out.append((left, top, end, bottom))
        left = max(left, cx+cw+4)
    if right-left >= 22:
        out.append((left, top, right, bottom))
    return out


def bounds(item):
    r = item.get_extents(A.CoordType.WINDOW)
    return r.x, r.y, r.width, r.height


def children(item, limit):
    count = item.get_child_count()
    if not 0 <= count <= limit:
        raise ValueError("unbounded child list")
    for i in range(count):
        obj = item.get_child_at_index(i)
        if obj is None:
            raise ValueError("missing child")
        if obj.get_state_set().contains(A.StateType.SHOWING):
            yield obj


# Only positional metadata crosses the session boundary. The impossible
# rectangle marks a client-side titlebar so Lua suppresses both overlays.
DECORATED = (0, 0, 0, 0)
HEADERS = {A.Role.PANEL, A.Role.GROUPING, A.Role.TITLE_BAR, A.Role.FILLER}
BUTTONS = {A.Role.PUSH_BUTTON, A.Role.TOGGLE_BUTTON}


def header_controls(item, box, inset):
    """Recognise button groups in GTK and title bars without reading names."""
    x,y,w,h = box
    queue = [(item,0)]
    budget = 32
    while queue and budget > 0:
        parent, depth = queue.pop(0)
        kids = list(children(parent,min(24,budget)))
        budget -= max(1,len(kids))
        buttons = []
        for obj in kids:
            role = obj.get_role()
            if role in HEADERS and depth < 5:
                queue.append((obj,depth+1))
            elif role in BUTTONS:
                bx,by,bw,bh = bounds(obj)
                if (16<=bw<=64 and 14<=bh<=h+2 and by>=y-1 and by+bh<=y+h+1
                        and x-1<=bx and bx+bw<=x+w+1):
                    buttons.append((bx,bw))
        if not buttons:
            continue
        buttons.sort()
        left = buttons[0][0]-x
        right = x+w-sum(buttons[-1])
        # Navigation arrows on the left are common. Only accept that side
        # inside an explicit group of title controls.
        if right>22 and (left>22 or parent.get_role()!=A.Role.GROUPING):
            continue
        if 2 <= len(buttons) <= 4 and all(0<=b[0]-sum(a)<=16 for a,b in zip(buttons,buttons[1:])):
            return True
        # A non-resizable GTK window can have only the native close key.
        if len(buttons)==1 and (parent.get_role()==A.Role.GROUPING or
                (inset and depth>0 and parent.get_role()==A.Role.FILLER)):
            return True
    return False


def top_row(win, width):
    todo = [(win, 0)]
    budget = 56
    while todo and budget:
        item, depth = todo.pop(0)
        budget -= 1
        role = item.get_role()
        if role not in BARS and role not in CONTAINERS:
            continue
        box = bounds(item)
        x,y,w,h = box
        if role in HEADERS and 0<=y<=36 and 18<=h<=72 and w>=width*.8 and 0<=x<40:
            if header_controls(item, box, x>0 and y>0):
                return [DECORATED]
        if y > 10 or y+h < 15:
            continue
        if role in BARS:
            blocks = [bounds(child) for child in children(item, 65)]
            if blocks or role == A.Role.TITLE_BAR:
                return free_parts(box, blocks, width)
        elif depth < 5:
            for child in children(item, min(32,budget)):
                todo.append((child,depth+1))
    return []


def requested(path, organizers=None, scales=None):
    data = {}
    for line in path.read_text().splitlines()[:96]:
        organizer = organizers is not None and re.search(r" mo2(?: ([1-4][0-9]{3}))?$", line)
        if organizer:
            line = line[:organizer.start()]
        if not re.fullmatch(r"[a-fA-F0-9]{1,16} [0-9]{1,10} [0-9]{1,5} [0-9]{1,5}", line):
            continue
        ident, pid, width, height = line.split()
        key = int(pid), int(width), int(height)
        if organizer and scales is not None:
            scales[key] = int(organizer.group(1) or "1000")
        (organizers if organizer else data).setdefault(key, []).append(ident)
    return data


def matching_rows(requests, pid, candidates):
    group = {}
    for win in candidates:
        _, _, w, h = bounds(win)
        group.setdefault((pid,w,h), []).append(win)
    own = {k:v for k,v in requests.items() if k[0]==pid}
    for key, ids in own.items():
        matches = group.get(key, [])
        if len(matches)==len(ids):
            # Two Thunar windows often have the same size and process. Never
            # guess their order. Only use geometry that agrees for every one.
            rects = top_row(matches[0], key[1])
            if any(top_row(w,key[1])!=rects for w in matches[1:]):
                continue
        elif len(candidates)==1 and len(own)==1 and len(ids)==1:
            # GTK may include the outer shadow. Never publish shifted hitboxes.
            _,_,ow,oh = bounds(candidates[0])
            if not (0<=ow-key[1]<=80 and 0<=oh-key[2]<=80):
                continue
            rects = [r for r in top_row(candidates[0],ow) if r==DECORATED]
        else:
            continue
        for ident in ids:
            for rect in rects:
                yield " ".join(map(str, (ident,*key,*rect)))


def organizer_path(pid):
    # Only for a tagged Revamped main window, never a game or an arbitrary
    # accessibility client. Resolve the prefix used by this exact process.
    proc = Path("/proc")/str(pid)
    try:
        exe = (proc/"cmdline").read_bytes().split(b"\0", 1)[0].lower()
        if not exe.endswith(b"\\modorganizer.exe"):
            return None
        for item in (proc/"environ").read_bytes().split(b"\0"):
            if item.startswith(b"WINEPREFIX=/"):
                prefix = Path(os.fsdecode(item.split(b"=", 1)[1]))
                folder = prefix/"drive_c/users/steamuser/AppData/Local/Temp"
                if folder.is_dir() and folder.stat().st_uid == os.getuid():
                    return folder/"aetheris-mo2-bar"
    except OSError:
        pass
    return None


def organizer_row(path, key, ids, scale=1000):
    if len(ids) != 1:
        return []
    try:
        with os.fdopen(os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOFOLLOW), "rb") as f:
            data = f.read(64)
    except OSError:
        return []
    if not re.fullmatch(rb"[0-9]{1,5}( [0-9]{1,5}){3}", data):
        return []
    width, left, right, height = map(int, data.split())
    # Wine may publish logical pixels or physical pixels on a scaled
    # output. Never infer the scale from an arbitrary stale client width.
    if abs(width-key[1]) > 1:
        if not 1000 < scale <= 4000 or abs(width*1000-key[1]*scale) > 1000:
            return []
        left, right = (left*1000+scale-1)//scale, right*1000//scale
        height = height*1000//scale
    if not 24 <= height <= 72 or not 12 <= left < right-22 < key[1]-122:
        return []
    return [" ".join(map(str, (ids[0], *key, left, 3, right, height-2)))]


class Bars:
    def __init__(self, path):
        self.path = path
        self.last = None
        self.timer = 0
        self.watches = {}
        self.organizers = {}
        self.monitor = Gio.File.new_for_path(str(path)).monitor_file(Gio.FileMonitorFlags.NONE, None)
        self.retry = 0
        self.monitor.connect("changed", self.clients_changed)
        self.clients_changed()

    def clients_changed(self, *_):
        # A new app can register on the accessibility bus after it maps.
        # Retry once. Unchanged windows need no periodic polling.
        self.last = None
        self.changed()
        if self.retry:
            GLib.source_remove(self.retry)
        self.retry = GLib.timeout_add(950, self.settled)

    def settled(self):
        self.retry = 0
        self.changed()
        return False

    def changed(self, *_):
        if not self.timer:
            self.timer = GLib.timeout_add(125, self.refresh)

    def geometry(self, event, *_):
        # Ignore content scrolling and animations in the document.
        try:
            if event.source.get_role() in BARS | ROOTS | {A.Role.MENU, A.Role.MENU_ITEM}:
                self.changed()
        except (GLib.Error, AttributeError):
            self.changed()

    def watch(self, app, pid):
        if pid in self.watches:
            return
        listener = A.EventListener.new(self.geometry)
        for event in WATCH:
            listener.register_with_app(event, [], app)
        self.watches[pid] = listener

    def snapshot(self):
        special, scales = {}, {}
        requests = requested(self.path, special, scales)
        paths = {key: organizer_path(key[0]) for key in special}
        for path in set(self.organizers) - set(paths.values()):
            self.organizers.pop(path).cancel()
        extra = []
        for key, path in paths.items():
            if not path:
                continue
            if path not in self.organizers:
                monitor = Gio.File.new_for_path(str(path)).monitor_file(Gio.FileMonitorFlags.NONE, None)
                monitor.connect("changed", self.changed)
                self.organizers[path] = monitor
            extra.extend(organizer_row(path, key, special[key], scales[key]))
        pids = {key[0] for key in requests}
        for pid in set(self.watches)-pids:
            listener = self.watches.pop(pid)
            for event in WATCH:
                try:
                    listener.deregister(event)
                except GLib.Error:
                    pass
        result = extra
        if not pids:
            return "|".join(result)
        desktop = A.get_desktop(0)
        for i in range(min(128, desktop.get_child_count())):
            try:
                app = desktop.get_child_at_index(i)
                pid = app.get_process_id()
                if pid not in pids:
                    continue
                if pid not in self.watches:
                    try:
                        self.watch(app, pid)
                    except (GLib.Error, TypeError):
                        pass
                candidates = [win for win in children(app,48) if win.get_role() in ROOTS]
                result.extend(matching_rows(requests,pid,candidates))
            except (GLib.Error, AttributeError, ValueError, TypeError):
                continue
        return "|".join(sorted(result)[:80])

    def refresh(self):
        self.timer = 0
        try:
            result = self.snapshot()
        except (OSError, GLib.Error, AttributeError, ValueError):
            result = ""
        if self.last != result:
            print(result or "-", flush=True)
            self.last = result
        return False


if __name__ == "__main__":
    signature = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
    if not re.fullmatch(r"[A-Za-z0-9_-]+", signature):
        sys.exit(0)
    A.set_timeout(120, 240)
    controller = Bars(Path(os.environ["XDG_RUNTIME_DIR"])/("aetheris-barras-"+signature))
    GLib.MainLoop().run()
