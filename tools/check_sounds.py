"""Measures sounds, for everybody who cannot hear them.

    python3 tools/check_sounds.py                       every file in assets/sounds, one line each
    python3 tools/check_sounds.py hit_1 far_hit_1       only these, and a picture of them in build/tmp/sounds.png
    python3 tools/check_sounds.py some/recording.wav    the same for any WAV, with its loudness over time

loud: the loudest 0.4 s in LUFS. bass: how much of the energy is below 120 Hz. centre: where the spectrum balances in the first 0.3 s and after a second.
seam: for loops, how far the jump at the end is above what is normal inside. Pictures: waveform, then the spectrum from 30 Hz (below) to 16 kHz."""
import struct, sys, wave, zlib
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
LOOPS = ("rain", "sea", "wind", "gale", "fire", "rotor")

def read(path):
    with wave.open(str(path)) as w:
        y = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()) / 32768
        return y, w.getframerate()

def weigh(y, sr):
    """How the ear weighs it (ITU-R BS.1770)."""
    f = np.fft.rfftfreq(len(y), 1 / sr); f[0] = 1e-3; s = 1j * f
    a = 10 ** (4 / 40); q = 0.7071; c = 1500
    shelf = a * (a * (s / c) ** 2 + np.sqrt(a) / q * s / c + 1) / ((s / c) ** 2 + np.sqrt(a) / q * s / c + a)
    high = (s / 38) ** 2 / ((s / 38) ** 2 + s / 38 / 0.5 + 1)
    return np.fft.irfft(np.fft.rfft(y, axis=0) * (shelf * high).reshape(-1, *[1] * (y.ndim - 1)), len(y), axis=0)

def loudness(y, sr, long=0.4, hop=0.1):
    k = weigh(y, sr); p = np.sum(k * k, axis=1) if k.ndim > 1 else k * k
    n = int(long * sr); c = np.concatenate([np.zeros(1), np.cumsum(np.concatenate([p, np.zeros(max(0, n - len(p)))]))])
    i = np.arange(0, max(1, len(c) - n), int(hop * sr))
    return -0.691 + 10 * np.log10((c[i + n] - c[i]) / n + 1e-12)

def centre(y, sr):
    if len(y) < 64: return 0
    p = np.abs(np.fft.rfft(y * np.hanning(len(y)))) ** 2; f = np.fft.rfftfreq(len(y), 1 / sr)
    return float(np.sum(p * f) / (np.sum(p) + 1e-12))

def line(name, y, sr):
    m = y.mean(axis=1) if y.ndim > 1 else y; top = np.abs(y).max()
    first = np.argmax(np.abs(m) > top * 0.05) / sr * 1000
    p = np.abs(np.fft.rfft(m)) ** 2; f = np.fft.rfftfreq(len(m), 1 / sr)
    crest = 20 * np.log10(top / np.sqrt(np.mean(m[:int(0.5 * sr)] ** 2) + 1e-12))
    s = f"{name:14} {len(m) / sr:5.2f} s  peak {20 * np.log10(top + 1e-9):5.1f}  clipped {int(np.sum(np.abs(y) > 0.9995)):3}  loud {loudness(y, sr).max():6.1f}  crest {crest:4.1f}  starts {first:5.1f} ms  bass {100 * p[f < 120].sum() / p.sum():3.0f}%  centre {centre(m[:int(.3 * sr)], sr):5.0f} {centre(m[sr:], sr):5.0f} Hz"
    if name in LOOPS:
        d = np.abs(np.diff(m)); s += f"  seam {abs(m[0] - m[-1]) / np.percentile(d, 99):.2f}"
    return s

def colour(v):
    v = np.clip(v, 0, 1)[..., None]; stops = np.array([[0, 0, 8], [60, 15, 110], [185, 50, 90], [250, 140, 30], [255, 250, 190]], float)
    k = v[..., 0] * 4; i = np.minimum(k.astype(int), 3); u = (k - i)[..., None]
    return (stops[i] * (1 - u) + stops[i + 1] * u).astype(np.uint8)

