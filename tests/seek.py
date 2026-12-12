"""Two real games find each other through the quick match of a relay on this computer, and play the same battle.
python3 tests/seek.py [secs] [--window] [--live] [--film]      Without --window both run headless. --live: through the real server.
--film: both in windows out of the way (tools/aside.py), side by side in build/qa/quick.mp4."""
import os, re, subprocess, sys, threading, time

secs = next((a for a in sys.argv[1:] if a.isdigit()), "30")
here = os.path.dirname(os.path.abspath(__file__))
out = os.path.join(here, "..", "build", "tmp", "seek")
os.makedirs(out, exist_ok=True)
PORT = 41396
live = "--live" in sys.argv
url = "wss://91-98-144-86.sslip.io" if live else f"ws://127.0.0.1:{PORT}"
board = os.path.abspath(f"{out}/ladder.json")
if os.path.exists(board): os.remove(board)
relay = None if live else subprocess.Popen([sys.executable, os.path.join(here, "..", "tools", "relay.py"), str(PORT), "127.0.0.1", board], stdout=subprocess.DEVNULL, env={**os.environ, "VAMPIRE_LADDER_TEST": "1"})
time.sleep(0.5)
film = "--film" in sys.argv
sys.path.insert(0, os.path.join(here, "..", "tools"))
if film:
    import aside
    for f in os.listdir(out):
        if f.endswith(".jpg"): os.remove(f"{out}/{f}")
start = time.time() + 4


class Run:
    """A game in a window of its own, through aside.run, which waits."""
    def __init__(self, args, log, env):
        def go():
            r = aside.run(args, project=os.path.join(here, ".."), capture_output=True, text=True, timeout=int(secs) + 200, env=env)
            open(log, "w").write(r.stdout + r.stderr)
            self.returncode = r.returncode
        self.returncode, self.t = 1, threading.Thread(target=go)
        self.t.start()

    def wait(self): self.t.join()


games = []
for role in ("menu", "solo"):
    home = os.path.abspath(f"{out}/{role}")
    os.makedirs(home, exist_ok=True)
    env = {**os.environ, "PULSE_SERVER": "/nonexistent", "XDG_DATA_HOME": home, "VAMPIRE_RELAY": url}
    cmd = ["timeout", str(int(secs) + 150), "godot"] + ([] if "--window" in sys.argv else ["--headless"]) + ["res://tests/seek.tscn", "--", f"--role={role}", f"--secs={secs}"]
    if film:
        games.append((Run(["--resolution", "960x540", "res://tests/seek.tscn", "--", f"--role={role}", f"--secs={secs}", f"--film={start}", f"--out={os.path.abspath(out)}"], f"{home}.log", env), f"{home}.log"))
        time.sleep(2)
        continue
    games.append((subprocess.Popen(cmd, stdout=open(f"{home}.log", "w"), stderr=subprocess.STDOUT, env=env, cwd=os.path.join(here, "..")), f"{home}.log"))
    time.sleep(1)
for p, _ in games: p.wait()
if relay: relay.terminate()
bad, prints = 0, []
for p, f in games:
    t = open(f).read()
    print("==", f, "exit", p.returncode)
    print("\n".join(l for l in t.splitlines() if l.startswith("SEEK") and " print " not in l))
    errors = [l for l in t.splitlines() if "SCRIPT ERROR" in l]
    for l in errors[:6]: print("   ", l)
    bad += len(errors) + p.returncode + ("SEEK" not in t) + (" FAIL " in t)
    prints.append(dict(re.findall(r"tick (\d+) print (-?\d+)", t)))
if not live:      # Anna gave up: both games told the server, and the ladder has it.
    import json
    got = sorted((o["n"], o["r"], o["g"], o["w"]) for o in json.load(open(board)).values()) if os.path.exists(board) else []
    ok = got == [("Anna", 980, 1, 0), ("Ben", 1020, 1, 1)]
    print("ladder", got, "ok" if ok else "WRONG")
    bad += not ok
both = [k for k in prints[0] if k in prints[1]]
off = [k for k in both if prints[0][k] != prints[1][k]]
print(f"{len(both)} ticks compared, {len(off)} differ {off[:3]}")
bad += len(off) + (len(both) < 3)
if film:          # Next to each other; a picture that is missing is the one before.
    lists = []
    for r in ("menu", "solo"):
        have = {int(f[-9:-4]) for f in os.listdir(out) if re.fullmatch(r + r"_f\d+\.jpg", f)}
        was = min(have)
        with open(f"{out}/{r}.txt", "w") as l:
            for i in range(max(have) + 1):
                was = i if i in have else was
                l.write(f"file {r}_f{was:05}.jpg\nduration 0.0333333\n")
        print(r, len(have), "pictures")
    os.makedirs(os.path.join(here, "..", "build", "qa"), exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-i", f"{out}/menu.txt", "-f", "concat", "-i", f"{out}/solo.txt", "-filter_complex",
                    "[0]scale=960:540:flags=lanczos,pad=966:540[a];[1]scale=960:540:flags=lanczos[b];[a][b]hstack=shortest=1,fps=30", "-c:v", "libx264", "-crf", "25", "-preset", "slow",
                    "-pix_fmt", "yuv420p", "-movflags", "+faststart", os.path.join(here, "..", "build", "qa", "quick.mp4")], check=True)
print("All good" if not bad else "FAILED")
sys.exit(1 if bad else 0)
