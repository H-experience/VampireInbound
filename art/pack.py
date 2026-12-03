"""python3 art/pack.py    after make.py: all missiles into one picture, and the portraits in both team colours"""
import sys, json; sys.dont_write_bytecode = True
from pathlib import Path
import numpy as np, png
R = Path(__file__).resolve().parent.parent; U = R / "assets/units"; I = R / "assets/icons"; RAW = R / "build/art"
MS = ["granit", "kh22", "moskit", "harpoon", "sm2", "sparrow", "s300f", "uragan", "kinzhal", "phoenix", "amraam", "aim7", "sidewinder", "r27", "r27t", "r73", "bazalt", "mk48", "type65", "mk46"]
old = png.load(U / "missiles.png") if (U / "missiles.png").exists() else None
meta = json.loads((U / "units.json").read_text()); C = 64; a = np.zeros((C * len(MS), C * 32, 4), np.uint8)
for r, n in enumerate(MS):
    src = U / f"{n}.png"
    if src.exists(): src.replace(RAW / f"sheet_{n}.png")
    if not (RAW / f"sheet_{n}.png").exists(): q = meta[n]["row"] * C; a[r * C:r * C + C] = old[q:q + C]; meta[n]["row"] = r; continue      # Not rendered here: stays as it is.
    im = png.load(RAW / f"sheet_{n}.png"); m = meta[n]; c = m["cell"]; o = (C - c) // 2
    for i in range(32): y, x = i // m["cols"] * c, i % m["cols"] * c; a[r * C + o:r * C + o + c, i * C + o:i * C + o + c] = im[y:y + c, x:x + c]
    m["row"] = r
png.save(U / "missiles.png", a); (U / "units.json").write_text(json.dumps(meta, indent=1, sort_keys=True))
for p in I.glob("*.png"):
    if p.stem[-2:] in ("_0", "_1"): continue
    im = png.load(p); p.replace(RAW / f"portrait_{p.name}")
for p in RAW.glob("portrait_*.png"):
    im = png.load(p).astype(float)
    for t, col in enumerate(((64, 140, 255), (242, 56, 41))):
        r, g, b = im[..., 0], im[..., 1], im[..., 2]; k = np.clip((np.minimum(r, b) - g) / np.maximum(np.maximum(r, b), 1) * 1.7, 0, 1); lum = np.maximum(r, b) / 255
        o = im.copy()
        for c in range(3): o[..., c] = im[..., c] * (1 - k) + np.clip(col[c] * (0.35 + lum * 0.75), 0, 255) * k
        png.save(I / f"{p.stem.removeprefix('portrait_')}_{t}.png", o)
