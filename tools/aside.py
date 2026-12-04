"""Runs Godot out of the way: its window opens on a screen the mouse is not on, and never takes the keyboard.
python3 tools/aside.py [any arguments for godot]

Use it for every test or recording that opens a window. It works on X11 with any project it is started in.
Windows can't start minimized instead, because Godot doesn't draw those and recordings would stand still."""
import ctypes as C, os, subprocess, sys, tempfile
from pathlib import Path

def mouse():
    """Where the mouse is on the whole desktop, or None without X11."""
    try: x = C.CDLL("libX11.so.6")
    except OSError: return None
    x.XOpenDisplay.restype = C.c_void_p; x.XDefaultRootWindow.restype = C.c_ulong; x.XDefaultRootWindow.argtypes = [C.c_void_p]
    display = x.XOpenDisplay(None)
    if not display: return None
    a, b, px, py, wx, wy, mask = C.c_ulong(), C.c_ulong(), C.c_int(), C.c_int(), C.c_int(), C.c_int(), C.c_uint()
    x.XQueryPointer.argtypes = [C.c_void_p, C.c_ulong] + [C.c_void_p] * 7
    x.XQueryPointer(display, x.XDefaultRootWindow(display), *map(C.byref, (a, b, px, py, wx, wy, mask))); x.XCloseDisplay.argtypes = [C.c_void_p]; x.XCloseDisplay(display)
    return px.value, py.value

def screens():
    """[x, y, width, height] of every monitor."""
    try: lines = subprocess.run(["xrandr", "--listmonitors"], capture_output=True, text=True).stdout.splitlines()[1:]
    except OSError: return []
    out = []
    for l in lines:
        size, x, y = l.split()[2].split("+"); w, h = (int(s.split("/")[0]) for s in size.split("x")); out.append([int(x), int(y), w, h])
    return out

def place(width, height):
    """Where a window of this size goes, or None if there is only one screen."""
    at = mouse(); free = [s for s in screens() if at and not (s[0] <= at[0] < s[0] + s[2] and s[1] <= at[1] < s[1] + s[3])]
    if not free: return None
    x, y, w, h = max(free, key=lambda s: s[2] * s[3]); return x + max(w - width, 0) // 2, y + max(h - height, 0) // 2

def run(args, project=".", **options):
    """Like subprocess.run(["godot", ...]). The project is started through links, with settings of its own on top."""
    args = [str(a) for a in args]; project = Path(project).resolve()
    if "--path" in args: i = args.index("--path"); project = Path(args[i + 1]).resolve(); del args[i:i + 2]
    with tempfile.TemporaryDirectory(prefix="aside_") as d:
        for f in project.iterdir():
            if f.name != "override.cfg": (Path(d) / f.name).symlink_to(f)
        (Path(d) / "override.cfg").write_text("[display]\n\nwindow/size/no_focus=true\n")
        size = args[args.index("--resolution") + 1] if "--resolution" in args else "1600x900"; at = place(*map(int, size.split("x")))
        return subprocess.run(["godot", "--path", d, "--resolution", size] + (["--position", "%d,%d" % at] if at else []) + args, **options)

if __name__ == "__main__": sys.exit(run(sys.argv[1:]).returncode)
