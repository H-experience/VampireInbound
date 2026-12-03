"""python3 art/look.py OUTDIR    contact sheets of the sprites, on water"""
import sys, json; sys.dont_write_bytecode = True
import numpy as np, png; from pathlib import Path
U = Path(__file__).resolve().parent.parent / "assets/units"; j = json.loads((U / "units.json").read_text()); S = Path(sys.argv[1]); C = {}
def cell(n, i, bank=None):
    u = j[n]; C.setdefault(n, None)
    if C[n] is None: C[n] = png.load(U / f"{n}.png")
    c = u["cell"]; i += u["banks"].index(bank) * 32 if bank is not None else 0; return C[n][i // u["cols"] * c:][:c, i % u["cols"] * c:][:, :c]
def sea(w, h): a = np.zeros((h, w, 4), np.uint8); a[:] = (18, 64, 90, 255); return a
a = sea(1900, 1260)
for r, n in enumerate(("nimitz", "kuznetsov")):
    for k, i in enumerate((0, 20, 28)): png.over(a, cell(n, i), k * 640, r * 630)
png.save(S / "sa.png", a); a = sea(1960, 1500)
for r, n in enumerate(("kirov", "ticonderoga", "burke", "sovremenny")):
    for k, i in enumerate((0, 12, 20, 29)): png.over(a, cell(n, i), k * 490, r * 340)
png.save(S / "sb.png", a); a = sea(1500, 760)
for r, n in enumerate(("fa18c", "f14b_swept", "e2c", "ka31", "tu22m3")):
    for k, i in enumerate((0, 5, 12, 20, 27)): png.over(a, cell(n, i, 0 if n != "ka31" else None), k * 145, r * 135)
for k, n in enumerate(("granit", "kh22", "moskit", "harpoon", "sm2", "sparrow", "s300f", "uragan", "kinzhal", "phoenix", "amraam", "aim7", "sidewinder", "r27", "r73")):
    png.over(a, cell(n, 28).repeat(3, 0).repeat(3, 1), 750 + k % 4 * 185, k // 4 * 185)
png.save(S / "sc.png", a)
