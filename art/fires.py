"""python3 art/fires.py [name ...]    works out fires that go round and puffs of smoke on the graphics card, and films them from where the game looks. Then pack_fires.py.
The wind of the game (Puffs.PLUME) blows in all of them. --look also writes build/art/look_<name>.png."""
import sys; sys.dont_write_bytecode = True
import numpy as np
from blasts import OUT, BASE, look
WIND = np.array([0.86, 0.36, 0.0])

# wide: how far the burning patch reaches to the right and away. n: flames in it.
LOOPS = {
    "big": dict(size=(2.4, 2.0, 2.0), res=88, mid=(0.5, 0.16), cell=(128, 128), win=(-0.44, -0.36, 1.5, 1.5), wide=(0.4, 0.3), n=16, r=(0.045, 0.085), up=2.2, seed=3, rich=1.0,
                fire=dict(burn=3.2, rad=4.0, cool=1.0, lift=8.0, sooty=1.0, gone=1.6, drag=1.5, swirl=15.0, expand=0.22), wind=1.5),
    "small": dict(size=(1.6, 1.4, 1.6), res=112, mid=(0.34, 0.1), cell=(128, 128), win=(-0.22, -0.18, 0.92, 0.92), wide=(0.16, 0.13), n=7, r=(0.035, 0.055), up=2.0, seed=8, rich=1.0,
                  fire=dict(burn=3.4, rad=4.2, cool=1.2, lift=7.0, sooty=0.7, gone=1.8, drag=1.5, swirl=13.0, expand=0.2), wind=1.3),
}
FPS, N, WARM, OVER = 20, 64, 2.4, 16


def loop(name):
    from fluid import Gas, src
    d = LOOPS[name]; r = np.random.default_rng(d["seed"]); g = Gas(d["size"], d["res"], d["mid"]); c = {**BASE, **d["fire"], "wind": tuple(WIND * d["wind"])}
    spots = [(r.normal(0, 0.42) * d["wide"][0], r.normal(0, 0.42) * d["wide"][1], r.uniform(*d["r"]), r.uniform(0, 9), r.uniform(0.7, 1.9)) for _ in range(d["n"])]
    T = N / FPS; pics = []

    def emit(t):      # Every flame comes and goes with its own beat, and each beat fits into the loop.
        e = []
        for i, (x, y, s, a, f) in enumerate(spots):
            k = max(1, round(f * T)); w = 0.62 + 0.38 * np.sin(6.283 * k * t / T + a); q = 0.03 * np.sin(6.283 * t / T * (1 + i % 3) + a)
            e.append(src((x + q, y - q, 0.03), s * (0.6 + 0.5 * w), (0, 0, d["up"] * (0.5 + w)), 0.2, fuel=1.3 * w * d["rich"], heat=0.95, soot=0.25, t=(-1, 1e9), expand=1.5 * w, rough=1.3, seed=i * 2.7 + int(t * 6) * 0.13, flat=1.6))
        return e
    for i in range(int(WARM * FPS) + N):
        for _ in range(5): g.step(1 / FPS / 5, emit(g.t), **c)
        if i >= int(WARM * FPS) - OVER:
            pics.append(g.film(*d["cell"], d["win"], k=(13.0, 6.0, 4.0), hot=(0.10, 0.6, 1.15), fine=0.7)[0])
    f = np.array(pics); out = f[OVER:].copy()
    for i in range(OVER): w = (i + 1) / (OVER + 1); w = w * w * (3 - 2 * w); out[N - OVER + i] = f[N + i] * (1 - w) + f[i] * w
    np.savez_compressed(OUT / f"fire_{name}.npz", pics=out.astype(np.float16)); return out


PUFF = dict(size=(1.7, 1.7, 1.7), res=88, cell=(128, 128), frames=16, secs=4.0, bend=1.35, fire=dict(burn=0.5, rad=1.0, cool=0.35, lift=2.2, sink=0.0, sooty=0.0, gone=0.1, drag=0.7, swirl=14.0, expand=0.0))


def puff(seed):
    """A lump of smoke that rolls in itself and grows. The camera goes with it."""
    from fluid import Gas, src
    r = np.random.default_rng(seed); g = Gas(PUFF["size"], PUFF["res"]); pics = []; e = []
    for i in range(9):
        a = r.uniform(0, 6.283); q = r.uniform(0.0, 0.17); v = r.normal(0, 0.45, 3)
        e.append(src((np.cos(a) * q, np.sin(a) * q, 0.42 + r.uniform(-.1, .1)), r.uniform(0.09, 0.17), v, 0.7, heat=r.uniform(0.3, 0.8), soot=r.uniform(1.0, 1.6), t=(0.0, 0.05), expand=9, rough=1.3, seed=seed + i * 3.1))
    c = {**BASE, **PUFF["fire"]}
    for i in range(PUFF["frames"]):
        t = 0.1 + PUFF["secs"] * (i / (PUFF["frames"] - 1)) ** PUFF["bend"]
        while g.t < t - 1e-5: g.step(min(t - g.t, 0.0125 if g.t > 0.3 else 0.006), e, **c)
        z = g.s.read()[..., 2]; w = z.sum(); X, Y, Z = (np.arange(z.shape[a]) * g.h + (g.o[0], g.o[1], 0)[b] for a, b in ((2, 0), (1, 1), (0, 2))); px, py, pz = z.sum((0, 1)) / w, z.sum((0, 2)) / w, z.sum((1, 2)) / w
        m = ((px * X).sum(), (py * Y).sum(), (pz * Z).sum()); x, y = m[0], m[1] * 0.809 + m[2] * 0.588; R = 2.5 * np.sqrt(((px * (X - m[0]) ** 2).sum() + (pz * (Z - m[2]) ** 2).sum()) / 2) + 0.02
        a, b = (g.film(*PUFF["cell"], (x - R, y - R, 2 * R, 2 * R), k=(15.0 * 0.27 / R, 6.0, 0.0), hot=(8.0, 9.0, 0.0), fine=0.6, bright=0.0, sun=q)[0] for q in ((-0.52, 0.42, 0.74), (-0.45, -0.75, -0.48)))
        a[..., 2] = b[..., 0]; pics.append(a)      # Where the heat would be: how the fire below lights it.
    f = np.array(pics); np.savez_compressed(OUT / f"puff_{seed}.npz", pics=f.astype(np.float16)); return f


if __name__ == "__main__":
    import time
    OUT.mkdir(parents=True, exist_ok=True); names = [a for a in sys.argv[1:] if a[0] != "-"] or [*LOOPS, "puffs"]
    for n in names:
        t = time.time()
        if n == "puffs": f = np.concatenate([puff(s) for s in (1, 2, 3, 4)]); kw = dict(tone=(0.2, 0.19, 0.18))
        else: f = loop(n); kw = dict(every=2)
        print(f"{n}: {time.time() - t:.1f} s, heat {f[..., 2].max():.2f}, cover {f[..., 3].max():.2f}, at the rim {max(f[:, 0, :, 2:].max(), f[:, -1, :, 2:].max(), f[:, :, 0, 2:].max(), f[:, :, -1, 2:].max()):.2f}", flush=True)
        if "--look" in sys.argv: f = f * [1, 1, n != "puffs", 1]; look(n, f, **kw)
