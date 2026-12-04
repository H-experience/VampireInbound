"""python3 art/blasts.py [name ...]    works out the blasts on the graphics card and films them from where the game looks. Then pack_blasts.py.
Every film has its channels apart: sunlight on the smoke, skylight on it, heat, cover, and where everything moves.
--look also writes build/art/look_<name>.png, the frames on water, so they can be judged without the game."""
import sys; sys.dont_write_bytecode = True
from pathlib import Path
import numpy as np, png
OUT = Path(__file__).resolve().parent.parent / "build/art"
BASE = dict(burn=3.0, cool=0.5, rad=2.2, expand=0.6, lift=5.0, sink=0.5, sooty=1.0, gone=0.25, drag=0.25, gain=1.6, wind=(0.0, 0.0, 0.0), swirl=9.0)
FILMS = {}


def film(name, **kw):
    def add(f): FILMS[name] = dict(kw, make=f); return f
    return add


def rnd(seed): return np.random.default_rng(seed)


## ---------------------------------------------------------------- what burns

def hit(r, way, up=1.0, seed=1):
    """A warhead goes off inside a hull: first the flash through the hole, then the burning fuel of the missile is blown out the same way and upwards."""
    from fluid import src
    w = np.array([*way, 0.0]); e = []
    e.append(src(w * 0.04 + [0, 0, 0.10], 0.12, w * 2.6 + [0, 0, 3.4 * up], 4.0, 1.7, 1.2, 1.0, t=(0, 0.05), expand=40, rough=1.4, seed=seed))
    for i in range(6):      # Lumps of their own, so that it is torn from the start.
        d = r.normal(0, 1, 3) * [1, 1, 0.6] + [0, 0, 0.5]; d /= np.linalg.norm(d)
        e.append(src(d * 0.09 + [0, 0, 0.10], r.uniform(0.03, 0.06), d * r.uniform(4, 8), 1.0, r.uniform(0.5, 1.9), 1.15, 2.0, t=(0.015, 0.06), expand=20, rough=1.5, seed=seed + 90 + i))
    for i in range(11):      # Tongues in all directions, most of them out of the hole.
        d = r.normal(0, 0.55, 3) + w * 0.65 + [0, 0, 0.7 * up]; d[2] = abs(d[2]); d /= np.linalg.norm(d)
        e.append(src(d * 0.12 + [0, 0, 0.09], r.uniform(0.022, 0.05), d * r.uniform(5, 10), 0.5, r.uniform(0.9, 1.8), 1.1, 1.8, t=(0.01, r.uniform(0.05, 0.1)), expand=15, rough=1.2, seed=seed + i * 3.1))
    for i in range(3):      # It goes on burning inside.
        e.append(src((r.uniform(-.06, .06), r.uniform(-.05, .05), 0.07), 0.06, (0, 0, 1.2), 0.4, 1.1, 0.9, 1.2, t=(0.15 + 0.12 * i, 0.3 + 0.25 * i), expand=6, rough=1.2, seed=seed + 40 + i))
    return e


for n, way, seed in (("hit_side", (0.94, 0.1), 14), ("hit_near", (0.25, -0.9), 23), ("hit_far", (-0.2, 0.95), 38), ("hit_up", (0.05, 0.1), 18)):
    @film(n, seed=seed, way=way, size=(2.0, 2.0, 1.6), res=104, cell=(236, 247), win=(-0.9 + 0.2 * way[0], -0.48 + 0.14 * max(way[1], -0.2), 1.8, 1.882), frames=30, secs=2.6, bend=1.6, fine=0.5, k=(19.0, 6.0, 5.0), hot=(0.10, 0.62, 1.0),
          fire=dict(burn=3.4, rad=3.0, lift=5.5, sooty=1.5, gone=0.55, drag=0.9, swirl=11.0))
    def _(seed, way=way): return hit(rnd(seed), way, 1.0, seed)


@film("air_a", size=(1.2, 1.2, 1.2), res=144, mid=(0, 0), cell=(128, 128), win=(-0.55, -0.2, 1.1, 1.1), high=0.6, frames=24, secs=1.7, bend=1.7, fine=0.5, k=(26.0, 6.0, 5.0), hot=(0.12, 0.62, 1.0), seed=5,
      fire=dict(burn=7.0, rad=3.6, lift=1.2, sooty=1.6, gone=0.9, drag=1.6, swirl=10.0))
@film("air_b", size=(1.2, 1.2, 1.2), res=144, mid=(0, 0), cell=(128, 128), win=(-0.55, -0.2, 1.1, 1.1), high=0.6, frames=24, secs=1.7, bend=1.7, fine=0.5, k=(26.0, 6.0, 5.0), hot=(0.12, 0.62, 1.0), seed=8,
      fire=dict(burn=7.0, rad=3.6, lift=1.2, sooty=1.6, gone=0.9, drag=1.6, swirl=10.0))
