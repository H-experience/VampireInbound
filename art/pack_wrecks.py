"""python3 art/pack_wrecks.py    after wrecks.py: cuts every piece out tightly and puts all pieces of one aircraft into one picture"""
import sys, json; sys.dont_write_bytecode = True
from pathlib import Path
import numpy as np, png
R = Path(__file__).resolve().parent.parent; RAW = R / "build/art"; U = R / "assets/units"; meta = {}
for t in ("f14b", "fa18c", "su33", "e2c", "ka31", "ka27", "sh60", "tu22m3", "b52h", "junk"):
    cuts = []; meta[t] = {}
    for j in sorted(RAW.glob(f"w_{t}_*.json")):
        n = j.stem.removeprefix(f"w_{t}_"); d = json.loads(j.read_text()); im = png.load(j.with_suffix(".png")); c = d["cell"]; fr = []
        for k in range(d["heads"] * d["turns"]):
            y, x = k // d["cols"] * c, k % d["cols"] * c; q = im[y:y + c, x:x + c]; ys, xs = np.nonzero(q[..., 3] > 8)
            y0, y1, x0, x1 = (ys.min(), ys.max() + 1, xs.min(), xs.max() + 1) if len(ys) else (0, 1, 0, 1)
            f = [0, 0, int(x1 - x0), int(y1 - y0), float(x0 - c / 2), float(y0 - c / 2)]; fr.append(f); cuts.append((f, q[y0:y1, x0:x1]))
        meta[t][n] = {"heads": d["heads"], "turns": d["turns"], "mid": d["mid"], "f": fr}
    if not cuts: continue
    cuts.sort(key=lambda a: -a[0][3]); W = max(512, int(np.ceil(np.sqrt(sum((f[2] + 2) * (f[3] + 2) for f, _ in cuts) * 1.06) / 64) * 64)); x = y = h = 0
    for f, _ in cuts:
        if x + f[2] + 2 > W: x = 0; y += h; h = 0
        f[0], f[1] = x + 1, y + 1; x += f[2] + 2; h = max(h, f[3] + 2)
    a = np.zeros((y + h, W, 4), np.uint8)
    for f, q in cuts: a[f[1]:f[1] + f[3], f[0]:f[0] + f[2]] = q
    png.save(U / f"wreck_{t}.png", a); print(t, W, y + h, {n: len(m["f"]) for n, m in meta[t].items()})
(U / "wrecks.json").write_text(json.dumps(meta, separators=(",", ":")))
