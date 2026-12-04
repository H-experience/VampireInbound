"""Generates every sound in assets/sounds. Run: python3 tools/make_sounds.py [name ...]

name_1.wav, name_2.wav are variations. far_name_1.wav is the same thing from far away: dull, smeared and with a longer tail.
It is baked because the browser version has no effects on sounds. tools/check_sounds.py measures all of them."""
import struct, sys, wave, zlib
from pathlib import Path
import numpy as np
from check_sounds import loudness

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(7)      # Each sound starts its own from its name, so changing one leaves the others alone.
TAU = 2 * np.pi
ALL = {}

def sound(*names, far=0, sr=SR, gain=0.89, loud=None, loop=False):
    """The function makes one variation, i counts from 1. names: how the files are called. far: how many of them also get a far version.
    gain: the highest peak. loud: how loud its loudest 0.4 s are, in LUFS. The game relies on that, its volumes only say what matters more."""
    def keep(f):
        for i, n in enumerate(names, 1): ALL[n] = (f, i, i <= far, sr, gain, loud, loop)
        return f
    return keep

def many(name, n): return [f"{name}_{i}" for i in range(1, n + 1)]

# ---------------------------------------------------------------- tools

def t(d): return np.arange(int(SR * d)) / SR
def env(x, decay, attack=0.001): return np.where(x < 0, 0, np.minimum(np.maximum(x, 0) / attack, 1) * np.exp(-np.maximum(x, 0) / decay))
def sweep(x, f0, f1, k): return np.sin(TAU * np.cumsum(f1 + (f0 - f1) * np.exp(-x / k)) / SR)
def tone(f): return np.sin(TAU * np.cumsum(f) / SR)
def rms(y): return y / (np.sqrt(np.mean(y * y)) + 1e-12)
def r(a, b): return rng.uniform(a, b)

def filt(y, h, pad=8192):
    """h gets the frequencies as complex numbers j*f and gives the response. Causal, nothing rings ahead of a bang."""
    n = len(y) + pad
    f = np.fft.rfftfreq(n, 1 / SR); f[0] = 1e-3
    return np.fft.irfft(np.fft.rfft(y, n) * h(1j * f), n)[:len(y)]
def lp(y, f, order=2): return filt(y, lambda s: 1 / (1 + s / f) ** order)
def hp(y, f, order=2): return filt(y, lambda s: (s / f / (1 + s / f)) ** order)
def peak(y, f, db, q=1.0): a = 10 ** (db / 40); return filt(y, lambda s: ((s / f) ** 2 + s / f * a / q + 1) / ((s / f) ** 2 + s / f / a / q + 1))
def modes(y, list_): return filt(y, lambda s: sum(a * (s / f / q) / (1 + (s / f) ** 2 + s / f / q) for f, q, a in list_), 2 * SR)

def band(n, lo, hi, soft=0.8):
    """Noise between two frequencies, with the same power whatever the width."""
    f = np.fft.rfftfreq(n, 1 / SR); f[0] = 1e-3
    o = np.log2(f)
    g = 1 / (1 + np.exp((np.log2(lo) - o) / soft * 4)) / (1 + np.exp((o - np.log2(hi)) / soft * 4))
    return rms(np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * g, n))
def slow(x, rate, lo=0.0, hi=1.0, sharp=1.0):
    """A smooth random curve with about rate bumps in a second."""
    n = int(x[-1] * rate) + 4; p = rng.uniform(0, 1, n) ** sharp
    k = x * rate; i = k.astype(int); u = k - i; u = u * u * (3 - 2 * u)
    return lo + (hi - lo) * (p[i] * (1 - u) + p[i + 1] * u)

OCT = np.array([31.5, 63, 125, 250, 500, 1000, 2000, 4000, 8000, 14000])
def bands(x, amp, dec, att=None, slow_part=0.2, slow_len=3.0):
    """Noise in octaves. Each has its own strength and dies away by itself: the high ones first, like in the open air."""
    y = np.zeros_like(x)
    for i, f in enumerate(OCT):
        if amp[i] <= 0: continue
        e = (1 - slow_part) * env(x, dec[i], att[i] if att is not None else 0.0012) + slow_part * env(x, dec[i] * slow_len, 0.01)
        y += amp[i] * band(len(x), f / 1.42, f * 1.42) * e
    return y

def put(y, at, z, gain=1.0):
    i = int(at * SR)
    if i < len(y): n = min(len(z), len(y) - i); y[i:i + n] += z[:n] * gain
    return y

def friedlander(x, long):
    """The pressure of a real blast wave: straight up, down through zero, a long soft suction."""
    return np.where(x < 0, 0, (1 - x / long) * np.exp(-x / long * 1.1))

def space(y, long, wet, cut, start=0.01, end=None):
    """Open water: what comes back from the surface, other ships and the air. A cloud of echoes that gets duller."""
    x = t(long); n = rng.standard_normal(len(x)) * env(x, long / 3.2, start) * (0.4 + 0.6 * slow(x, 9, sharp=2))
    n = lp(n, cut, 2); n /= np.sqrt(np.sum(n * n))
    m = len(y) + len(n)
    w = np.fft.irfft(np.fft.rfft(y, m) * np.fft.rfft(n, m), m)[:len(y)]
    return y + wet * w * (np.max(np.abs(y)) / (np.max(np.abs(w)) + 1e-9))

def crack(x, hard=1.0, long=0.005):
    """The very first moment: the shock wave, its reflection from the water, and the air tearing."""
    y = 1.6 * friedlander(x, long) - 0.6 * friedlander(x - long * r(1.2, 2.2), long * 1.5)
    return y + hard * (band(len(x), 2500, 12000) * env(x, 0.007, 0.0004) * 0.6 + band(len(x), 900, 4000) * env(x, 0.02, 0.0006) * 0.6)

def steel(x, long, hi=1.0, rough=1.0):
    """Plates tearing: they stick and slip, and the hull around them rings along. The pitch sags while it gives way."""
    rate = 40 + 420 * np.exp(-x / (long * 0.7)) * (0.4 + 0.6 * slow(x, 14))
    ph = np.cumsum(rate * (1 + 0.5 * rng.standard_normal(len(x)) * rough)) / SR
    hit = np.diff(np.floor(ph), prepend=0) > 0
    e = np.where(hit, rng.uniform(0.2, 1, len(x)) ** 2, 0) * slow(x, 16, 0.05, 1, 2.5)
    body = modes(e, [(f, r(9, 34), (700 / f) ** 0.35) for f in np.exp(rng.uniform(np.log(210), np.log(3600 * hi), 13))])
    k = x - 0.10 * long * (np.exp(-x / long) - 1) * 1.5      # Slides down.
    return np.tanh(0.6 * rms(np.interp(np.maximum(0, 2 * x - k), x, body))) * 1.6 * env(x, long, 0.012)      # No single plate louder than the bang.

def debris(x, start, long, n, lo=900, hi=5200, size=1.0):
    """Pieces of her come down: on steel they ring, in the water they hiss."""
    y = np.zeros_like(x)
    for at in start + rng.gamma(1.6, long / 1.9, n):
        z = t(0.22 * size); a = r(0.15, 1.0) ** 2
        if rng.uniform() < 0.55:
            f = np.exp(r(np.log(lo), np.log(hi)))
            p = sum(g * np.sin(TAU * f * m * z) * env(z, d * size, 0.0006) for m, g, d in [(1, 1, 0.045), (1.51 + r(0, .2), .7, .03), (2.63, .5, .018), (0.43, .5, .03)])
            p += band(len(z), 2000, 9000) * env(z, 0.004) * 0.5
        else: p = band(len(z), 1400, 7500) * env(z, r(0.012, 0.05), 0.003) * 0.8
        put(y, at, p, a)
    return y

