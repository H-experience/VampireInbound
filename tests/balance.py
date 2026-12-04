"""AI battles in parallel, USA level first, then fleets on each side if more than one.   python3 tests/balance.py 60 "normal normal" "passive easy" "hard hard 4" """
import re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent; W = 11
n = int(sys.argv[1]); per = 4; jobs = [(m, k) for m in sys.argv[2:] for k in range(0, n, per)]
def run(j):
    a, b, size = (j[0] + " 1").split()[:3]
    o = subprocess.run(["godot", "--headless", "--path", ROOT, "res://tests/run_tests.tscn", "--", f"--bots={min(per, n - j[1])}", f"--a={a}", f"--b={b}", f"--from={j[1]}", f"--size={size}"], capture_output=True, text=True, timeout=3000)
    if "SCRIPT ERROR" in o.stdout + o.stderr: sys.exit((o.stdout + o.stderr)[:1500])
    return j[0], re.findall(r"^  +\d+  (\w+)  ([\d.]+) min", o.stdout, re.M), re.findall(r"([\d.]+) ms a tick, the slowest ([\d.]+)", o.stdout)
res = {}; ms = {}
with ThreadPoolExecutor(W) as p:
    for m, r, s in p.map(run, jobs): res.setdefault(m, []).extend(r); ms.setdefault(m, []).extend((float(x), float(y)) for x, y in s)
for m, r in res.items():
    t = sorted(float(x[1]) for x in r); w = [x[0] for x in r]
    print(f"USA {m.split()[0]} {w.count('USA')} - {w.count('Russia')} {m.split()[1]} Russia, draws {w.count('draw')}, minutes {sum(t) / len(t):.1f} ({t[0]:.0f} to {t[-1]:.0f}), {sum(x for x, _ in ms[m]) / len(ms[m]):.1f} ms a tick, the slowest {max(y for _, y in ms[m]):.0f}", flush=True)