def burst(seed):
    """High in the air: a hard flash, and fingers of smoke where the pieces fly."""
    from fluid import src
    r = rnd(seed); m = np.array([0, 0, 0.6]); e = [src(m, 0.1, (0, 0, 0), 6.5, 1.2, 1.2, 1.3, t=(0, 0.035), expand=66, rough=1.1, seed=seed)]
    for i in range(26):
        d = r.normal(0, 1, 3); d /= np.linalg.norm(d)
        e.append(src(m + d * 0.08, r.uniform(0.012, 0.022), d * r.uniform(4, 12), 0, 0.35, 1.0, 1.6, t=(0.0, r.uniform(0.02, 0.06)), expand=3, rough=1.0, seed=seed + i))
    return e


@film("fuel_a", size=(2.0, 2.0, 2.1), res=96, cell=(232, 272), win=(-0.96, -0.5, 1.92, 2.254), frames=36, secs=3.6, bend=1.45, fine=0.45, k=(19.0, 6.0, 5.0), hot=(0.10, 0.6, 1.0), seed=3,
      fire=dict(burn=1.8, rad=2.4, lift=6.5, sooty=1.3, gone=0.45, drag=0.5, swirl=11.0))
@film("fuel_b", size=(2.0, 2.0, 2.1), res=96, cell=(232, 272), win=(-0.96, -0.5, 1.92, 2.254), frames=36, secs=3.6, bend=1.45, fine=0.45, k=(19.0, 6.0, 5.0), hot=(0.10, 0.6, 1.0), seed=17,
      fire=dict(burn=1.8, rad=2.4, lift=6.5, sooty=1.3, gone=0.45, drag=0.5, swirl=11.0))
def fuel(seed):
    """Kerosene: hardly any flash, but it rolls and rises and burns for long, and the smoke is black."""
    from fluid import src
    r = rnd(seed); e = [src((0, 0, 0.1), 0.17, (0, 0, 2.6), 1.8, 2.0, 1.0, 0.7, t=(0, 0.09), expand=17, rough=1.2, seed=seed, flat=1.3)]
    for i in range(9):
        a = r.uniform(0, 6.28); d = np.array([np.cos(a), np.sin(a), r.uniform(0.2, 1.3)])
        e.append(src((d[0] * 0.12, d[1] * 0.12, 0.08), r.uniform(0.04, 0.08), d * r.uniform(1.5, 4.0), 0.3, 1.7, 1.0, 1.1, t=(0.01, r.uniform(0.05, 0.12)), expand=9, rough=1.2, seed=seed + i * 2.3))
    for i in range(4): e.append(src((r.uniform(-.14, .14), r.uniform(-.14, .14), 0.05), 0.075, (0, 0, 0.9), 0.3, 1.3, 0.9, 1.1, t=(0.2 + 0.1 * i, 0.7 + 0.25 * i), expand=4, rough=1.3, seed=seed + 60 + i, flat=1.5))
    return e


@film("magazine", size=(2.8, 2.8, 3.1), res=76, cell=(336, 407), win=(-1.2, -0.52, 2.4, 2.909), frames=52, secs=5.2, bend=1.3, fine=0.5, k=(19.0, 6.0, 5.0), hot=(0.10, 0.6, 1.0), seed=31,
      fire=dict(burn=1.5, rad=2.0, lift=6.0, sooty=1.2, gone=0.35, drag=0.5, swirl=13.0))
def magazine(seed):
    """Everything she has on board at once. A white ball, a pillar of fire, then a mushroom, and it goes on banging below it."""
    from fluid import src
    r = rnd(seed); e = [src((0, 0, 0.1), 0.17, (0, 0, 4.5), 4.0, 2.6, 1.3, 0.6, t=(0, 0.1), expand=28, rough=1.1, seed=seed), src((0.02, 0, 0.12), 0.11, (0.4, 0, 7.5), 0.6, 2.6, 1.2, 0.8, t=(0.05, 0.42), expand=12, rough=1.2, seed=seed + 1)]
    for i in range(12):
        a = r.uniform(0, 6.28); d = np.array([np.cos(a), np.sin(a), r.uniform(0.4, 2.0)]); d /= np.linalg.norm(d)
        e.append(src(d * 0.13 + [0, 0, 0.05], r.uniform(0.03, 0.06), d * r.uniform(7, 14), 0.3, 1.7, 1.1, 1.2, t=(0.01, r.uniform(0.07, 0.17)), expand=12, rough=1.2, seed=seed + i * 2.3))
    for i, t in enumerate((0.75, 1.2, 1.55, 2.2, 2.7)):      # What cooks off later.
        x, y = r.uniform(-.3, .3), r.uniform(-.2, .2)
        e.append(src((x, y, 0.07), 0.075, (x * 4, y * 4, 3.2), 2.5, 1.9, 1.2, 0.7, t=(t, t + 0.07), expand=26, rough=1.2, seed=seed + 60 + i))
    for i in range(5): e.append(src((r.uniform(-.22, .22), r.uniform(-.14, .14), 0.05), 0.08, (0, 0, 1.2), 0.3, 1.2, 0.9, 1.2, t=(0.4 + 0.2 * i, 2.2 + 0.4 * i), expand=4, rough=1.3, seed=seed + 80 + i, flat=1.4))
    return e


