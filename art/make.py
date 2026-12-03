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
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []; names = [a for a in args if not a.startswith("--")]
for mod in mods:
    for n, (build, length, px) in mod.ALL.items():
        if names and n not in names: continue
        plane = mod is planes
        if "--icons" not in args: kit.sheet(n, build, length, px, banks=(-48, -24, 0, 24, 48) if plane and n != "ka31" else (0,), shadow=mod.__name__ == "ships", pad=1.2 if plane else (1.24 if mod.__name__ == "ships" else 1.16))
        if "swept" not in n and "--noicons" not in args: kit.icon(n, (lambda: planes.ka31(True)) if n == "ka31" else build, length, mod.__name__ == "ships")
