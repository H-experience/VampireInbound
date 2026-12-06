"""Comm boxes for the trailer, in the style of old space sims: a name bar and the text typing itself in.
One transparent video per radio line in build/trailer/comm/NAME.mov, as long as its voice plus a moment to read.
python3 qa/trailer_comm.py"""
import shutil, subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VO = ROOT / "build/trailer/vo"
OUT = ROOT / "build/trailer/comm"; OUT.mkdir(parents=True, exist_ok=True)
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"
FPS = 30
W, H = 820, 132

WHO = {"pilot": ("TOMCAT 101  ·  PILOT", "#4aa3ff"), "rio": ("TOMCAT 101  ·  RIO", "#4aa3ff"), "ivan": ("СУ-33  ·  БОРТ 67", "#ff5a4a")}
TEXT = {
    "rio_bandit": "Bandit, nose, twenty miles, hot.",
    "pilot_fox3": "Fox three.",
    "ivan_lit": "Засветился! Пуск по мне!",
    "ivan_notch": "Ухожу вниз.",
    "rio_trashed": "Trashed. He notched it.",
    "pilot_shit": "Shit.",
    "pilot_merged": "Merged. Tally one.",
    "ivan_pusk": "Захват. Пуск!",
    "rio_flares": "Missile, six o'clock! Flares, flares! Break right!",
    "ivan_cyka": "Сука, мимо прошла, блядь.",
    "pilot_guns": "Guns, guns!",
    "rio_jink": "Jink! Jink!",
    "rio_head": "He's coming around. Head on!",
    "ivan_davai": "Ну давай, давай.",
    "pilot_here": "Here we go.",
}


def dur(p: Path) -> float:
    return float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", p], capture_output=True, text=True).stdout)


def frame(path: Path, who: str, text: str, cursor: bool) -> None:
    name, color = WHO[who]
    subprocess.run(["magick", "-size", f"{W}x{H}", "xc:none",
                    "-fill", "rgba(4,10,16,0.86)", "-draw", f"rectangle 0,0 {W - 1},{H - 1}",
                    "-fill", "none", "-stroke", color, "-strokewidth", "2", "-draw", f"rectangle 1,1 {W - 2},{H - 2}",
                    "-fill", color, "-stroke", "none", "-draw", f"rectangle 0,0 {W - 1},30",
                    "-font", MONO, "-pointsize", "19", "-fill", "#04101a", "-annotate", "+14+22", name,
                    "-fill", "#1a2a33", "-draw", f"rectangle {W - 70},8 {W - 14},22",
                    "-pointsize", "26", "-fill", "#f1ead0", "-size", f"{W - 36}x", "-background", "none",
                    "(", "caption:" + (text + ("▌" if cursor else "")), ")", "-geometry", "+18+44", "-composite",
                    str(path)], check=True)


for key, text in TEXT.items():
    who = key.split("_")[0]
    voice = dur(VO / f"{key}.wav")
    tmp = OUT / key
    shutil.rmtree(tmp, ignore_errors=True); tmp.mkdir()
    typing = max(0.35, voice * 0.75)
    total = voice + 1.1
    n = int(total * FPS)
    last = None
    for i in range(n):
        shown = min(len(text), int(len(text) * (i / FPS) / typing))
        cursor = shown < len(text) or (i // 8) % 2 == 0
        state = (shown, cursor)
        if state != last:
            frame(tmp / f"k{shown:03d}_{int(cursor)}.png", who, text[:shown], cursor)
            last = state
        (tmp / f"f{i:04d}.png").symlink_to(f"k{shown:03d}_{int(cursor)}.png")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", str(tmp / "f%04d.png"),
                    "-c:v", "qtrle", "-pix_fmt", "argb", str(OUT / f"{key}.mov")], check=True)
    shutil.rmtree(tmp)
    print(f"{key:14} {total:.1f}s")
