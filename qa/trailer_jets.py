"""blender -b --python qa/trailer_jets.py -- [names]      the trailer's fighters and carriers at twice the game's resolution, for close-ups.
Writes build/trailer/units/NAME.png and units.json; the game's own sheets in assets/units stay as they are.
The lab uses them with --hires."""
import sys; from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "art"))
import kit, planes, ships
kit.OUT = ROOT / "build/trailer/units"; kit.OUT.mkdir(parents=True, exist_ok=True)
kit.TMP = ROOT / "build/trailer/units_raw"; kit.TMP.mkdir(parents=True, exist_ok=True)
SCALE = 2
names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["f14b", "f14b_swept", "su33", "nimitz", "kuznetsov"]
for n in names:
    if n in planes.ALL:
        build, length, px = planes.ALL[n]
        kit.sheet(n, build, length, px * SCALE, poses=planes.poses(n), shadow=False, pad=1.2)
    else:
        build, length, px = ships.ALL[n]
        kit.sheet(n, build, length, px * SCALE, shadow=True, pad=1.24)
