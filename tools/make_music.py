"""Writes the music: a cold-war synth score in D minor. Run: python3 tools/make_music.py   (needs ffmpeg)
menu: the theme. calm and hot: two layers of the battle music, same length and chords, the game fades hot in when missiles fly.
Every track is a seamless loop, because notes and reverb that run over the end are added at the start."""
import subprocess, wave
from functools import lru_cache
from pathlib import Path
import numpy as np

SR = 44100; OUT = Path(__file__).resolve().parent.parent / "assets/music"; OUT.mkdir(parents=True, exist_ok=True); rng = np.random.default_rng(3)
hz = lambda n: 440.0 * 2 ** ((n - 69) / 12)
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
def n(s): return 12 * (int(s[-1]) + 1) + NOTE[s[0]] + (1 if "#" in s else 0) - (1 if "b" in s[1:] else 0)

class Track:
    def __init__(self, bpm, bars): self.beat = 60 / bpm; self.len = int(round(bars * 4 * self.beat * SR)); self.dry = np.zeros((self.len, 2)); self.wet = np.zeros((self.len, 2))
    def add(self, y, at, vol=1.0, pan=0.0, wet=0.0):
        i = int(round(at * self.beat * SR)) % self.len; a = (pan + 1) * np.pi / 4; st = np.stack([y * np.cos(a), y * np.sin(a)], 1) * vol if y.ndim == 1 else y * vol
        while len(st):
            k = min(len(st), self.len - i); self.dry[i:i + k] += st[:k]; self.wet[i:i + k] += st[:k] * wet; st = st[k:]; i = 0
    def save(self, name, room=2.6, loud=0.16):
        t = np.arange(int(SR * room * 1.6)) / SR; f = np.fft.rfft(self.wet, axis=0); out = np.zeros_like(self.dry)
        for c in range(2):     # Reverb: decaying noise, darker towards the end, folded around the loop.
            ir = rng.normal(size=len(t)) * np.exp(-t * 6.9 / room) * np.minimum(1, t / 0.012); s = np.fft.rfft(ir); s *= 1 / (1 + (np.fft.rfftfreq(len(ir), 1 / SR) / 2600) ** 2); ir = np.fft.irfft(s, len(ir)); ir /= np.sqrt((ir ** 2).sum())
            buf = np.zeros(self.len); buf[:min(len(ir), self.len)] = ir[:self.len]; out[:, c] = np.fft.irfft(f[:, c] * np.fft.rfft(buf), self.len)
        y = self.dry + out; s = np.fft.rfft(y, axis=0); fr = np.fft.rfftfreq(self.len, 1 / SR); y = np.fft.irfft(s * (fr / np.sqrt(fr ** 2 + 28 ** 2))[:, None], self.len, axis=0)
        y *= loud / np.sqrt((y ** 2).mean()); y = np.tanh(y * 1.15) / 1.15; y *= min(1, 0.93 / np.abs(y).max()); p = OUT / f"{name}.wav"
        with wave.open(str(p), "wb") as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "libvorbis", "-q:a", "5", OUT / f"{name}.ogg"], check=True); p.unlink(); print(name, f"{self.len / SR:.1f}s", f"peak {np.abs(y).max():.2f}")

def saw(f, d, bright, sweep=None, odd=False, det=0.0):
    """A sawtooth (or square) through a low-pass filter that may move: bright(t) in Hz."""
    t = np.arange(int(SR * d)) / SR; y = np.zeros_like(t); b = np.full_like(t, bright) if sweep is None else sweep(t) * bright; top = b.max() * 3
    for k in range(1, int(min(60, max(2, top / f))) + 1, 2 if odd else 1): y += np.sin(2 * np.pi * f * (1 + det) * k * t + k * 0.7) / k / (1 + (f * k / b) ** 4)
    return y
