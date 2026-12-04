"""python3 art/pack_blasts.py    after blasts.py: cuts every frame out tightly and puts all of them into assets/fx/blasts.png, at a quarter of the size where they move into blast_moves.png.
blasts.png: red is sunlight on the smoke, green skylight, blue heat, alpha the cover. Light is multiplied with the cover, heat is a square root."""
import sys, json; sys.dont_write_bytecode = True
from pathlib import Path
import numpy as np, png
from blasts import FILMS
R = Path(__file__).resolve().parent.parent; RAW = R / "build/art"; U = R / "assets/fx"; U.mkdir(exist_ok=True)
W, G = 4096, 4          # Everything lies on a grid of four pixels, so the moves need no places of their own.
MOST = 32               # Pixels from one frame to the next that a move can say.
meta, cuts = {}, []


def soften(m, w, n):
    """Moves only mean something where there is smoke. Let them flow out of there."""
    a, b = m * w[..., None], w.copy()
    for _ in range(n):
        for x in (0, 1): a = (a + np.roll(a, 1, x) + np.roll(a, -1, x)) / 3; b = (b + np.roll(b, 1, x) + np.roll(b, -1, x)) / 3
    return a / np.maximum(b, 1e-6)[..., None]


for n, f in FILMS.items():
    d = np.load(RAW / f"blast_{n}.npz"); p, mv, t = d["pics"].astype(np.float32), d["moves"].astype(np.float32), d["times"]; N, h, w = p.shape[:3]; fr = []
    rim = np.minimum(np.minimum(np.arange(w), np.arange(w)[::-1])[None], np.minimum(np.arange(h), np.arange(h)[::-1])[:, None]); p = p * np.clip((rim - 1) / 10, 0, 1)[None, ..., None]
    p[..., 2] = np.sqrt(1 - np.exp(-1.15 * np.clip(p[..., 2], 0, 9)))
    for i in range(N):
        c = np.round(np.clip(p[i], 0, 1) * 63) / 63 * 255; c[c.max(-1) < 5] = 0; c = np.round(c).astype(np.uint8)
        ys, xs = np.nonzero(c.max(-1) > 0)
        y0, y1, x0, x1 = (ys.min() // G * G, min(h, -(-(ys.max() + 1) // G) * G), xs.min() // G * G, min(w, -(-(xs.max() + 1) // G) * G)) if len(ys) else (0, G, 0, G)
        dt = (t[i + 1] if i + 1 < N else t[i] * 2 - t[i - 1]) - t[i]; H, V = -(-h // G), -(-w // G); q = np.zeros((H * G, V * G, 3), np.float32); q[:h, :w] = mv[i]
        q = q.reshape(H, G, V, G, 3); wt = np.clip(q[..., 2], 0, 1).sum((1, 3)); m = (q[..., :2] * np.clip(q[..., 2:], 0, 1)).sum((1, 3)) / np.maximum(wt, 1e-4)[..., None]
        m = soften(m, wt, 2) * dt * [w / f["win"][2], -h / f["win"][3]]; m = np.round(np.clip(m / MOST * 0.5 + 0.5, 0, 1) * 255).astype(np.uint8)
        a = [0, 0, int(x1 - x0), int(y1 - y0), int(x0), int(y0)]; fr.append(a); cuts.append((a, c[y0:y1, x0:x1], m[y0 // G:-(-y1 // G), x0 // G:-(-x1 // G)]))
    meta[n] = {"cell": [w, h], "unit": w / f["win"][2], "bend": f["bend"], "mid": [-f["win"][0] / f["win"][2] * w, h + (f["win"][1] - f.get("high", 0) * 0.588) / f["win"][3] * h], "end": f["secs"], "air": f.get("air", [0, 0, 0, 0, 1]), "f": fr}
cuts.sort(key=lambda a: -a[0][3]); x = y = hi = 0
for f, _, _ in cuts:
    a, b = (-(-(k + 2 * G) // G) * G for k in f[2:4])
    if x + a > W: x = 0; y += hi; hi = 0
    f[0], f[1] = x + G, y + G; x += a; hi = max(hi, b)
H = y + hi; a = np.zeros((H, W, 4), np.uint8); b = np.zeros((H // G, W // G, 4), np.uint8) + 128; b[..., 3] = 255
for f, c, m in cuts:
    a[f[1]:f[1] + c.shape[0], f[0]:f[0] + c.shape[1]] = c; b[f[1] // G:f[1] // G + m.shape[0], f[0] // G:f[0] // G + m.shape[1], :2] = m
png.save(U / "blasts.png", a); png.save(U / "blast_moves.png", b); (U / "blasts.json").write_text(json.dumps(meta, separators=(",", ":")))
print(f"{W} x {H}, {W * H * 4 / 1e6:.0f} MB on the graphics card, {(U / 'blasts.png').stat().st_size / 1e6:.1f} MB on disk, {len(cuts)} frames")