## ---------------------------------------------------------------- what is thrown up

def spikes(r, n, speed, steep, per, t=(0.0, 0.05), wide=0.05, drag=0.7, part=0.3, weight=1.0):
    """Water in jets: every jet is a string of clumps, the first ones the fastest."""
    from fluid import clump
    out = []
    for i in range(n):
        a = r.uniform(0, 6.283); el = np.radians(90 - abs(r.normal(0, steep))); v = speed * r.uniform(0.55, 1.0) * np.sin(el) ** 1.5; d = np.array([np.cos(a) * np.cos(el), np.sin(a) * np.cos(el), np.sin(el)])
        for k in range(per):
            f = r.uniform(0.08, 1.0) ** 0.8; q = r.normal(0, 0.022, 3)
            out.append(clump((d[0] * wide * r.uniform(0.3, 1.6), d[1] * wide * r.uniform(0.3, 1.6), 0.005), r.uniform(*t), (d + q) * v * f, drag * np.exp(r.normal(0, 0.25)), part * r.uniform(0.2, 1.4) * (0.4 + f), r.uniform(2.6, 4.0), weight * r.uniform(0.3, 1.0) * (1.6 - f)))
    return out


def mist(r, n, speed, high, t, part=0.5, drag=3.0, weight=0.5, ring=0.1, life=(1.4, 3.2)):
    """Fine spray that rolls outwards over the sea and hangs in the air."""
    from fluid import clump
    out = []
    for i in range(n):
        a = r.uniform(0, 6.283); d = np.array([np.cos(a), np.sin(a), 0]); v = speed * r.uniform(0.3, 1.0)
        out.append(clump(d * ring * r.uniform(0.2, 1.0) + [0, 0, 0.01], r.uniform(*t), d * v + [0, 0, high * r.uniform(0.2, 1.0)], drag * r.uniform(0.7, 1.4), part * r.uniform(0.5, 1.5), r.uniform(*life), weight * r.uniform(0.4, 1.4)))
    return out


COLUMN = dict(water=True, size=(1.3, 1.3, 1.9), res=144, cell=(140, 230), win=(-0.55, -0.24, 1.1, 1.807), frames=28, secs=2.1, bend=1.25, soft=0.42, fine=1.0, k=(0.0, 10.0, 0.0), grav=3.2, mass=0.30)
@film("column_a", seed=4, **COLUMN)
@film("column_b", seed=15, **COLUMN)
def column(seed): r = rnd(seed); return spikes(r, 30, 3.7, 9, 150, part=0.085) + spikes(r, 34, 2.3, 28, 80, part=0.06) + mist(r, 700, 0.9, 0.5, (0.0, 0.3), part=0.2) + mist(r, 400, 0.2, 2.8, (0.0, 0.2), ring=0.05, weight=0.5, part=0.25)


