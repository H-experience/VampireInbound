"""Generates every sound in assets/sounds. Run: python3 tools/make_sounds.py"""
import wave
from pathlib import Path
import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def env(x, decay, attack=0.001): return np.minimum(x / attack, 1) * np.exp(-x / decay)
def sweep(x, f0, f1, k): return np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-x / k)) / SR)
def noise(x, cutoff):
    n = rng.uniform(-1, 1, len(x)); a = 1 - np.exp(-2 * np.pi * cutoff / SR); y = np.empty_like(n); s = 0.0
    for i, v in enumerate(n): s += a * (v - s); y[i] = s
    return y / np.abs(y).max()
def save(name, y, gain=0.9, drive=1.5):
    y = np.tanh(y / np.abs(y).max() * drive); y = y / np.abs(y).max() * gain
    fade = min(len(y), 800); y[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype("<i2").tobytes())

for i in (1, 2, 3):  # Big anti-ship missile leaving its tube: thump, roar, fading away.
    x = t(1.9); save(f"asm_{i}", 0.9 * sweep(x, 130, 40, 0.06) * env(x, 0.12) + (noise(x, 900 + 250 * i) + 0.5 * noise(x, 4000)) * env(x, 0.5, 0.05), drive=2)
for i in (1, 2, 3):  # SAM: sharper and shorter.
    x = t(0.9); save(f"sam_{i}", (noise(x, 2600 + 500 * i) + 0.4 * noise(x, 9000)) * env(x, 0.2, 0.012), gain=0.7)
for i in (1, 2, 3):  # Missile stopped in the air.
    x = t(0.8); save(f"pop_{i}", sweep(x, 240, 45, 0.04) * env(x, 0.1) + 0.8 * noise(x, 1800 + 400 * i) * env(x, 0.14), gain=0.75, drive=2.2)
for i in (1, 2, 3):  # Hit on a ship: low punch, tearing steel, long tail.
    x = t(2.0); tear = noise(x, 2600) * (noise(x, 60) > 0.1)
    save(f"hit_{i}", 1.4 * sweep(x, 170 + 20 * i, 30, 0.09) * env(x, 0.32) + noise(x, 900) * env(x, 0.5) + 0.6 * tear * env(x, 0.18) + 0.5 * noise(x, 7000) * env(x, 0.03), drive=3)
x = t(4.5); save("sunk", 1.4 * sweep(x, 120, 22, 0.3) * env(x, 1.0) + noise(x, 500) * env(x, 1.5) + 0.6 * noise(x, 3000) * env(x, 0.2)
     + 0.5 * np.sin(2 * np.pi * np.cumsum(75 + 25 * noise(x, 4)) / SR) * env(x, 1.8, 0.8), drive=3)
