"""Records lab clips in full HD for the trailer, into build/trailer.   python3 qa/trailer.py clip ...
Unlike qa/record.py nothing is scaled down, and the quality is kept high for cutting."""
import os, subprocess, sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import aside
os.environ["VAMPIRE_RELAY"] = "ws://127.0.0.1:9"      # Nothing goes to the real server.

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "build/trailer"; OUT.mkdir(parents=True, exist_ok=True)
(ROOT / "build/.gdignore").touch()
FILMS = {"reel": ["res://qa/reel.tscn", "--", "--seed=501", "--mood=dusk", "--first=2", "--only=3"]}

for name in sys.argv[1:]:
    raw = OUT / f"{name}.avi"
    run = aside.run(["--path", ROOT, "--disable-vsync", "--resolution", "1920x1080", "--write-movie", raw, "--fixed-fps", "60",
                     *FILMS.get(name, ["res://qa/lab.tscn", "--", f"--clip={name}", *(["--hires"] if name.startswith("f_") else [])])], capture_output=True, text=True, timeout=2400)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", raw, "-c:v", "libx264", "-crf", "14", "-preset", "medium",
                    "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "256k", OUT / f"{name}.mp4"], check=True)
    raw.unlink()
    errors = [l for l in (run.stdout + run.stderr).splitlines() if "SCRIPT ERROR" in l]
    print(f"{name:12} {(OUT / f'{name}.mp4').stat().st_size // 1024:7} KB  {errors[:2] or ''}", flush=True)