def roll(x, cut, decay, attack=0.15, start=0.0):
    """The long thunder over the water."""
    z = np.maximum(x - start, 0)
    y = band(len(x), 34, cut * 0.45) + 0.55 * band(len(x), cut * 0.4, cut) + 0.16 * band(len(x), cut, cut * 3) * np.exp(-z / decay * 1.8)
    return y * slow(x, 5.5, 0.12, 1, 1.7) * env(z, decay, attack) * (x >= start)

def crackle(x, rate, long=0.0016):
    """The tearing in the roar of a big rocket: hundreds of small shock waves a second."""
    e = (rng.uniform(size=len(x)) < rate / SR) * rng.gamma(0.8, 1, len(x))
    k = t(0.02); k = np.exp(-k / long); m = len(x) + len(k)
    return rms(hp(np.fft.irfft(np.fft.rfft(e, m) * np.fft.rfft(k, m), m)[:len(x)], 260))

def fat(y, drive): return np.tanh(y / np.max(np.abs(y)) * drive)      # Dense and loud, and small speakers hear overtones of the bass.

def punch(x, y, long, rest, start=0.0):
    """The first moment towers over everything that follows."""
    z = np.maximum(x - start, 0); return y * (rest + (1 - rest) * np.exp(-z / long))

def soft_end(y, part=0.25):
    n = int(len(y) * part); y = y.copy(); y[-n:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, n)); return y

def seam(y, k):
    """The end runs into the start: a loop without a seam."""
    k = int(k * SR); y = y.copy()
    y[:k] = y[:k] * np.sqrt(np.linspace(0, 1, k)) + y[-k:] * np.sqrt(np.linspace(1, 0, k)); return y[:-k]

def from_far(y):
    """Air takes the heights, the sea scatters the bang into a thud that rolls."""
    y = np.concatenate([y, np.zeros(int(SR * 1.3))])
    d = fat(peak(lp(lp(hp(y, 95, 2), 420, 1), 1700, 2), 260, 7, 0.8), 1.6)      # Overtones instead of the lowest bass, or small speakers are silent.
    x = t(0.05); k = rng.uniform(0.2, 1, len(x)) * env(x, 0.013, 0.008); k /= k.sum(); m = len(d) + len(k)
    d = np.fft.irfft(np.fft.rfft(d, m) * np.fft.rfft(k, m), m)[:len(d)]
    return soft_end(space(d, 1.8, 0.5, 420, 0.09), 0.3)

def limit(y, top):
    """Turns down what is above top, a moment before it comes, and lets go slowly: loud without crackling."""
    n = int(0.003 * SR); a = np.abs(y); m = len(y) // 32 + 1
    p = np.pad(a, (0, m * 32 - len(a))).reshape(m, 32).max(1); w = n // 32 + 1
    p = np.max([np.roll(np.pad(p, w), k)[w:-w] for k in range(-w, w + 1)], 0); g = np.minimum(1, top / (p + 1e-9))
    for k, back in enumerate(g): g[k] = back if k == 0 else min(back, g[k - 1] + (1 - g[k - 1]) * 0.012)
    g = np.convolve(np.pad(g, w, "edge"), np.ones(2 * w + 1) / (2 * w + 1), "valid")
    return np.clip(y * np.interp(np.arange(len(y)), np.arange(m) * 32 + 16, g), -top, top)

def master(y, gain, loud):
    """Brings a sound to its loudness. Short spikes are rounded off, the rest is limited."""
    q = y / np.max(np.abs(y)); y = q; k = 0.0
    for _ in range(9):
        d = loud - loudness(y, SR).max()
        if abs(d) < 0.15: break
        k = min(k + d, 30.0); z = q * 10 ** (k / 20); z = np.where(np.abs(z) > 0.6 * gain, np.sign(z) * (0.6 + 0.8 * np.tanh((np.abs(z) / gain - 0.6) / 0.8)) * gain, z); y = limit(z, gain)
    return y

