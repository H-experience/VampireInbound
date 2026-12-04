"""Several real games play against each other on this computer. Compares their battles.
python3 tests/duo.py [plain|pause|crash|back|twice|alone|spoil|many|find] [secs]
back: the guest crashes and is started again.  twice: two battles in a row, the first to the end.  alone: the host closes the game."""
import os, re, subprocess, sys, time

what = sys.argv[1] if len(sys.argv) > 1 else "plain"
secs = sys.argv[2] if len(sys.argv) > 2 else "40"
out = "build/tmp/duo"
os.makedirs(out, exist_ok=True)


def run(role, part="", **a):
    home = os.path.abspath(f"{out}/{role}{a.get('name', '')}")
    os.makedirs(home, exist_ok=True)
    env = {**os.environ, "PULSE_SERVER": "/nonexistent", "XDG_DATA_HOME": home}
    log = open(f"{home}{part}.log", "w")
    cmd = ["timeout", str(int(secs) * 3 + (600 if what == "twice" else 120)), "godot", "--resolution", "1600x900", "res://tests/duo.tscn", "--", f"--role={role}", f"--out={out}"] + [f"--{k}={v}" for k, v in a.items()]
    return subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, env=env), f"{home}{part}.log"


games = []
if what == "many":
    games = [run("host", secs=secs, size=2, guests=2)] + [run("guest", secs=secs, name=n) for n in ("Ben", "Carla")]
elif what == "crash":
    games = [run("host", secs=int(secs) * 2 + 60), run("guest", secs=int(secs) // 2, then="crash")]
elif what == "back":
    games = [run("host", secs=int(secs) * 2 + 20), run("guest", secs=secs, then="crash", keep=1)]
    games[1][0].wait()
    time.sleep(2)
    games.append(run("guest", part="2", secs=15, then="back", keep=1))
elif what == "twice":
    games = [run("host", secs=secs, then=what, seed=5), run("guest", secs=secs, then=what, seed=5)]
elif what == "alone":
    games = [run("host", secs=10), run("guest", secs=10, then=what)]
else:
    games = [run("host", secs=secs), run("guest", secs=secs, then=what)]
for p, _ in games: p.wait()
prints, bad = [], 0
for _, f in games:
    t = open(f).read()
    print("==", f)
    print("\n".join(l for l in t.splitlines() if l.startswith("DUO") and " print " not in l))
    errors = [l for l in t.splitlines() if "SCRIPT ERROR" in l or l.startswith("ERROR") and "ALSA" not in l and "audio" not in l.lower() and "resources still" not in l and "status < 0" not in l]
    for l in errors[:6]: print("   ", l)
    bad += len([l for l in errors if "SCRIPT" in l]) + t.count(" FAIL ")
    bad += "DUO" not in t or "quit" not in t and "crash" not in t          # It has to get to the end.
    prints.append(dict(re.findall(r"(battle \d+ tick \d+) print (-?\d+)", t)))
for i, p in enumerate(prints[1:]):
    both = [k for k in prints[0] if k in p]
    off = [k for k in both if prints[0][k] != p[k]]
    print(f"guest {i + 1}: {len(both)} ticks compared, {len(off)} differ {off[:3]}")
    bad += (len(off) > 1 if what == "spoil" else len(off)) + (len(both) < 3)      # The spoilt one differs once, then it is repaired.
print("All good" if not bad else "FAILED")
