"""Records the lab clips as MP4s in build/qa.   python3 qa/record.py [clip ...]"""
import re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import aside
import os
os.environ["VAMPIRE_RELAY"] = "ws://127.0.0.1:9"      # Quick match shows up, but nothing goes to the real server.

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "build/qa"; OUT.mkdir(parents=True, exist_ok=True)
(ROOT / "build/.gdignore").touch()
names = re.findall(r'"(\w+)": \[[\d.]+, "(?:usa|russia)"', (ROOT / "qa/lab.gd").read_text())
STILL = ("paused", "menu", "arsenal", "settings", "debrief", "licenses", "lobby", "career", "ladder")

# Films that the lab does not play.
FILMS = {"reel": ["res://qa/reel.tscn", "--", "--seed=501", "--mood=dusk", "--first=2", "--only=3"],
         "watch": ["res://qa/shot.tscn", "--", "--watch=1", "--size=3", "--seed=8", "--mood=day", "--at=170", f"--out={ROOT}/build/tmp/film"]}

CUT = {"watch": ["-ss", "60"]}        # The quiet start.

def frozen(raw):
    """The desktop sometimes stops drawing a covered window, and the recording stands still."""
    log = subprocess.run(["ffmpeg", "-i", raw, "-vf", "freezedetect=n=0.0003:d=1.2", "-f", "null", "-"], capture_output=True, text=True).stderr
    return "freeze_start" in log

def record(name):
    raw = OUT / f"{name}.avi"
    for _ in range(3):
        run = aside.run(["--path", ROOT, "--disable-vsync", "--resolution", "1600x900", "--write-movie", raw, "--fixed-fps", "60",
                              *FILMS.get(name, ["res://qa/lab.tscn", "--", f"--clip={name}"])], capture_output=True, text=True, timeout=1500)
        stuck = name not in STILL and name not in FILMS and frozen(raw)
        if not stuck: break
    errors = [l for l in (run.stdout + run.stderr).splitlines() if "SCRIPT ERROR" in l]
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *CUT.get(name, []), "-i", raw, "-vf", "scale=1280:720:flags=lanczos", "-c:v", "libx264", "-crf", "25",
                    "-preset", "slow", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", OUT / f"{name}.mp4"], check=True)
    raw.unlink()
    return f"{name:12} {(OUT / f'{name}.mp4').stat().st_size // 1024:6} KB  {errors[:2] or ''}{' FROZEN' if stuck else ''}"

with ThreadPoolExecutor(1) as pool:
    for line in pool.map(record, sys.argv[1:] or names): print(line, flush=True)
