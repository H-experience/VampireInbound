"""blender -b --python art/make.py -- [names] [--icons]     renders the sprite sheets into assets/units"""
import sys; from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import kit, planes
mods = [planes]
try:
    import ships; mods.append(ships)
except ModuleNotFoundError: pass
try:
    import missiles; mods.append(missiles)
except ModuleNotFoundError: pass
import subs; mods.append(subs)      # They have no shadow, because they are under water.
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []; names = [a for a in args if not a.startswith("--")]
for mod in mods:
    for n, (build, length, px) in mod.ALL.items():
        if names and n not in names: continue
        plane = mod is planes
        if "--icons" not in args: kit.sheet(n, build, length, px, poses=planes.poses(n) if plane else ((0, (0,)),), shadow=mod.__name__ == "ships", pad=1.2 if plane else (1.24 if mod.__name__ == "ships" else 1.16))
        if "swept" not in n and "--noicons" not in args: kit.icon(n, (lambda: planes.HELOS[n](True)) if n in planes.HELOS else build, length, mod.__name__ in ("ships", "subs"), **({"fit": 1.6, "low": 0.17} if n in ("ka27", "ka31") else {}))