def adsr(d, a, r): t = np.arange(int(SR * d)) / SR; return np.minimum(1, t / a) * np.minimum(1, (d - t) / r)
@lru_cache(None)
def pad(m, d, bright): L = sum(saw(hz(m), d, bright, det=x) for x in (-.0032, .0011)); R = sum(saw(hz(m), d, bright, det=x) for x in (.0034, -.0014)); e = adsr(d, d * .28, d * .32); return np.stack([L * e, R * e], 1) * 0.4
@lru_cache(None)
def bass(m, d, bright): t = np.arange(int(SR * d)) / SR; return (saw(hz(m), d, bright, lambda t: 0.25 + np.exp(-t / .09)) + 0.8 * np.sin(2 * np.pi * hz(m) * t)) * adsr(d, .004, .03) * np.exp(-t / (d * 1.6))
@lru_cache(None)
def pluck(m, d=0.5, bright=2600): t = np.arange(int(SR * d)) / SR; return saw(hz(m), d, bright, lambda t: .12 + np.exp(-t / .07), odd=True) * np.exp(-t / .16) * adsr(d, .002, .05)
@lru_cache(None)
def brass(m, d, bright=1900): return sum(saw(hz(m), d, bright, lambda t: .3 + .7 * np.minimum(1, t / .09), det=x) for x in (-.004, 0, .0037)) * adsr(d, .035, min(.2, d / 3)) * .4
@lru_cache(None)
def lead(m, d):
    t = np.arange(int(SR * d)) / SR; v = hz(m) * (1 + .006 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(1, t / .5)); ph = 2 * np.pi * np.cumsum(v) / SR; return sum(np.sin(k * ph) / k ** 1.5 * (1 if k % 2 else .55) for k in range(1, 9)) * adsr(d, .05, min(.25, d / 3))
def hpn(d, lo): t = np.arange(int(SR * d)) / SR; s = np.fft.rfft(rng.normal(size=len(t))); f = np.fft.rfftfreq(len(t), 1 / SR); y = np.fft.irfft(s * (f > lo), len(t)); return t, y / y.std() * .3
def kick(): t = np.arange(int(SR * .34)) / SR; return np.sin(2 * np.pi * np.cumsum(46 + 130 * np.exp(-t / .022)) / SR) * np.exp(-t / .12) * adsr(.34, .001, .05)
def snare(): t, y = hpn(.3, 900); return y * np.exp(-t / .08) + .5 * np.sin(2 * np.pi * 190 * t) * np.exp(-t / .05)
def hat(d=.05): t, y = hpn(d * 4, 7000); return y * np.exp(-t / d) * .6
def tom(f): t = np.arange(int(SR * .6)) / SR; return np.sin(2 * np.pi * np.cumsum(f * (1 + .5 * np.exp(-t / .05))) / SR) * np.exp(-t / .2) + .1 * rng.normal(size=len(t)) * np.exp(-t / .02)
def boom(): t = np.arange(int(SR * 2.6)) / SR; return np.sin(2 * np.pi * np.cumsum(31 + 40 * np.exp(-t / .1)) / SR) * np.exp(-t / .75) + .2 * rng.normal(size=len(t)) * np.exp(-t / .03)
def ping(): t = np.arange(int(SR * 1.6)) / SR; return np.sin(2 * np.pi * 1174.7 * t) * np.exp(-t / .22) * adsr(1.6, .004, .1)

CH = {"Dm": ("D2", ["D3", "A3", "D4", "F4"]), "Bb": ("Bb1", ["D3", "Bb3", "D4", "F4"]), "Gm": ("G1", ["D3", "G3", "Bb3", "D4"]), "A": ("A1", ["C#3", "A3", "C#4", "E4"]), "F": ("F1", ["C3", "A3", "C4", "F4"]), "C": ("C2", ["E3", "G3", "C4", "E4"]), "Eb": ("Eb2", ["Eb3", "G3", "Bb3", "Eb4"])}

def menu():
    T = Track(84, 16); prog = ["Dm", "Dm", "Bb", "Bb", "Gm", "Gm", "A", "A", "Dm", "Dm", "F", "C", "Gm", "Eb", "A", "A"]
    for b, c in enumerate(prog):
        root, notes = CH[c]; at = b * 4
        if b % 2 == 0 or prog[b - 1] != c:
            d = (8 if b + 1 < 16 and prog[b + 1] == c else 4) * T.beat * 1.15
            for x in notes: T.add(pad(n(x), d, 900), at, .16, wet=.5)
            T.add(boom(), at, .5, wet=.25)
        for k in range(8): T.add(bass(n(root), T.beat * .46, 500), at + k * .5, .30 if k % 4 == 0 else .2)
        arp = [notes[1], notes[2], notes[3], notes[2]]
        for k in range(16): T.add(pluck(n(arp[k % 4]) + (12 if k % 8 > 3 else 0)), at + k * .25, .09 + .04 * (k % 4 == 0), pan=.6 * np.sin(k * 1.1 + b), wet=.6)
    for at, x, d in [(0, "A4", 3), (3, "D5", 1), (4, "E5", 2), (6, "F5", 2), (8, "D5", 5), (13, "C5", 1), (14, "Bb4", 2), (16, "G4", 3), (19, "Bb4", 1), (20, "D5", 4), (24, "C#5", 4), (28, "E5", 4),
                     (32, "A5", 3), (35, "F5", 1), (36, "D5", 4), (40, "C5", 3), (43, "A4", 1), (44, "G4", 2), (46, "E5", 2), (48, "D5", 3), (51, "Bb4", 1), (52, "Bb4", 2), (54, "G4", 2), (56, "A4", 7)]: T.add(lead(n(x), d * T.beat), at, .13, wet=.9)
    for b in range(8, 16):
        for k in (0, 1.5, 2.5): T.add(tom(82), b * 4 + k, .22, wet=.3)
    T.save("menu", 3.2, .13)

