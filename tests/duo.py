"""Several real games play against each other on this computer. Compares their battles.
python3 tests/duo.py [plain|pause|crash|spoil|many|find] [secs]"""
import os, re, subprocess, sys, time

what = sys.argv[1] if len(sys.argv) > 1 else "plain"
secs = sys.argv[2] if len(sys.argv) > 2 else "40"
out = "build/tmp/duo"
os.makedirs(out, exist_ok=True)


def run(role, **a):
    home = os.path.abspath(f"{out}/{role}{a.get('name', '')}")
    os.makedirs(home, exist_ok=True)
    env = {**os.environ, "PULSE_SERVER": "/nonexistent", "XDG_DATA_HOME": home}
    log = open(f"{home}.log", "w")
    cmd = ["timeout", str(int(secs) * 3 + 120), "godot", "--resolution", "1600x900", "res://tests/duo.tscn", "--", f"--role={role}", f"--out={out}"] + [f"--{k}={v}" for k, v in a.items()]
    return subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, env=env), f"{home}.log"


games = []
if what == "many":
    games = [run("host", secs=secs, size=2, guests=2)] + [run("guest", secs=secs, name=n) for n in ("Ben", "Carla")]
elif what == "crash":
    games = [run("host", secs=int(secs) * 2 + 60), run("guest", secs=int(secs) // 2, then="crash")]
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
    bad += len([l for l in errors if "SCRIPT" in l])
    prints.append(dict(re.findall(r"tick (\d+) print (-?\d+)", t)))
for i, p in enumerate(prints[1:]):
    both = [k for k in prints[0] if k in p]
    off = [k for k in both if prints[0][k] != p[k]]
    print(f"guest {i + 1}: {len(both)} ticks compared, {len(off)} differ {off[:3]}")
    bad += len(off) + (len(both) < 3)
print("All good" if not bad else "FAILED")