def write(name, y, sr, gain, loud, loop):
    y = y - np.mean(y) if loop else hp(y, 24, 2) if loud else y
    if loud: y = master(y, gain, loud)
    if sr < SR:
        n = len(y) // 2 * 2; f = np.fft.rfft(y[:n]); m = n * sr // SR; g = f[:m // 2 + 1].copy(); k = len(g) // 12; g[-k:] *= np.linspace(1, 0, k)
        y = np.fft.irfft(g, m) * (m / n)
    if not loop:
        fade = min(len(y) // 4, int(0.05 * sr)); y[-fade:] *= np.linspace(1, 0, fade)
    y = y / np.max(np.abs(y)) * gain if not loud else np.clip(y, -0.97, 0.97)
    path = OUT / f"{name}.wav"
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes(np.round(y * 32767).astype("<i2").tobytes())
    if loop:      # Says so in the file, and Godot plays it without end.
        d = path.read_bytes() + b"smpl" + struct.pack("<I9I6I", 60, 0, 0, 10 ** 9 // sr, 60, 0, 0, 0, 1, 0, 0, 0, 0, len(y) - 1, 0, 0); path.write_bytes(d[:4] + struct.pack("<I", len(d) - 8) + d[8:])

# ---------------------------------------------------------------- hits and explosions

def blast(x, s, hard=1.0, drive=2.4, low=1.0, bright=1.0):
    """s: how big. 1 is a Harpoon, 3 a magazine. Bigger is deeper and longer, not just louder."""
    k = s ** 0.62
    amp = np.array([0.55 * s ** 0.8, 1.0 * s ** 0.4, 1.0, 0.8, 0.62, 0.5 * bright, 0.42 * bright, 0.34 * bright, 0.24 * bright, 0.14 * bright])
    dec = np.array([0.50, 0.42, 0.30, 0.22, 0.16, 0.12, 0.085, 0.055, 0.035, 0.022]) * k
    att = np.array([0.010, 0.006, 0.004, 0.002, 0.001, 0.0008, 0.0006, 0.0005, 0.0005, 0.0005])
    f = 1 / s ** 0.45
    punch = 2.3 * low * sweep(x, r(150, 185) * f, 31 * f ** 0.5 + 6, 0.055 * k) * env(x, 0.21 * k, 0.0015)
    return fat(1.15 * crack(x, hard, 0.0045 * k) * 1.5 + bands(x, amp, dec, att) + punch, drive)

@sound(*many("hit", 4), far=3, loud=-12)
def hit(i):
    """Harpoon: 220 kg that go off inside the hull. Short and hard, then steel."""
    x = t(2.9)
    y = blast(x, r(0.9, 1.08), 1.1, r(2.3, 2.8), bright=1.1)
    y += 0.50 * steel(x, r(0.24, 0.42), r(0.9, 1.2)) * (x > 0.015)
    if i % 2: put(y, r(0.10, 0.17), blast(t(0.8), 0.55, 0.5, 2.0), 0.42)      # Something behind it goes as well.
    y += 0.30 * debris(x, 0.22, 0.75, 34) + 0.26 * roll(x, 330, 0.75)
    return soft_end(space(punch(x, y, 0.16, 0.36), 1.3, 0.16, 900))

@sound(*many("moskit", 3), far=2, loud=-11.3)
def moskit(i):
    """Two and a half times the speed of sound: the boom it drags along, the warhead, and half of its fuel as a wall of fire."""
    x = t(3.7)
    y = 0.8 * crack(x, 1.6, 0.0022)
    put(y, r(0.034, 0.046), blast(x, r(1.2, 1.35), 1.25, 2.9, 1.05, 1.25))
    w = np.maximum(x - 0.09, 0)      # The fuel: no bang, a push that tears.
    y += 0.62 * (band(len(x), 90, 420) + 0.5 * band(len(x), 400, 1700)) * (0.45 + 0.55 * slow(x, 17)) * env(w, 0.42, 0.07) * (x > 0.09)
    y += 0.60 * steel(x, r(0.34, 0.5), 1.35, 1.3) * (x > 0.04)
    y += 0.30 * debris(x, 0.25, 1.0, 46, 1000, 6000) + 0.30 * roll(x, 300, 1.05)
    return soft_end(space(punch(x, y, 0.24, 0.38, 0.05), 1.6, 0.18, 800))

@sound(*many("granit", 3), far=2, loud=-10.4)
def granit(i):
    """Seven tonnes that arrive with 750 kg of explosive: deep, slow and enormous, then the ship comes apart inside."""
    x = t(4.9)
    y = blast(x, r(1.9, 2.15), 0.9, 3.3, 1.2, 0.95)
    put(y, r(0.16, 0.21), blast(t(2.0), 1.5, 0.35, 2.6, 1.0, 0.6), 0.72)      # It went off deep inside, the deck follows.
    put(y, r(0.46, 0.7), blast(t(1.5), 0.8, 0.6, 2.2), 0.34)
    y += 0.52 * steel(x, r(0.6, 0.85), 0.7, 1.2) * (x > 0.1) + 0.42 * debris(x, 0.4, 1.5, 70, 500, 3800, 1.4)
    y += 0.48 * roll(x, 260, 1.5, 0.2)
    return soft_end(space(punch(x, y, 0.36, 0.40, 0.05), 2.2, 0.2, 650))

@sound(*many("magazine", 2), far=2, gain=0.95, loud=-8.8)
def magazine(i):
    """The biggest sound of the game. A breath of fire from below, then everything at once, then the sea answers for a long time."""
    x = t(9.5); y = np.zeros_like(x)
    y += 0.30 * bands(x, [0.8, 1, 0.8, 0.5, 0.3, .2, .1, .05, 0, 0], [9] * 10, [0.11] * 10, 0) * (x < 0.14)      # The propellant burns before it explodes.
    b = blast(t(8.0), r(3.0, 3.3), 1.2, 4.2, 1.5, 1.0)
    put(y, 0.14, b, 1.0)
    put(y, 0.14 + r(0.07, 0.09), blast(t(6.0), 2.4, 0.8, 3.4, 1.3, 0.8), 0.85)
    put(y, r(0.42, 0.5), blast(t(5.0), 2.2, 0.5, 3.0, 1.2, 0.6), 0.62)
    for k in range(7): put(y, 0.75 + 0.22 * k + r(0, 0.16), blast(t(1.8), r(0.5, 1.3), r(0.3, 0.9), 2.4), r(0.16, 0.36))
    y += 0.55 * steel(x, 1.1, 0.6, 1.4) * (x > 0.3)
    y += 0.75 * roll(x, 230, 2.4, 0.35, 0.2) + 0.50 * debris(x, 1.0, 3.2, 170, 450, 4200, 1.5)
    w = np.maximum(x - 1.6, 0)      # What was thrown up comes down around her.
    y += 0.16 * (band(len(x), 900, 5000) + 0.6 * band(len(x), 250, 900)) * env(w, 1.4, 1.1) * slow(x, 7, 0.4, 1) * (x > 1.6)
    return soft_end(space(punch(x, y, 0.65, 0.34, 0.3), 3.5, 0.22, 520, 0.03), 0.35)

@sound(*many("second", 3), far=2, loud=-13.5)
def second(i):
    """A secondary explosion: below deck, so the crack is missing. A thump in a steel box."""
    x = t(2.2); s = r(0.6, 0.95)
    y = blast(x, s, 0.25, 2.2, 1.15, 0.45)
    y = y + 0.45 * modes(y * env(x, 0.05), [(f, r(12, 26), 1) for f in (r(92, 120), r(170, 230), r(290, 380), r(520, 700))])
    y += 0.22 * steel(x, 0.3) + 0.18 * debris(x, 0.15, 0.6, 20) + 0.22 * roll(x, 280, 0.6)
    return soft_end(space(punch(x, y, 0.16, 0.4), 1.1, 0.2, 700))

@sound(*many("cook", 3), far=1, loud=-14)
def cook(i):
    """Ammunition cooking off: rounds in the fire that go when they like, some alone, some in strings, a few whistle away."""
    x = t(3.0); y = np.zeros_like(x); at = 0.0
    while at < 2.2:
        s = r(0.08, 0.3) if rng.uniform() < 0.8 else r(0.35, 0.55)
        put(y, at, blast(t(0.7), s, 1.3, 2.2, 0.7, 1.4), r(0.3, 0.8) if at else 1.0)
        if rng.uniform() < 0.22:
            z = t(0.5); put(y, at + 0.02, tone(r(1500, 2600) - r(1200, 2400) * z) * band(len(z), 8, 60) * env(z, 0.16, 0.03), 0.07)
        at += r(0.035, 0.09) if rng.uniform() < 0.6 else r(0.15, 0.42)
    return soft_end(space(y, 0.9, 0.22, 1300))

@sound(*many("pop", 4), far=3, loud=-13.5)
def pop(i):
    """A missile is stopped in the air: a small warhead, nothing around it, a short flutter of scrap."""
    x = t(1.3); s = r(0.26, 0.4)
    y = blast(x, s, 1.25, 2.0, 0.85, 1.2)
    y += 0.10 * debris(x, 0.06, 0.25, 9, 1500, 6000) + 0.14 * roll(x, 520, 0.32, 0.05)
    return soft_end(space(y, 0.8, 0.22, 1200), 0.4)

@sound(*many("fireball", 3), far=2, loud=-13)
def fireball(i):
    """A jet blows up: a bang that tears its skin, then tonnes of fuel."""
    x = t(2.9); w = np.maximum(x - 0.05, 0)
    y = blast(x, r(0.6, 0.75), 0.9, 2.3, 1.0, 1.0)
    y += 0.60 * (band(len(x), 70, 330) + 0.5 * band(len(x), 330, 1300)) * (0.4 + 0.6 * slow(x, 13)) * (0.8 * env(w, 0.36, 0.06) + 0.25 * env(w, 1.0, 0.3)) * (x > 0.05)
    y += 0.26 * steel(x, 0.22, 1.6) + 0.16 * debris(x, 0.15, 0.7, 18, 1400, 6000)
    return soft_end(space(punch(x, y, 0.2, 0.5), 1.2, 0.18, 900))

@sound(*many("fuel", 2), far=1, loud=-12)
def fuel(i):
    """Fuel catches fire: a deep whoomph without any edge, then flames that breathe."""
    x = t(3.6); w = x
    y = 1.5 * sweep(x, 95, 34, 0.2) * env(x, 0.34, 0.035)
    y += bands(x, [0.5, 1, 1, 0.8, 0.5, 0.3, 0.18, 0.1, 0.05, 0.02], np.array([.8, .7, .6, .5, .42, .34, .28, .22, .2, .2]), [0.06, 0.055, 0.05, 0.045, 0.04, 0.05, 0.06, 0.07, 0.08, 0.08], 0.25) * (0.5 + 0.5 * slow(x, 10))
    y += 0.10 * crackle(x, 60) * env(x, 1.4, 0.5)
    return soft_end(space(fat(y, 1.8), 1.2, 0.16, 800), 0.4)

@sound(*many("deep", 3), far=2, loud=-12.5)
def deep(i):
    """An explosion under water: the water carries the thud first, then it breaks the surface and tonnes of it come down."""
    x = t(3.8); b = r(0.10, 0.14)
    y = 2.0 * sweep(x, r(92, 110), 25, 0.11) * env(x, 0.42, 0.004) + 0.9 * band(len(x), 35, 170) * env(x, 0.42, 0.004) + 0.8 * friedlander(x, 0.012)
    y += 0.7 * band(len(x), 150, 600) * env(x, 0.06, 0.002)
    y = fat(y, 2.3)
    put(y, b + 0.15, fat(sweep(t(1.0), 70, 30, 0.1) * env(t(1.0), 0.2, 0.01) + 0.5 * band(SR, 40, 200) * env(t(1.0), 0.25, 0.01), 1.6), 0.45)      # The gas bubble swings back.
    y += 0.17 * (band(len(x), 500, 2600) + 0.8 * band(len(x), 2500, 9000)) * env(np.maximum(x - b, 0), 0.4, 0.10) * (x > b)      # The column goes up
    y += 0.13 * (band(len(x), 350, 2000) + 0.9 * band(len(x), 2000, 8000)) * np.exp(-((x - 1.35) / 0.55) ** 2) * slow(x, 9, 0.45, 1)      # and comes down.
    return soft_end(space(y, 1.2, 0.15, 600))

@sound(*many("keel", 2), far=2, loud=-10.8)
def keel(i):
    """A heavy torpedo below the keel: the thud lifts ten thousand tonnes, the whole hull rings like a struck bell and cracks."""
    x = t(5.2)
    y = 2.6 * sweep(x, 98, 23, 0.16) * env(x, 0.62, 0.005) + 1.1 * band(len(x), 30, 150) * env(x, 0.6, 0.005) + 1.4 * friedlander(x, 0.016) + 0.9 * band(len(x), 150, 900) * env(x, 0.08, 0.002)
    y = fat(y, 3.2)
    e = np.zeros_like(x); e[:60] = 1; e += 0.02 * band(len(x), 60, 2000) * env(x, 0.08)
    ring = modes(e, [(f, q, a) for f, q, a in [(r(58, 66), 30, 1), (r(101, 116), 38, 0.9), (r(163, 190), 46, 0.8), (r(262, 310), 55, 0.5), (r(423, 480), 60, 0.4), (r(690, 800), 60, 0.25)]])
    y += 0.55 * ring / np.max(np.abs(ring)) * env(x, 1.0, 0.01)
    c = r(0.5, 0.65); z = t(2.5)
    put(y, c, 0.42 * crack(z, 1.0, 0.006) + 0.75 * steel(z, 0.6, 0.7, 1.3), 0.8)      # Her back.
    y += 0.15 * (band(len(x), 350, 2400) + 0.8 * band(len(x), 2400, 8500)) * env(np.maximum(x - 0.14, 0), 0.5, 0.14) * (x > 0.14)
    y += 0.14 * (band(len(x), 300, 1800) + 0.8 * band(len(x), 1800, 7000)) * np.exp(-((x - 1.8) / 0.7) ** 2) * slow(x, 8, 0.45, 1) + 0.32 * roll(x, 220, 1.3)
    return soft_end(space(punch(x, y, 0.3, 0.42), 1.8, 0.16, 500))

# ---------------------------------------------------------------- what a dying ship sounds like

def moan(x, f, bend, long):
    """Tonnes of steel under load. It sticks and slips slowly, and the hollow hull sings with it."""
    p = f * (1 + bend * np.sin(np.pi * x / long) * slow(x, 1.2, 0.5, 1) + 0.10 * slow(x, 3.5, -1, 1))
    saw = (np.cumsum(p) / SR) % 1; e = -np.diff(np.where(saw < 0.5, saw, saw - 1), prepend=0) ; e = np.where(np.abs(e) > 0.3, 1.0, 0) * rng.uniform(0.6, 1, len(x))
    e = e + 0.02 * band(len(x), 60, 900) * slow(x, 11)
    y = modes(e, [(f * m * r(0.97, 1.03) * 1.25, q, a) for m, q, a in [(1, 7, 1.1), (2.1, 9, 1.0), (3.4, 12, 0.75), (5.3, 14, 0.5), (8.2, 16, 0.28), (13, 18, 0.14)]])
    y = np.interp(np.clip(np.cumsum(1 + 0.6 * bend * np.sin(np.pi * np.clip(x / long, 0, 1)) + slow(x, 1.5, -0.12, 0.12)) / SR, 0, x[-1]), x, y)      # The hull bends, and what rings in it bends along.
    return rms(y) * np.sin(np.pi * np.clip(x / long, 0, 1)) ** 0.8 * slow(x, 5, 0.45, 1)

@sound(*many("groan", 4), sr=22050, loud=-15)
def groan(i):
    """The hull of a ship that sinks: long and deep, with bulkheads that give way."""
    long = [4.2, 5.0, 3.6, 5.4][i - 1]; x = t(long + 1.2)
    y = moan(x, [47, 62, 84, 39][i - 1], [0.5, -0.28, 0.35, 0.8][i - 1], long)
    y = y + 0.5 * np.roll(moan(x, [71, 93, 55, 118][i - 1], 0.3, long * 0.7), int(SR * 0.9))
    for k in range(5 + i): put(y, r(0.3, long * 0.9), steel(t(0.7), r(0.03, 0.12), 0.6), r(0.3, 1.0))
    for k in range(3): put(y, r(0.4, long * 0.85), sweep(t(0.8), 85, 34, 0.06) * env(t(0.8), 0.16, 0.003), r(0.8, 1.8))      # Doors.
    return soft_end(space(y, 2.6, 0.5, 700, 0.03), 0.3)

@sound(*many("snap", 3), loud=-14)
def snap(i):
    """A frame breaks: one hard report and the plates around it."""
    x = t(1.5)
    y = 1.2 * crack(x, 1.3, 0.003) + 0.9 * steel(x, r(0.12, 0.22), 1.3, 1.1) + 0.8 * sweep(x, 170, 52, 0.04) * env(x, 0.09)
    y += 0.30 * debris(x, 0.06, 0.35, 14, 800, 4500)
    return soft_end(space(fat(y, 1.8), 0.8, 0.2, 1200), 0.4)

@sound(*many("rip", 2), far=1, loud=-12)
def rip(i):
    """Her back breaks: reports run through the hull, then the plates tear from one side to the other."""
    x = t(5.0); y = np.zeros_like(x); at = 0.0
    for k in range(9):
        put(y, at, 1.1 * crack(t(0.9), 1.0, r(0.003, 0.008)) + 1.0 * sweep(t(0.9), r(120, 190), 40, 0.05) * env(t(0.9), 0.14), r(0.35, 0.8) if k else 1.0)
        at += r(0.05, 0.34)
    y += 1.1 * steel(x, 0.9, 0.8, 1.5) * np.minimum(1, x / 0.15) + 0.55 * np.roll(steel(x, 0.8, 0.5, 1.0), int(SR * 0.8)) * (x > 0.8)
    y += 0.45 * moan(x, 56, -0.4, 4.2) + 0.35 * debris(x, 0.4, 1.6, 60, 450, 3500, 1.5) + 0.3 * roll(x, 230, 1.3)
    return soft_end(space(fat(y, 1.7), 1.9, 0.26, 800))

@sound(*many("sunk", 2), far=1, loud=-11.3)
def sunk(i):
    """A ship is lost: something big goes inside her, and the hull answers."""
    x = t(6.0)
    y = blast(x, r(1.6, 1.8), 0.35, 2.8, 1.3, 0.55)
    put(y, r(0.3, 0.45), blast(t(2.0), 1.1, 0.4, 2.4, 1.1, 0.6), 0.5); put(y, r(0.8, 1.1), blast(t(1.6), 0.8, 0.4, 2.2), 0.3)
    put(y, 0.7, moan(t(5.0), [52, 44][i - 1], [0.5, -0.3][i - 1], 4.4), 0.20)
    y += 0.35 * steel(x, 0.6, 0.7) + 0.26 * debris(x, 0.4, 1.4, 45, 500, 3800, 1.3) + 0.42 * roll(x, 230, 1.6)
    return soft_end(space(punch(x, y, 0.35, 0.42), 2.2, 0.2, 600))

@sound(*many("slam", 2), far=1, loud=-12.5)
def slam(i):
    """Half a ship drops flat onto the sea: a slap as long as she is, a hollow boom, then a wall of water."""
    x = t(4.8); d = 0.05
    y = 1.3 * sweep(x, 82, 26, 0.16) * env(x, 0.5, 0.02) + bands(x, [0.8, 1, 0.9, 0.8, 0.7, 0.6, 0.5, 0.35, 0.2, 0.1], [.5, .42, .34, .28, .24, .2, .17, .14, .11, .08], [0.03, 0.028, 0.024, 0.02, 0.016, 0.014, 0.012, 0.012, 0.012, 0.012])
    y = fat(y, 2.2)
    y += 0.40 * (band(len(x), 300, 1700) + 0.7 * band(len(x), 1700, 7500)) * env(np.maximum(x - d, 0), 0.75, 0.22) * slow(x, 8, 0.5, 1)
    y += 0.20 * (band(len(x), 250, 1500) + 0.7 * band(len(x), 1500, 6500)) * np.exp(-((x - 1.9) / 0.8) ** 2) * slow(x, 7, 0.4, 1) + 0.25 * roll(x, 200, 1.0)
    return soft_end(space(y, 1.5, 0.18, 600), 0.35)

@sound(*many("splash", 3), far=1, loud=-14)
def splash(i):
    """A wreck into the water."""
    x = t(2.0); s = [1.0, 0.85, 1.2][i - 1]
    y = fat(1.1 * sweep(x, 120 / s, 36, 0.06) * env(x, 0.14 * s, 0.003) + bands(x, [.2, .5, .7, .8, .8, .8, .8, .6, .4, .2], np.array([.16, .16, .15, .15, .15, .15, .14, .13, .11, .09]) * s, [0.006] * 10), 1.6)
    y += 0.34 * (band(len(x), 700, 3000) + 0.9 * band(len(x), 3000, 10000)) * np.exp(-((x - 0.62 * s) / 0.28) ** 2) * slow(x, 14, 0.3, 1)
    for k in range(10): z = t(0.12); put(y, 0.3 + r(0, 1.1), np.sin(TAU * np.cumsum(r(300, 900) * (1 + 5 * z)) / SR) * env(z, 0.025, 0.004), r(0.03, 0.12))      # Bubbles.
    return soft_end(y, 0.4)

@sound("blow", loud=-14)
def blow(i):
    """Compressed air into the ballast tanks, and then out of the sea: a scream of air that turns into a boil."""
    x = t(4.4)
    y = (band(len(x), 1200, 6500) + 0.7 * band(len(x), 5000, 12000)) * env(x, 0.9, 0.25) * 0.7 + 0.5 * band(len(x), 200, 1100) * np.exp(-((x - 1.4) / 0.9) ** 2) * slow(x, 13, 0.25, 1)
    y += 0.7 * band(len(x), 45, 190) * np.exp(-((x - 1.1) / 0.8) ** 2) * slow(x, 9, 0.2, 1)
    for k in range(60): z = t(0.16); put(y, r(0.4, 3.4), np.sin(TAU * np.cumsum(r(120, 620) * (1 + 4 * z)) / SR) * env(z, 0.035, 0.005), r(0.1, 0.5))
    return soft_end(space(y, 0.9, 0.15, 900), 0.4)

# ---------------------------------------------------------------- guns

def gatling(rate, long, bore, whine, tail=0.5):
    """Every round is a shot of its own. At this rate the ear hears a tone with a raw edge."""
    x = t(long + tail); z = t(0.03); k = np.zeros_like(x)
    shots = [1.5 * friedlander(z, 0.0011 * bore) + band(len(z), 1200, 8000) * env(z, 0.0028 * bore, 0.0002) * 0.9 + 0.7 * band(len(z), 180, 900) * env(z, 0.006 * bore, 0.0004) for _ in range(12)]
    at = 0.0
    while at < long:
        put(k, at, shots[rng.integers(12)], r(0.78, 1.0) * min(1.0, 0.45 + at / 0.05))
        at += (1 / rate) * (1 + 0.012 * rng.standard_normal()) * (1 + 0.5 * np.exp(-at / 0.035))      # Spins up.
    y = fat(k, 2.2) + 0.05 * tone(np.full(len(x), whine) * np.minimum(1, 0.5 + x / 0.1)) * (x < long) + 0.25 * band(len(x), 60, 260) * (x < long) * np.minimum(1, x / 0.03)
    return soft_end(space(y, 0.75, 0.30, 1300, 0.02), 0.25)

@sound(*many("ciws", 2), far=1, loud=-13)
def ciws(i): return gatling(75, [0.95, 0.75][i - 1], 1.0, 620)                   # Phalanx: 4500 rounds a minute.
@sound(*many("ak", 2), far=1, loud=-12.5)
def ak(i): return peak(gatling(83, [0.85, 0.7][i - 1], 1.75, 430), 180, 5)      # AK-630: 5000 a minute with a much bigger cartridge.
@sound("m61", loud=-13)
def m61(i): return gatling(100, 0.5, 0.85, 800, 0.45)                           # In the nose of American fighters, 6000 a minute.
@sound("gsh", loud=-13)
def gsh(i): return gatling(28, 0.55, 2.2, 60, 0.45)                             # One barrel of 30 mm, 1700 a minute.

@sound(*many("gun", 3), far=2, loud=-12.5)
def gun(i):
    """Five inches: the crack of the muzzle, a chest full of air, the echo from the sea."""
    x = t(1.8)
    y = blast(x, r(0.42, 0.5), 1.5, 2.9, 1.1, 1.25)
    for d, g in [(r(0.19, 0.25), 0.2), (r(0.34, 0.44), 0.12), (r(0.6, 0.7), 0.06)]: y = y + g * np.roll(lp(y, 900), int(d * SR)) * (x > d)
    return soft_end(space(y, 1.1, 0.2, 900), 0.4)

# ---------------------------------------------------------------- rockets

def rocket(x, burn, low, high, att, snarl, fade=0.5, rate=420):
    """A solid fuel motor: noise from the jet, and in the big ones the tearing of shock waves. Duller the further up it is."""
    e = np.minimum(1, np.maximum(x, 0) / att) * np.where(x < burn, 1, np.exp(-np.maximum(x - burn, 0) / (0.1 + 0.1 * burn))) / (1 + np.maximum(x, 0) / fade)      # It is further away every moment.
    up = np.exp(-x / fade)
    y = 1.0 * band(len(x), low, low * 5) * (0.35 + 0.65 * up ** 0.5) + 0.75 * band(len(x), low * 5, high * 0.5) * up + 0.5 * band(len(x), high * 0.5, high * 2.2) * up ** 1.7
    return (y * (0.7 + 0.3 * slow(x, 24)) + snarl * crackle(x, rate) * up ** 0.7) * e

@sound(*many("asm", 2), far=1, loud=-11.5)
def asm(i):
    """Harpoon: the booster kicks it out of the canister, burns out, and a small turbojet whistles away."""
    x = t(3.3)
    y = 0.8 * crack(x, 0.8, 0.005) + 1.6 * sweep(x, 135, 44, 0.06) * env(x, 0.13) + 0.95 * rocket(x, 1.5, 95, 4200, 0.03, 0.5, 0.75)
    w = np.maximum(x - 1.35, 0)
    y += (0.16 * tone(2350 - 420 * w) + 0.10 * tone(3540 - 630 * w) + 0.22 * band(len(x), 700, 3000)) * env(w, 0.65, 0.3) * (x > 1.35) * 0.6
    return soft_end(space(fat(y, 2.0), 1.2, 0.2, 900), 0.35)

@sound(*many("roar", 2), far=1, loud=-10.5)
def roar(i):
    """Moskit: four tonnes, a rocket inside a ramjet. It screams from the first moment, then the ramjet lights with a howl."""
    x = t(4.4); j = r(0.95, 1.15)
    y = 1.1 * crack(x, 1.1, 0.007) + 2.0 * sweep(x, 115, 33, 0.09) * env(x, 0.24) + 1.2 * rocket(x, 2.7, 55, 5200, 0.04, 0.95, 1.15, 520)
    w = np.maximum(x - j, 0)
    howl = modes(band(len(x), 100, 3000), [(r(225, 245), 18, 1), (r(460, 500), 16, 0.6), (r(700, 760), 14, 0.35)])
    y += 0.65 * rms(howl) * env(w, 0.95, 0.15) * (x > j)
    put(y, j, 0.9 * sweep(t(0.6), 100, 40, 0.06) * env(t(0.6), 0.13, 0.004))
    return soft_end(space(fat(y, 2.6), 1.8, 0.24, 800), 0.35)

@sound(*many("monster", 2), far=1, loud=-9.8)
def monster(i):
    """Granit: seven tonnes out of a flooded silo. A thud from below, water and steam, then a booster that shakes the sea."""
    x = t(5.6); d = 0.22
    y = 2.0 * sweep(x, 70, 27, 0.12) * env(x, 0.32, 0.008) + 0.5 * (band(len(x), 400, 2500) + 0.6 * band(len(x), 2500, 8000)) * env(x, 0.25, 0.05)
    z = np.maximum(x - d, 0)
    y += (1.45 * rocket(z, 3.6, 36, 3600, 0.07, 1.15, 1.7, 360) + 0.7 * band(len(x), 30, 110) * env(z, 1.9, 0.08) * slow(x, 11, 0.4, 1)) * (x > d)
    put(y, d, 1.2 * crack(t(1.2), 0.8, 0.010) + 2.0 * sweep(t(1.2), 95, 28, 0.12) * env(t(1.2), 0.3))
    return soft_end(space(fat(y, 3.0), 2.4, 0.28, 650), 0.35)

@sound(*many("sam", 3), far=2, loud=-12.5)
def sam(i):
    """SM-2 out of its cell: the hatch, flame up the uptake, then it is gone before one has looked."""
    x = t(2.2)
    y = 0.9 * crack(x, 1.0, 0.004) + 1.1 * sweep(x, 160, 55, 0.05) * env(x, 0.09) + 1.0 * rocket(x, 1.15, 130, 6500, 0.018, 0.55, r(0.42, 0.55), 600)
    w = env(x, 0.16, 0.02)
    y += 0.4 * modes(band(len(x), 80, 1500) * w, [(r(150, 175), 9, 1), (r(310, 350), 9, .7), (r(480, 540), 9, .4)])      # The cell is a pipe.
    return soft_end(space(fat(y, 2.0), 1.0, 0.2, 1100), 0.4)

@sound(*many("cold", 2), far=1, loud=-12.5)
def cold(i):
    """S-300F and Kinzhal: a catapult throws it out, it hangs in the air for a moment, then the motor lights."""
    x = t(2.4); d = r(0.40, 0.48); z = np.maximum(x - d, 0)
    y = 1.5 * sweep(x, 130, 58, 0.05) * env(x, 0.11, 0.003) + 0.7 * band(len(x), 250, 2200) * env(x, 0.10, 0.006) + 0.22 * band(len(x), 1500, 7000) * env(x, 0.16, 0.02)
    y = fat(y, 1.6) * 0.75
    k = 0.8 * crack(t(1.9), 1.0, 0.004) + rocket(t(1.9), 0.9, 120, 6800, 0.014, 0.6, 0.45, 600)
    put(y, d, fat(k, 2.0), 1.0)
    return soft_end(space(y, 1.0, 0.2, 1100), 0.4)

@sound(*many("rail", 2), far=1, loud=-13)
def rail(i):
    """Uragan and Sea Sparrow from a launcher on deck: light, quick, a rattle of the rail."""
    x = t(1.6)
    y = 0.8 * crack(x, 1.3, 0.003) + 0.95 * rocket(x, 0.65, 190, 8000, 0.01, 0.4, 0.3, 700) + 0.18 * steel(x, 0.07, 1.6)
    return soft_end(space(fat(y, 1.9), 0.8, 0.2, 1300), 0.4)

@sound(*many("fox", 3), loud=-15.5)
def fox(i):
    """A radar missile from a jet, heard from afar: a crack and a rush."""
    x = t(1.1); y = 0.6 * crack(x, 1.1, 0.002) + rocket(x, 0.42, 260, 7500, 0.008, 0.3, r(0.2, 0.28), 800); return soft_end(space(y, 0.6, 0.18, 1600), 0.45)
@sound(*many("fox2", 2), loud=-14.5)
def fox2(i):
    """A heat-seeker: the growl of its seeker, then a short hard rush."""
    x = t(1.1); g = np.sign(tone(170 + 300 * x)) * (x < 0.2) * 0.3 * np.minimum(1, x / 0.02); z = t(0.9)
    y = lp(g, 2500); put(y, 0.18, 0.6 * crack(z, 1.3, 0.0016) + rocket(z, 0.3, 380, 9000, 0.004, 0.25, 0.16, 900)); return soft_end(space(y, 0.5, 0.16, 1800), 0.45)
@sound(*many("phoenix", 2), loud=-13)
def phoenix(i):
    """Half a tonne of missile: it falls, then a heavy motor."""
    x = t(2.0); y = np.zeros_like(x); z = t(1.9); put(y, 0.04, 0.7 * crack(z, 0.7, 0.004) + 0.8 * sweep(z, 115, 50, 0.07) * env(z, 0.13) + rocket(z, 1.0, 110, 4800, 0.03, 0.5, 0.6, 500)); return soft_end(space(fat(y, 1.7), 1.0, 0.2, 1100), 0.4)
@sound(*many("flare", 2), loud=-16)
def flare(i):
    """Five quick pops, each with a fizz."""
    x = t(1.1); y = np.zeros_like(x)
    for k in range(5): z = t(0.5); put(y, 0.11 * k, sweep(z, 300 + 40 * i, 120, 0.03) * env(z, 0.025) + 0.5 * band(len(z), 400, 3000) * env(z, 0.03) + 0.16 * band(len(z), 3000, 11000) * env(z, 0.14))
    return soft_end(y)
@sound(*many("chaff", 2), gain=0.7)
def chaff(i):
    """A soft thump and a metallic shimmer."""
    x = t(1.2); return soft_end(1.2 * sweep(x, 200, 60, 0.04) * env(x, 0.06) + 0.22 * band(len(x), 5000, 15000) * slow(x, 40, 0.2, 1) * env(x, 0.32, 0.03))
@sound("torp", loud=-15)
def torp(i):
    """Water rushes out of the tube, then small propellers whine away."""
    x = t(2.4); y = 1.2 * sweep(x, 90, 42, 0.1) * env(x, 0.15, 0.004) + (0.8 * band(len(x), 90, 700) + 0.35 * band(len(x), 700, 3500) * slow(x, 26, 0.2, 1)) * env(x, 0.34, 0.06)
    y += 0.20 * (tone(420 + 160 * np.minimum(x, 0.8)) + 0.5 * tone(1.5 * (420 + 160 * np.minimum(x, 0.8)))) * (0.55 + 0.45 * np.sin(TAU * 37 * x)) * np.exp(-((x - 0.95) / 0.5) ** 2); return soft_end(y)

# ---------------------------------------------------------------- what flies past

def past(x, at, near, v, sound_=343.0):
    """Something passes at the speed v, near metres away: how far it is, how much its pitch moves, from which side one hears it."""
    s = v * (x - at); d = np.sqrt(near ** 2 + s ** 2); return near / d, 1 / (1 + np.clip(v / sound_, 0, 0.85) * s / d)

@sound(*many("jet", 3), loud=-14)
def jet(i):
    """A fighter passes. Ahead of it the compressor whines, behind it the jet tears the air."""
    x = t(3.4); at = 1.15; g, f = past(x, at, [95, 130, 80][i - 1], [205, 230, 180][i - 1]); back = 1 / (1 + np.exp(-(x - at) / 0.10))
    y = 0.9 * band(len(x), 70, 420) * g * (0.25 + 0.75 * back) + 0.8 * band(len(x), 400, 2200) * g ** 1.25 * (0.35 + 0.65 * back) + 0.45 * band(len(x), 2000, 8000) * g ** 1.9
    y += 0.5 * crackle(x, 380) * g ** 1.3 * back + (0.13 * tone(f * 2500) + 0.08 * tone(f * 3730)) * g ** 1.3 * (1 - 0.7 * back)
    return soft_end(space(y * np.minimum(1, x / 0.25), 1.0, 0.12, 900), 0.35)

@sound(*many("scream", 3), far=1, loud=-12)
def scream(i):
    """A supersonic sea-skimmer passes. There is nothing to hear, then a double crack like a whip, then the roar that could not keep up."""
    x = t(2.9); d = r(0.010, 0.016)
    y = 1.5 * crack(x, 1.6, 0.0016); put(y, d, crack(t(0.6), 1.4, 0.0022), 0.85)      # Bow and tail.
    g = 1 / (1 + x / 0.22); f = 0.46 + 0.54 * np.exp(-x / 0.32)
    h = np.interp(np.cumsum(f) / SR, x, modes(band(len(x), 150, 7000), [(r(760, 900), 12, 1), (r(1250, 1500), 14, 0.9), (r(2300, 2700), 16, 0.7), (r(3600, 4200), 18, 0.4)]))
    y += 0.95 * rms(h) * g * np.exp(-x / 0.75) * np.minimum(1, x / 0.004) + 0.8 * crackle(x, 520) * g * np.exp(-x / 0.8) + 0.9 * band(len(x), 60, 480) * g ** 0.7 * np.exp(-x / 0.85) * slow(x, 20, 0.5, 1)
    return soft_end(space(fat(y, 1.9), 1.4, 0.24, 900), 0.4)

@sound(*many("whistle", 2), loud=-15)
def whistle(i):
    """A Harpoon passes low: a small turbojet and the wind on it."""
    x = t(2.3); g, f = past(x, 0.85, 45, 260); back = 1 / (1 + np.exp(-(x - 0.85) / 0.06))
    y = (0.32 * tone(f * [2100, 2350][i - 1]) + 0.18 * tone(f * [3180, 3500][i - 1])) * g ** 1.5 + 0.8 * band(len(x), 250, 1800) * g * (0.4 + 0.6 * back) + 0.5 * band(len(x), 1800, 8000) * g ** 1.8 + 0.4 * band(len(x), 80, 300) * g * back
    return soft_end(y * np.minimum(1, x / 0.2), 0.35)

@sound("cat", loud=-13.5)
def cat(i):
    """From a catapult: full burner against the hold-back, then the piston. At the end it hits the water brake."""
    x = t(5.4); go = 1.45; end = 2.95; up = np.clip((x - go) / 1.5, 0, 1); g = np.where(x < end, 1, 1 / (1 + np.maximum(x - end, 0) / 0.35))
    y = (0.8 * band(len(x), 55, 400) + 0.55 * band(len(x), 400, 2600) + 0.3 * band(len(x), 2500, 8000) + 0.6 * crackle(x, 420)) * np.minimum(1, 0.3 + x / 0.5) * g
    y += 0.45 * (band(len(x), 1800, 9000)) * (x > go) * (0.4 + 0.6 * up) * np.where(x < end, 1, np.exp(-np.maximum(x - end, 0) / 0.5)) * np.minimum(1, np.maximum(x - go, 0) / 0.04)      # Steam from the slot.
    put(y, go, 0.8 * crack(t(0.7), 0.4, 0.008) + 1.2 * sweep(t(0.7), 110, 45, 0.05) * env(t(0.7), 0.12), 1.1)
    put(y, end, 1.0 * crack(t(1.0), 0.5, 0.010) + 2.0 * sweep(t(1.0), 95, 32, 0.07) * env(t(1.0), 0.2) + 0.5 * steel(t(1.0), 0.14, 0.8), 1.5)
    return soft_end(space(fat(y, 1.7), 1.0, 0.16, 900), 0.4)

@sound("ski", loud=-13.5)
def ski(i):
    """From the ski jump: the blocks drop, two big engines alone do the work."""
    x = t(5.2); end = 3.0; g = np.where(x < end, 0.6 + 0.4 * x / end, 1 / (1 + np.maximum(x - end, 0) / 0.45))
    y = (0.95 * band(len(x), 45, 380) + 0.55 * band(len(x), 380, 2400) + 0.28 * band(len(x), 2300, 7500) + 0.75 * crackle(x, 340)) * np.minimum(1, 0.25 + x / 0.35) * g * slow(x, 18, 0.75, 1)
    put(y, 0.62, sweep(t(0.5), 130, 60, 0.04) * env(t(0.5), 0.07), 1.0)
    return soft_end(space(fat(y, 1.8), 1.0, 0.16, 900), 0.4)

@sound(*many("trap", 2), loud=-14)
def trap(i):
    """A landing: rubber and struts on steel, the wire runs out with a howl, the engines go to full power in case it missed."""
    x = t(3.0); y = np.zeros_like(x)
    put(y, 0.0, 0.9 * crack(t(0.8), 0.5, 0.006) + 1.6 * sweep(t(0.8), 120, 42, 0.05) * env(t(0.8), 0.14) + 0.6 * steel(t(0.8), 0.06, 1.2), 1.2)
    sq = modes(band(len(x), 600, 3500), [(r(880, 980), 22, 1), (r(1650, 1850), 22, .6)]); y += 0.32 * rms(sq) * env(x, 0.08, 0.004)
    w = 620 * np.exp(-x / 1.1) + 60; y += 0.26 * (tone(w) + 0.6 * tone(w * 2.01) + 0.4 * tone(w * 3.02)) * np.exp(-((x - 0.45) / 0.4) ** 2) * slow(x, 30, 0.5, 1)
    y += (0.55 * band(len(x), 70, 500) + 0.4 * band(len(x), 500, 3000) + 0.2 * band(len(x), 3000, 8000) + 0.3 * crackle(x, 300)) * np.where(x < 0.9, np.minimum(1, 0.3 + x / 0.5), np.exp(-np.maximum(x - 0.9, 0) / 0.45))
    return soft_end(space(fat(y, 1.5), 0.8, 0.14, 1000), 0.35)

# ---------------------------------------------------------------- alarms, sonar, the interface

@sound("bell_usa", loud=-18)
def bell_usa(i):
    """General quarters on an American ship: an electronic gong, again and again."""
    x = t(5.4); y = np.zeros_like(x)
    for k in range(11): z = t(0.6); put(y, 0.46 * k, sum(a * np.sin(TAU * f * z) * env(z, d, 0.004) for f, a, d in [(520, 1, .2), (782, .55, .16), (1048, .4, .11), (1570, .22, .07), (260, .35, .22)]))
    return soft_end(space(lp(fat(y, 1.6), 3200), 0.7, 0.25, 1500), 0.3)
@sound("bell_rus", loud=-19)
def bell_rus(i):
    """The loud bells of a Russian ship: one long ring, the hammer 22 times a second."""
    x = t(4.8); e = np.zeros_like(x)
    for k in range(int(4.2 * 22)): e[int((k + r(-0.06, 0.06) + 0.1) / 22 * SR)] = r(0.7, 1)
    y = modes(e, [(1180, 160, 1), (1192, 150, .7), (2350, 190, .8), (3480, 200, .5), (4710, 200, .3), (655, 70, .35)])
    return soft_end(space(lp(y, 4200), 0.6, 0.22, 1800), 0.2)

@sound("ping", gain=0.45)
def ping(i):
    """A sonar in the water: one clear tone that echoes away."""
    x = t(2.6); return soft_end(sum(a * np.sin(TAU * (1460 - 30 * d) * x) * env(x - d, 0.22, 0.004) for a, d in [(1, 0), (0.28, 0.42), (0.12, 0.9), (0.05, 1.4)]) + 0.12 * np.sin(TAU * 1462 * x) * env(x, 0.7))

def step(x, at): return (x >= at)
@sound("vampire", gain=0.5)
def vampire(i):
    """The warning everybody will learn to fear."""
    x = t(2.1); f = np.where((x % 0.7) < 0.35, 740, 520); return (np.sign(tone(f)) * 0.5 + tone(f)) * np.minimum(1, (2.1 - x) / 0.3)
@sound("torpedo", gain=0.45)
def torpedo(i):
    """Torpedo alarm: five rising whoops."""
    x = t(2.0); u = x % 0.4; f = np.where(u < 0.28, 610 + 500 * u, 0); return (tone(f) + 0.35 * np.sign(tone(f))) * (u < 0.28) * np.minimum(1, (2.0 - x) / 0.2)
@sound("contact", gain=0.4)
def contact(i): x = t(0.5); return np.sin(TAU * 1180 * x) * (x < 0.09) + np.sin(TAU * 1570 * x) * env(x - 0.12, 0.12)
@sound(*many("radio", 3), gain=0.22)
def radio(i):
    """Somebody presses the key: static, the rhythm of a few words without any voice in it, a beep."""
    x = t(1.3); w = slow(x, 7, 0, 1, 1.5) * (x > 0.12) * (x < 1.05)
    return 0.16 * band(len(x), 400, 3200) * ((x < 0.07) | (x > 1.2)) + 0.05 * band(len(x), 400, 2600) + 0.05 * band(len(x), 500, 1600) * w + 0.5 * np.sin(TAU * 950 * x) * (x > 1.1) * (x < 1.18)
@sound("click", gain=0.35)
def click(i): x = t(0.06); return np.sin(TAU * 1500 * x) * env(x, 0.012)
@sound("deny", gain=0.3)
def deny(i): x = t(0.2); return np.sign(np.sin(TAU * 150 * x)) * env(x, 0.08)
@sound("buy", gain=0.4)
def buy(i): x = t(0.6); return sum(np.sin(TAU * f * x) * env(x - d, 0.14) for f, d in [(440, 0), (660, 0.09)])
@sound("strike", gain=0.65)
def strike(i): x = t(1.6); return fat(sum((np.sin(TAU * f * x) + 0.4 * np.sin(2 * TAU * f * x)) * env(x - d, 0.4, 0.01) for f, d in [(196, 0), (294, 0.14), (392, 0.28)]) + 0.5 * sweep(x, 110, 45, 0.1) * env(x, 0.4), 1.6)
@sound("defcon", gain=0.6)
def defcon(i): x = t(2.4); return fat(sum(np.sin(TAU * f * x) for f in (110, 164.8, 220.5)) * env(x, 0.9, 0.05) + 0.12 * band(len(x), 40, 400) * env(x, 0.5), 1.8)

# ---------------------------------------------------------------- weather and sea, most of it without end

@sound(*many("thunder", 3), sr=22050, loud=-14)
def thunder(i):
    """Far away: a tear, then it rolls over the sea."""
    x = t(6.5); y = 0.35 * band(len(x), 120, 1500) * env(x, 0.3, 0.03) * slow(x, 25, 0.2, 1) + roll(x, [210, 170, 260][i - 1], 1.7, 0.12)
    for k in range(4): put(y, r(0.1, 2.6), roll(t(3), 180, 0.5, 0.08), r(0.5, 1.0))
    return soft_end(space(y, 2.5, 0.4, 400, 0.1), 0.35)

@sound("rain", gain=0.5, loop=True)
def rain(i):
    """Rain on the sea."""
    x = t(7.0); return seam(0.5 * band(len(x), 2500, 12000) + 0.9 * band(len(x), 300, 1600) * slow(x, 2, 0.8, 1), 1.0)
@sound("sea", sr=22050, gain=0.5, loop=True)
def sea(i):
    """Low over the water: waves that come and go, foam that hisses."""
    x = t(13.0); y = 0.6 * band(len(x), 60, 350) * slow(x, 0.7, 0.45, 1) + 0.35 * band(len(x), 300, 1500) * slow(x, 0.9, 0.2, 1)
    for k in range(9):
        at = 1.3 * k + r(0, 0.8); w = t(2.6); put(y, at, (0.5 * band(len(w), 350, 1800) * env(w, 0.6, 0.5) + 0.32 * band(len(w), 1800, 8000) * env(np.maximum(w - 0.25, 0), 0.7, 0.4)), r(0.4, 1))
    return seam(y, 2.0)
@sound("wind", sr=22050, gain=0.5, loop=True)
def wind(i):
    """High above: hardly more than air."""
    x = t(12.0); g = slow(x, 0.6, 0.35, 1); return seam(0.8 * band(len(x), 70, 320) * g + 0.35 * band(len(x), 280, 900) * g ** 2 + 0.06 * band(len(x), 900, 3000) * g ** 2, 2.0)
@sound("gale", sr=22050, gain=0.5, loop=True)
def gale(i):
    """A storm: gusts that howl in the rigging, heavy seas below."""
    x = t(13.0); g = slow(x, 0.9, 0.25, 1, 1.4); f = 330 + 260 * g; h = rms(band(len(x), 5, 30) * tone(f) + 0.6 * band(len(x), 5, 30) * tone(f * 1.52))
    return seam(0.9 * band(len(x), 45, 260) * slow(x, 0.8, 0.4, 1) + 0.6 * band(len(x), 250, 1400) * g + 0.20 * h * g ** 2 + 0.16 * band(len(x), 1400, 6000) * g, 2.0)
@sound("fire", sr=22050, gain=0.6, loop=True)
def fire(i):
    """A ship on fire: a low breath, and everything on it that bursts."""
    x = t(9.0); y = 0.5 * band(len(x), 45, 260) * slow(x, 4, 0.35, 1) + 0.22 * band(len(x), 250, 1500) * slow(x, 7, 0.25, 1) + 0.12 * crackle(x, 90, 0.0007)
    for k in range(130): z = t(0.05); put(y, r(0, 8.9), band(len(z), r(700, 1800), r(2500, 9000)) * env(z, r(0.002, 0.009), 0.0004), r(0.1, 1) ** 2 * 1.3)
    for k in range(7): put(y, r(0, 8), steel(t(0.8), 0.06, 0.8), r(0.1, 0.3))
    return seam(y, 1.0)
@sound("rotor", sr=22050, gain=0.6, loop=True)
def rotor(i):
    """A helicopter: four blades that slap the air 17 times a second, the turbine above it. The beat fits the loop."""
    n = 48; x = t(n / 17.0); u = (x * 17) % 1; s = np.exp(-((u - 0.3) / 0.085) ** 2) - 0.6 * np.exp(-((u - 0.47) / 0.10) ** 2)
    w = band(len(x) + SR // 2, 250, 2600); k = SR // 2; w[:k] = w[:k] * np.sqrt(np.linspace(0, 1, k)) + w[-k:] * np.sqrt(np.linspace(1, 0, k)); w = w[:-k]      # Noise in step.
    c = lambda f: np.round(f * x[-1]) / (len(x) / SR)
    return 1.2 * s * (1 + 0.15 * np.cos(TAU * x * 17 / 4)) + 0.55 * w * (0.25 + np.exp(-((u - 0.36) / 0.14) ** 2)) + 0.05 * np.sin(TAU * c(1900) * x) + 0.03 * np.sin(TAU * c(2870) * x)


if __name__ == "__main__":
    for name, (f, i, far, sr, gain, loud, loop) in ALL.items():
        if sys.argv[1:] and name.rsplit("_", 1)[0] not in sys.argv[1:] and name not in sys.argv[1:]: continue
        rng = np.random.default_rng(zlib.crc32(name.encode()))
        y = f(i)
        write(name, y, sr, gain, loud, loop)
        if far: write(f"far_{name}", from_far(y), 22050, gain, loud - 1.0, False)
        print(name, flush=True)