PROG = ["Dm", "Dm", "Dm", "Dm", "Bb", "Bb", "Gm", "A", "Dm", "Dm", "F", "C", "Gm", "Bb", "A", "A"] * 2
def calm():
    T = Track(112, 32)
    for b, c in enumerate(PROG):
        root, notes = CH[c]; at = b * 4
        if b % 2 == 0:
            for x in notes[:3]: T.add(pad(n(x), 8 * T.beat * 1.2, 520), at, .2, wet=.5)
        for k in range(8): T.add(bass(n(root), T.beat * .42, 330 + 160 * np.sin(b * .4) ** 2 if k % 2 == 0 else 260), at + k * .5, .3 if k % 8 in (0, 3, 6) else .17)
        for k in range(8): T.add(hat(.025), at + k * .5 + .25, .05, pan=.4)
        if b % 4 == 0: T.add(ping(), at + 2, .12, pan=-.5, wet=1.6); T.add(kick(), at, .5)
        if b % 2 == 1:
            for k in range(6): T.add(pluck(n(notes[(k * 2) % 4]) + 12, bright=1500), at + 1 + k * .5, .07, pan=(-1) ** k * .6, wet=.9)
    for at, x, d in [(16, "F4", 3), (19, "E4", 1), (20, "D4", 4), (24, "Bb3", 4), (28, "C#4", 4), (48, "D4", 4), (52, "F4", 4), (56, "E4", 6), (80, "A4", 3), (83, "G4", 1), (84, "F4", 4), (88, "D4", 4), (92, "E4", 4)]: T.add(brass(n(x), d * T.beat, 800), at, .12, pan=.15, wet=.8)
    T.save("calm", 3.0, .10)
def hot():
    T = Track(112, 32); K, S = kick(), snare()
    for b, c in enumerate(PROG):
        root, notes = CH[c]; at = b * 4; fill = b % 8 == 7
        for k in (0, .75, 1.5, 2, 2.75): T.add(K, at + k, .62 if k in (0, 2) else .4)
        for k in (1, 3): T.add(S, at + k, .5, wet=.22)
        if fill:
            for k in range(8): T.add(tom(150 - 11 * k), at + 2 + k * .25, .34, pan=-.6 + .17 * k, wet=.25)
        for k in range(16): T.add(hat(.03 if k % 4 != 2 else .09), at + k * .25, .10 if k % 2 == 0 else .055, pan=-.3)
        for k in range(16): T.add(bass(n(root) + (12 if k % 8 in (3, 6) else 0), T.beat * .22, 1100), at + k * .25, .26 if k % 4 == 0 else .17)
        for k, d in ((0, .7), (1.5, .4), (2.5, .9)) if b % 2 == 0 else ((.5, .4), (1.5, 1.4)):
            for x in notes[1:]: T.add(brass(n(x), d * T.beat), at + k, .10, wet=.35)
        if b % 8 == 0: t, y = hpn(2.2, 3000); T.add(y * np.exp(-t / .6), at, .3, wet=.3); T.add(boom(), at, .6)
    tune = [(0, "D5", 1.5), (1.5, "E5", .5), (2, "F5", 2), (4, "A5", 3), (7, "G5", 1), (8, "F5", 1.5), (9.5, "E5", .5), (10, "D5", 2), (12, "A4", 4), (16, "Bb4", 1.5), (17.5, "C5", .5), (18, "D5", 2), (20, "F5", 3), (23, "D5", 1), (24, "G5", 2), (26, "F5", 2), (28, "E5", 2), (30, "C#5", 2),
            (32, "D5", 1), (33, "F5", 1), (34, "A5", 2), (36, "D6", 4), (40, "C6", 2), (42, "A5", 2), (44, "G5", 2), (46, "E5", 2), (48, "Bb5", 2), (50, "G5", 2), (52, "F5", 2), (54, "D5", 2), (56, "E5", 4), (60, "A5", 3)]
    for o in (64,):                  # The melody only comes the second time round.
        for at, x, d in tune: T.add(lead(n(x), d * T.beat * .95), o + at, .16, wet=.6); T.add(brass(n(x) - 12, d * T.beat * .95, 1500), o + at, .10, wet=.4)
    T.save("hot", 1.6, .15)
menu(); calm(); hot()