x = t(0.5); save("ciws", (noise(x, 5000) + 0.7 * noise(x, 700)) * (0.35 + 0.65 * (np.sin(2 * np.pi * 74 * x) > 0)) * np.minimum(1, np.minimum(x / 0.02, (0.5 - x) / 0.1)), gain=0.6, drive=2.5)
x = t(2.4); save("jet", (noise(x, 1400) + 0.5 * noise(x, 5000)) * np.exp(-((x - 0.7) / 0.55) ** 2) + 0.12 * np.sin(2 * np.pi * np.cumsum(900 - 260 * x) / SR) * np.exp(-((x - 0.7) / 0.5) ** 2), gain=0.55)
x = t(0.35); noise(x, 3000)  # An old sound was here; this keeps the random numbers of the later ones the same.
x = t(2.1); f = np.where((x % 0.7) < 0.35, 740, 520)  # The warning everybody will learn to fear.
save("vampire", (np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.5 + np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.minimum(1, (2.1 - x) / 0.3), gain=0.5, drive=1)
x = t(0.5); save("contact", (np.sin(2 * np.pi * 1180 * x) * (x < 0.09) + np.sin(2 * np.pi * 1570 * x) * (x > 0.12) * env(np.maximum(x - 0.12, 0), 0.12)), gain=0.4, drive=1)
x = t(1.3); save("radio", (noise(x, 3500) - noise(x, 700)) * 0.5 * ((x < 0.07) | (x > 1.2)) + noise(x, 2500) * 0.12 + 0.5 * np.sin(2 * np.pi * 950 * x) * (x > 1.1) * (x < 1.18), gain=0.22, drive=1)
x = t(0.06); save("click", np.sin(2 * np.pi * 1500 * x) * env(x, 0.012), gain=0.35, drive=1)
x = t(0.2); save("deny", np.sign(np.sin(2 * np.pi * 150 * x)) * env(x, 0.08), gain=0.3, drive=1)
x = t(0.6); save("buy", sum(np.sin(2 * np.pi * f * x) * env(np.maximum(x - d, 0), 0.14) * (x >= d) for f, d in [(440, 0), (660, 0.09)]), gain=0.4, drive=1)
x = t(1.6); save("strike", sum((np.sin(2 * np.pi * f * x) + 0.4 * np.sin(4 * np.pi * f * x)) * env(np.maximum(x - d, 0), 0.4, 0.01) * (x >= d) for f, d in [(196, 0), (294, 0.14), (392, 0.28)]) + 0.5 * sweep(x, 110, 45, 0.1) * env(x, 0.4), gain=0.65, drive=1.6)
x = t(2.4); save("defcon", sum(np.sin(2 * np.pi * f * x) for f in (110, 164.8, 220.5)) * env(x, 0.9, 0.05) + 0.3 * noise(x, 400) * env(x, 0.5), gain=0.6, drive=1.8)

for i in (1, 2, 3):  # Radar missile off the rail: a crack and a rush.
    x = t(0.8); save(f"fox_{i}", noise(x, 7000) * env(x, 0.015) + (noise(x, 3600 + 500 * i) * (0.6 + 0.4 * sweep(x, 500, 180, 0.2))) * env(x, 0.17, 0.01), gain=0.6)
for i in (1, 2):  # Heat-seeker: the growl of its seeker, then a short hard rush.
    x = t(0.75); g = np.sign(np.sin(2 * np.pi * np.cumsum(170 + 60 * x / 0.2) / SR)) * (x < 0.2) * 0.35; y = np.maximum(x - 0.18, 0)
    save(f"fox2_{i}", noise(x, 1500) * 0 + g * np.minimum(1, x / 0.02) + (x > 0.18) * (noise(x, 5200 + 900 * i) + 0.5 * noise(x, 1500)) * env(y, 0.12, 0.004), gain=0.6)
x = t(1.7); save("phoenix", 0.5 * sweep(x, 110, 50, 0.1) * env(x, 0.15) + (noise(x, 1900) + 0.5 * noise(x, 6000)) * env(np.maximum(x - 0.12, 0), 0.5, 0.06), gain=0.7, drive=2)
for i in (1, 2):  # Flares: five quick pops, each with a fizz.
    x = t(1.1); y = np.zeros_like(x)
    for k in range(5): z = np.maximum(x - 0.11 * k, 0); y += (x >= 0.11 * k) * (sweep(x, 300 + 40 * i, 120, 0.03) * env(z, 0.025) + 0.8 * noise(x, 2500) * env(z, 0.03) + 0.25 * noise(x, 9000) * env(z, 0.16))
    save(f"flare_{i}", y, gain=0.6)
for i in (1, 2):  # Chaff: a soft thump and a metallic shimmer.
    x = t(1.2); save(f"chaff_{i}", sweep(x, 200, 60, 0.04) * env(x, 0.06) + 0.5 * (noise(x, 14000) - noise(x, 5000)) * (0.5 + 0.5 * noise(x, 45)) * env(x, 0.35, 0.03), gain=0.5)

for i in (1, 2):  # Deck gun: a hard crack, a body, an echo over the water.
    x = t(1.3); save(f"gun_{i}", 1.3 * sweep(x, 260 + 40 * i, 48, 0.03) * env(x, 0.09) + noise(x, 6000) * env(x, 0.02) + 0.7 * noise(x, 1600) * env(x, 0.12) + 0.16 * noise(x, 700) * env(np.maximum(x - 0.22, 0), 0.35) * (x > 0.22), gain=0.7, drive=2.8)
for i in (1, 2):  # A jet blows up and burns: boom, then the roar of the fall.
    x = t(2.2); save(f"fireball_{i}", 1.3 * sweep(x, 190, 36, 0.06) * env(x, 0.22) + noise(x, 2200 + 400 * i) * env(x, 0.22) + 0.45 * noise(x, 800) * (0.7 + 0.3 * noise(x, 12)) * np.exp(-((x - 0.8) / 0.6) ** 2), gain=0.8, drive=2.6)
for i in (1, 2):  # Wreck into the water.
    x = t(1.9); save(f"splash_{i}", 1.2 * sweep(x, 110, 34, 0.07) * env(x, 0.16) + noise(x, 3800 + 500 * i) * env(x, 0.4, 0.03) * 0.8 + 0.4 * noise(x, 9000) * env(x, 0.7, 0.12), gain=0.7, drive=1.8)
for i in (1, 2):  # Metal tearing: a sharp crack, then a groan with rattling pieces.
    x = t(0.9); g = np.sign(np.sin(2 * np.pi * np.cumsum(95 + 60 * i * np.exp(-x / 0.2) + 25 * noise(x, 18)) / SR)) * (0.5 + 0.5 * noise(x, 70))
    ring = sum(np.sin(2 * np.pi * f * x) * env(x, 0.09) for f in (1130 + 90 * i, 1710, 2630)); save(f"snap_{i}", 1.4 * noise(x, 6000) * env(x, 0.025) + 0.5 * noise(x, 2600) * g * env(x, 0.25) + 0.22 * ring + 0.8 * sweep(x, 160, 50, 0.04) * env(x, 0.1), gain=0.75, drive=2.4)

x = t(2.2)  # A sonar in the water: one clear tone that echoes away.
save("ping", sum(a * np.sin(2 * np.pi * (1460 - 30 * d) * x) * env(np.maximum(x - d, 0), 0.22, 0.004) * (x >= d) for a, d in [(1, 0), (0.28, 0.42), (0.12, 0.9)]) + 0.12 * np.sin(2 * np.pi * 1462 * x) * env(x, 0.7), gain=0.4, drive=1)
x = t(1.8); save("torp", 0.9 * sweep(x, 90, 45, 0.1) * env(x, 0.14) + (noise(x, 700) + 0.5 * noise(x, 2400) * (0.5 + 0.5 * noise(x, 30))) * env(x, 0.35, 0.05)  # Water rushes out of the tube, then small propellers whine away.
     + 0.22 * np.sin(2 * np.pi * np.cumsum(420 + 160 * np.minimum(x, 0.8)) / SR) * (0.6 + 0.4 * np.sin(2 * np.pi * 37 * x)) * np.exp(-((x - 0.8) / 0.45) ** 2), gain=0.6, drive=1.6)
x = t(2.0); f = np.where((x % 0.4) < 0.28, 610 + 500 * (x % 0.4), 0)  # Torpedo alarm: five rising whoops.
save("torpedo", (np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.35 * np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR))) * ((x % 0.4) < 0.28) * np.minimum(1, (2.0 - x) / 0.2), gain=0.45, drive=1)
for i in (1, 2):  # An explosion under water: dull and heavy, then tonnes of water coming down.
    x = t(3.0); save(f"deep_{i}", 1.6 * sweep(x, 85 + 12 * i, 24, 0.12) * env(x, 0.5, 0.004) + 0.8 * noise(x, 260) * env(x, 0.5) + 0.35 * (noise(x, 3000) + 0.6 * noise(x, 8000)) * np.exp(-((x - 0.9) / 0.6) ** 2), gain=0.85, drive=2.2)
for i in (1, 2):  # Thunder far away: a tear, then it rolls over the sea.
    x = t(5.0); roll = np.clip(noise(x, 5) * 1.3 + 0.35, 0, 1)
    save(f"thunder_{i}", 0.5 * noise(x, 1500) * env(x, 0.25, 0.03) + (noise(x, 160 + 40 * i) + 0.3 * noise(x, 420)) * (0.25 + roll) * env(x, 1.5, 0.12), gain=0.7, drive=1.7)
x = t(7.0); y = 0.5 * noise(x, 5000) + 0.9 * (noise(x, 1300) - noise(x, 300)) * (0.8 + 0.2 * noise(x, 2)); k = SR  # Rain on the sea, without a seam.
y[:k] = y[:k] * np.sqrt(np.linspace(0, 1, k)) + y[-k:] * np.sqrt(np.linspace(1, 0, k)); y = y[:-k] / np.abs(y).max() * 0.5
with wave.open(str(OUT / "rain.wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype("<i2").tobytes())
