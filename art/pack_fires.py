"""python3 art/pack_fires.py    after fires.py: both fires into assets/fx/fires.png and the smoke into puffs.png, 8 by 8 frames each.
fires.png: heat and cover of the big one, heat and cover of the small one. puffs.png: four puffs with 16 frames each; sunlight, skylight, light from the fire below, cover.
Light is multiplied with the cover, heat is a square root, as in blasts.png. wisps.png: what streaks of smoke and flames are made of, goes on at all sides."""
import sys; sys.dont_write_bytecode = True
from pathlib import Path
import numpy as np, png
R = Path(__file__).resolve().parent.parent; RAW = R / "build/art"; U = R / "assets/fx"; U.mkdir(exist_ok=True)


def sheet(f):
    n, h, w, c = f.shape; rim = np.minimum(np.minimum(np.arange(w), np.arange(w)[::-1])[None], np.minimum(np.arange(h), np.arange(h)[::-1])[:, None]); f = f * np.clip((rim - 1.5) / 9, 0, 1)[None, ..., None]
    a = f.reshape(8, 8, h, w, c).transpose(0, 2, 1, 3, 4).reshape(8 * h, 8 * w, c); return np.round(np.clip(a, 0, 1) * 85) * 3


f = [np.load(RAW / f"fire_{n}.npz")["pics"].astype(np.float32) for n in ("big", "small")]
heat = [np.sqrt(1 - np.exp(-1.15 * np.clip(a[..., 2], 0, 9))) for a in f]
png.save(U / "fires.png", sheet(np.stack([heat[0], f[0][..., 3], heat[1], f[1][..., 3]], -1)))
png.save(U / "puffs.png", sheet(np.concatenate([np.load(RAW / f"puff_{i}.npz")["pics"].astype(np.float32) for i in (1, 2, 3, 4)])))


def cloud(seed, n, lo, power):
    """Noise without seams: waves of all sizes with random phases."""
    r = np.random.default_rng(seed); k = np.fft.fftfreq(n) * n; q = np.hypot(k[:, None], k[None]); w = np.where(q >= lo, np.maximum(q, 1) ** -power, 0) * np.exp(-(q / (n * 0.3)) ** 4)
    a = np.fft.ifft2(np.fft.fft2(r.normal(size=(n, n))) * w).real; return np.argsort(np.argsort(a.ravel())).reshape(n, n) / (n * n - 1)      # Every grey equally often.


n = 256; soft, fine = cloud(1, n, 2, 1.9), cloud(2, n, 6, 1.5); t = np.abs(cloud(3, n, 3, 1.7) * 2 - 1); lick = 1 - np.argsort(np.argsort(t.ravel())).reshape(n, n) / (n * n - 1)
png.save(U / "wisps.png", np.stack([soft, fine, lick, np.ones((n, n))], -1) * 255)
for q in ("fires", "puffs", "wisps"): print(q, (U / f"{q}.png").stat().st_size // 1024, "KB")