@film("deep", seed=6, water=True, size=(2.0, 2.0, 2.1), res=112, cell=(228, 270), win=(-0.9, -0.6, 1.8, 2.131), frames=36, secs=2.9, bend=1.15, soft=0.45, fine=1.1, k=(0.0, 8.0, 0.0), grav=3.0, mass=0.5)
def deep(seed):
    """Below the surface: a white dome swells up, then the gas breaks through in plumes, and a ring of mist rolls outwards."""
    from fluid import clump
    r = rnd(seed); out = []; ph = r.uniform(0, 6.283, 12)
    for i in range(9000):
        a = r.uniform(0, 6.283); q = np.sqrt(r.uniform(0, 1)); d = np.array([np.cos(a), np.sin(a), 0]); v = (1 - q * q) ** 0.8
        lump = sum(np.sin(a * (k + 2) + ph[k]) * np.sin(q * (3 + k * 2.2) + ph[k + 6]) / (k + 2) ** 0.4 for k in range(6)); R = 0.28 * (1 + 0.16 * np.sin(a * 3 + ph[0]) + 0.1 * np.sin(a * 7 + ph[1]))
        out.append(clump(d * q * R + [0, 0, 0.005], 0.05 * q + r.uniform(0, 0.06), d * q * r.uniform(0.3, 1.1) + [0, 0, (0.1 + 1.9 * v) * max(0.15, 1 + 0.38 * lump) * r.uniform(0.3, 1.0) ** 0.6], 0.6, 0.09, r.uniform(0.9, 1.7), 0.8))
    return (out + spikes(r, 48, 4.3, 12, 190, t=(0.10, 0.36), wide=0.1, part=0.09) + spikes(r, 60, 2.5, 36, 80, t=(0.08, 0.3), wide=0.2, part=0.07)
            + mist(r, 2600, 1.9, 0.7, (0.25, 1.0), ring=0.3, part=0.2, weight=0.5, life=(1.6, 3.4)) + mist(r, 700, 0.3, 2.6, (0.2, 0.5), ring=0.12, part=0.25))


## ---------------------------------------------------------------- judging

def ramp(h):
    """The same colours as in shaders/blast.gdshader."""
    s = lambda a, b: np.clip((h - a) / (b - a), 0, 1)[..., None] ** 1.0
    c = np.array([0.55, 0.05, 0.005]) * s(0.0, 0.22); c = c + (np.array([1.0, 0.33, 0.035]) - c) * s(0.16, 0.45)
    c = c + (np.array([1.0, 0.72, 0.22]) - c) * s(0.42, 0.74); return c + (np.array([1.0, 0.98, 0.86]) - c) * s(0.7, 1.0)


def show(a, sea=(0.035, 0.2, 0.28), tone=(0.20, 0.185, 0.17), sun=(1.0, 0.96, 0.9), sky=(0.55, 0.65, 0.75)):
    c = np.ones(a.shape[:2] + (3,)) * sea; s = np.array(tone) * (a[..., :1] * sun + a[..., 1:2] * sky); h = np.clip(a[..., 2], 0, 4)
    return np.clip(c * (1 - a[..., 3:]) + s + ramp(1 - np.exp(-1.15 * h)), 0, 1)


def look(name, f, cols=8, every=1, **kw):
    f = f[::every]; h, w = f.shape[1:3]; rows = -(-len(f) // cols); im = np.zeros((rows * h, cols * w, 4), np.uint8) + 255
    for i, a in enumerate(f): im[i // cols * h:i // cols * h + h, i % cols * w:i % cols * w + w, :3] = show(a, **kw) * 255
    png.save(OUT / f"look_{name}.png", im)


def run(name):
    from fluid import Gas, Water
    d = FILMS[name]; w = d.get("water"); e = d["make"](d["seed"]); g = Water(d["size"], d["res"], (0, 0), np.array(e), 600, d["grav"], d["mass"], 0.12) if w else Gas(d["size"], d["res"], (0.25 * d["way"][0], 0.25 * d["way"][1]) if "way" in d else (0, 0)); c = {**BASE, **d.get("fire", {})}; pics, moves = [], []
    times = [d["secs"] * ((i + 0.35) / d["frames"]) ** d["bend"] for i in range(d["frames"])]
    for t in times:
        if w: g.at(t)
        while g.t < t - 1e-5:
            dt = min(t - g.t, 0.004 if g.t < 0.12 else (0.007 if g.t < 0.4 else 0.0125)); g.step(dt, e, **c)
        a, m = g.film(*d["cell"], d["win"], **{k: d[k] for k in ("k", "hot", "bright", "fine", "spread", "ss", "soft") if k in d}); pics.append(a); moves.append(m)
    pics = np.array(pics); np.savez_compressed(OUT / f"blast_{name}.npz", pics=pics.astype(np.float16), moves=np.array(moves).astype(np.float16), times=np.array(times))
    return pics


if __name__ == "__main__":
    import time
    OUT.mkdir(parents=True, exist_ok=True); names = [a for a in sys.argv[1:] if a[0] != "-"] or list(FILMS)
    for n in names:
        t = time.time(); f = run(n); print(f"{n}: {len(f)} frames, {time.time() - t:.1f} s, heat {f[..., 2].max():.2f}, cover at the rim {max(f[:, 0, :, 3].max(), f[:, -1, :, 3].max(), f[:, :, 0, 3].max(), f[:, :, -1, 3].max()):.2f}", flush=True)
        if "--look" in sys.argv: look(n, f, **(dict(tone=(0.74, 0.77, 0.78)) if FILMS[n].get("water") else {}))