def picture(y, sr, w=460, h=230, span=75):
    """span: how many dB the colours cover."""
    m = y.mean(axis=1) if y.ndim > 1 else y; img = np.zeros((h + 92, w, 3), np.uint8)
    e = np.linspace(0, len(m), w + 1).astype(int)
    for i in range(w):
        a = m[e[i]:max(e[i] + 1, e[i + 1])]; lo, hi = int(40 - 40 * a.max()), int(40 - 40 * a.min()); img[lo:hi + 1, i] = (120, 200, 255)
    n = 2048 if sr > 30000 else 1024; pad = np.concatenate([np.zeros(n // 2), m, np.zeros(n)]); win = np.hanning(n)
    s = np.array([np.abs(np.fft.rfft(pad[int(i * len(m) / w):int(i * len(m) / w) + n] * win)) for i in range(w)]).T
    f = np.geomspace(30, 16000, h); j = f * n / sr; ok = j < n // 2; lo = np.minimum(j.astype(int), n // 2 - 1); u = np.minimum(j - lo, 1)[:, None]
    g = 20 * np.log10((s[lo] * (1 - u) + s[lo + 1] * u) / (n / 4) + 1e-9) + 3 * np.log2(f / 1000)[:, None]; g[~ok] = -200
    img[84:84 + h] = colour((g - (g.max() - span)) / span)[::-1]
    for q in (100, 1000, 10000): img[84 + h - 1 - int(np.argmin(np.abs(f - q))), ::6] = (90, 160, 90)
    for q in range(1, int(len(m) / sr) + 1): img[80:84, min(w - 1, int(q * sr / len(m) * w))] = (255, 255, 255)
    return img

def curve(y, sr, w=1800, h=260):
    """Loudness over time: one line for every 10 LU, -60 is the bottom."""
    l = loudness(y, sr, 0.4, 0.05); s = loudness(y, sr, 3.0, 0.05); img = np.zeros((h, w, 3), np.uint8)
    for q in range(0, 60, 10): img[int(h * q / 60)] = (60, 60, 60)
    for q in range(int(len(y) / sr)): img[:(h if q % 10 == 0 else 6), int(q * sr / len(y) * w)] = (70, 70, 110)
    for v, c in ((l, (120, 220, 255)), (s, (255, 160, 60))):
        for i in range(w): k = int(np.clip(-v[min(len(v) - 1, i * len(y) // (w * int(0.05 * sr)))] / 60, 0, 0.99) * h); img[max(0, k - 1):k + 1, i] = c
    return img

def png(path, img):
    h, w, _ = img.shape; raw = b"".join(b"\0" + img[i].tobytes() for i in range(h)); c = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + c(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + c(b"IDAT", zlib.compress(raw, 6)) + c(b"IEND", b""))

if __name__ == "__main__":
    rows, row = [], []
    for a in sys.argv[1:] or sorted(p.stem for p in (ROOT / "assets/sounds").glob("*.wav")):
        own = not a.endswith(".wav"); y, sr = read(ROOT / f"assets/sounds/{a}.wav" if own else a)
        print(line(a if own else Path(a).stem, y[:, 0] if y.shape[1] == 1 else y, sr))
        if not sys.argv[1:]: continue
        if own: row.append(np.pad(picture(y, sr), ((0, 8), (0, 8), (0, 0))))
        else: rows += [picture(y, sr, 1800, 260), curve(y, sr)]
        if len(row) == 4: rows.append(np.concatenate(row, 1)); row = []
    if row: rows.append(np.concatenate(row, 1))
    if rows:
        w = max(q.shape[1] for q in rows); png(ROOT / "build/tmp/sounds.png", np.concatenate([np.pad(q, ((0, 0), (0, w - q.shape[1]), (0, 0))) for q in rows]))
