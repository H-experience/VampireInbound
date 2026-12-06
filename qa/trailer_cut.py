"""Cuts the trailer from build/trailer/*.mp4, the radio lines (vo/) and comm boxes (comm/) into build/trailer/trailer.mp4.
python3 qa/trailer_cut.py        Needs qa/trailer.py, qa/trailer_vo.py and qa/trailer_comm.py first.

Two halves: a dogfight shot like a film (letterbox, warm grade, grain, the radio in the black bars),
then the game itself at full frame, with the R key and a few words that say what is happening."""
import hashlib, subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "build/trailer"
TMP = SRC / "cut"; TMP.mkdir(exist_ok=True)
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"
FPS = 60
BAR = 138          # 2.39:1 inside 1080.
V = ["-c:v", "libx264", "-crf", "16", "-preset", "medium", "-pix_fmt", "yuv420p", "-r", str(FPS)]
A = ["-c:a", "aac", "-b:a", "256k", "-ar", "48000", "-ac", "2"]
FILM = (f"eq=contrast=1.07:saturation=1.12:gamma=0.97,colorbalance=rs=0.04:gs=0.0:bs=-0.05:rh=0.03:bh=-0.03,"
        f"vignette=angle=PI/4.6,noise=alls=7:allf=t,drawbox=x=0:y=0:w=iw:h={BAR}:color=black:t=fill,"
        f"drawbox=x=0:y=ih-{BAR}:w=iw:h={BAR}:color=black:t=fill")


def run(*a):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *map(str, a)], check=True)


def esc(t: str) -> str:
    return t.replace("\\", "\\\\").replace(":", r"\:").replace("'", "’").replace("%", r"\%")


def text(t: str, dur: float, size=76, y="h*0.56", start=0.0, font=BOLD, color="white") -> str:
    """Words that fade in and out, with a shadow."""
    a = f"if(lt(t,{start}),0,if(lt(t,{start + 0.18}),(t-{start})/0.18,if(gt(t,{dur - 0.25}),max(0,({dur}-t)/0.25),1)))"
    return (f"drawtext=fontfile={font}:text='{esc(t)}':fontsize={size}:fontcolor={color}:x=(w-text_w)/2:y={y}:"
            f"shadowcolor=black@0.85:shadowx=4:shadowy=4:alpha='{a}'")


shots = []       # Each: kind (clip or card), source, start, length, filter, key (the R key pops up at this second), film look.


def clip(name, start, length, extra="", key=None, film=False):
    shots.append(dict(kind="clip", src=SRC / f"{name}.mp4", name=name, start=start, len=length, extra=extra, key=key, film=film))


def card(length, extra="", film=False):
    shots.append(dict(kind="card", name="card", start=0, len=length, extra=extra, key=None, film=film))


# ---------------------------------------------------------------- the film
card(2.6, text("NORWEGIAN SEA", 2.6, size=40, y="h*0.47", start=0.3, font=MONO, color="#d9d2bf") + "," +
     text("05:47 LOCAL", 2.6, size=30, y="h*0.53", start=0.9, font=MONO, color="#9a937f"), film=True)
INTRO = [("f_cat", 3.2, 5.5), ("f_ski", 3.0, 5.5), ("f_fox", 3.5, 8.0)]      # The user's cut: the film ends with the notch.
for n, s, l in INTRO:
    clip(n, s, l, film=True)
card(1.4)                                   # Black, and nothing to hear.
# ---------------------------------------------------------------- the game
card(2.2, text("VAMPIRE INBOUND", 2.2, size=120, y="(h-text_h)/2-20") + "," + text("1v1 carrier battles for lazy admirals", 2.2, size=38, y="h*0.58", start=0.35, color="#c9e9ff"))
clip("g_plan", 1.3, 2.7, text("PLAN THE STRIKE", 2.7, y="h*0.50", start=0.2), key=0.2)
clip("g_plan", 3.85, 4.15, text("THE SHIPS HOLD THEIR FIRE", 4.15, y="h*0.50", start=0.25), key=0.1)
clip("g_plan", 9.0, 5.6, text("UNTIL THE BOMBERS PASS", 5.6, y="h*0.50", start=0.2))
clip("g_plan", 20.0, 4.0, text("ONE WAVE", 4.0, size=96, y="h*0.50", start=0.15))
clip("g_vampire", 11.4, 4.2)
clip("g_vampire", 17.4, 3.0)
clip("deckhit", 8.5, 2.6)
clip("magazine", 15.8, 2.6)
clip("sink", 16.8, 3.2, text("SINK THEIR CARRIER", 3.2, y="h*0.50", start=0.2))
clip("oscarfire", 6.0, 2.0)
clip("night", 30.0, 2.0)
clip("reel", 29.0, 2.0)
clip("reel", 9.5, 2.0)
clip("menu", 0.3, 3.4, text("QUICK MATCH 1V1 AGAINST HUMANS", 3.4, size=64, y="h*0.47", start=0.15))
END_LEN = 6.5

# Radio: (line, shot, seconds into that shot). The Tomcat speaks in the lower bar, the Flanker in the upper one.
RADIO = [("pilot_fox3", "f_fox", 2.0), ("ivan_blyat", "f_fox", 4.6)]
VOICES = False     # Text only, like the old space sims: the user took the voices out.


def length(p):
    return float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", p], capture_output=True, text=True).stdout)


parts = []
for i, s in enumerate(shots):
    out = TMP / f"s{i:02d}_{hashlib.md5(repr(sorted((k, str(v)) for k, v in s.items())).encode()).hexdigest()[:10]}.mp4"
    parts.append(out)
    if out.exists():      # Made before with the same settings.
        continue
    f = ",".join(x for x in [s["extra"], FILM if s["film"] else ""] if x) or "null"
    if s["kind"] == "card":
        run("-f", "lavfi", "-i", f"color=black:s=1920x1080:r={FPS}:d={s['len']}", "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo",
            "-t", s["len"], "-vf", f, *V, *A, "-shortest", out)
        continue
    L = s["len"]
    vf = f"[0:v]scale=1920:1080,fps={FPS},{f}[v]"
    ins = ["-ss", s["start"], "-t", L, "-i", s["src"]]
    if s["key"] is not None:      # The R key drops in and is pressed.
        k = s["key"]
        ins += ["-loop", "1", "-t", L, "-i", TMP / "key_r.png"]
        vf = (f"[0:v]scale=1920:1080,fps={FPS},{f}[b];"
              f"[1:v]format=rgba,scale=w='220*if(lt(t,{k + 0.35}),1,if(lt(t,{k + 0.47}),0.88,1))':h=-1:eval=frame,"
              f"fade=t=in:st={k}:d=0.15:alpha=1,fade=t=out:st={L - 0.4}:d=0.3:alpha=1[k];"
              f"[b][k]overlay=x=(W-w)/2:y=H*0.25+(220-h)/2:eval=frame[v]")
    run(*ins, "-filter_complex", vf, "-map", "[v]", "-map", "0:a", "-af", f"afade=t=in:d=0.04,afade=t=out:st={L - 0.06}:d=0.06",
        *V, *A, "-t", L, out)

cover = ROOT / "art/itch/cover_big.png"
end_png = TMP / "end.png"
subprocess.run(["magick", cover, "-resize", "1920x1080^", "-gravity", "center", "-extent", "1920x1080", "-blur", "0x18", "-fill", "black", "-colorize", "78%",
                "(", cover, "-resize", "x820", ")", "-gravity", "north", "-geometry", "+0+50", "-composite",
                "-font", BOLD, "-pointsize", "40", "-fill", "white", "-gravity", "south", "-annotate", "+0+118", "FREE  ·  IN YOUR BROWSER  ·  WINDOWS  ·  LINUX  ·  MACOS",
                "-pointsize", "44", "-fill", "#7fe3cf", "-annotate", "+0+54", "hexperienced.itch.io/vampire-inbound", end_png], check=True)
end = TMP / "end.mp4"
run("-loop", 1, "-framerate", FPS, "-t", END_LEN, "-i", end_png, "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo",
    "-vf", f"fade=t=in:d=0.6,fade=t=out:st={END_LEN - 0.8}:d=0.8", "-t", END_LEN, *V, *A, end)
parts.append(end)

starts = []
at = 0.0
for p in parts:
    starts.append(at)
    at += length(p)
total = at
n_film = 1 + len(INTRO) + 1                  # The card, the film and the black.
FILM_END = starts[1 + len(INTRO)]
GAME_AT = starts[n_film]
where = {}
for s, st in zip(shots, starts):
    where.setdefault(s["name"], st)


def concat(name, files):
    (TMP / f"{name}.txt").write_text("".join(f"file '{p}'\n" for p in files))
    out = TMP / f"{name}.mp4"
    run("-f", "concat", "-safe", 0, "-i", TMP / f"{name}.txt", "-c", "copy", out)
    return out


film = concat("film", parts[:n_film])
rest = concat("rest", parts[n_film:])

# Pass 1, picture: the radio boxes in the black bars of the film.
inputs = ["-i", film]
graph = []
v = "[0:v]"
cues = []
for k, (name, shot, off) in enumerate(RADIO):
    t0 = where[shot] + off
    cues.append((name, t0))
    inputs += ["-i", SRC / "comm" / f"{name}.mov"]
    x, y = ("1060", "3") if name.startswith("ivan") else ("40", str(1080 - BAR + 3))
    graph.append(f"[{k + 1}:v]fps={FPS},format=yuva420p,setpts=PTS-STARTPTS+{t0:.3f}/TB[c{k}]")
    graph.append(f"{v}[c{k}]overlay={x}:{y}:eof_action=pass:repeatlast=0[v{k}]")
    v = f"[v{k}]"
boxed = TMP / "film_boxed.mp4"
run(*inputs, "-filter_complex", ";".join(graph), "-map", v, "-map", "0:a", *V, "-c:a", "copy", boxed)
body = concat("body", [boxed, rest])

# Pass 2, sound: the game, the radio and the music.
inputs = ["-i", body, "-i", ROOT / "assets/music/calm.ogg", "-i", ROOT / "assets/music/hot.ogg"]
mix = [f"[0:a]volume='if(lt(t,{FILM_END:.2f}),1.15,0.75)':eval=frame[ga]"]
labels = ["[ga]"]
for k, (name, t0) in enumerate(cues if VOICES else []):
    ms = int(t0 * 1000)
    inputs += ["-i", SRC / "vo" / f"{name}.wav"]
    mix.append(f"[{k + 3}:a]aformat=sample_rates=48000:channel_layouts=stereo,volume=2.2,adelay={ms}|{ms}[r{k}]")
    labels.append(f"[r{k}]")
mix.append(f"[1:a]aformat=sample_rates=48000:channel_layouts=stereo,atrim=0:{FILM_END:.2f},volume=0.30,afade=t=in:d=3,afade=t=out:st={FILM_END - 1.2:.2f}:d=1.2[calm]")
hot = total - GAME_AT
mix.append(f"[2:a]aformat=sample_rates=48000:channel_layouts=stereo,atrim=0:{hot:.2f},volume=0.7,afade=t=out:st={hot - 2.5:.2f}:d=2.5,"
           f"adelay={int(GAME_AT * 1000)}|{int(GAME_AT * 1000)}[hot]")
labels += ["[calm]", "[hot]"]
mix.append(f"{''.join(labels)}amix=inputs={len(labels)}:normalize=0:duration=first,alimiter=limit=0.95,loudnorm=I=-14:TP=-1:LRA=7,aresample=48000[a]")  # loudnorm: YouTube loudness, lifts the quiet film opening
run(*inputs, "-filter_complex", ";".join(mix), "-map", "0:v", "-map", "[a]", "-c:v", "copy", *A, "-movflags", "+faststart", SRC / "trailer.mp4")
print(f"trailer {total:.1f}s  game at {GAME_AT:.1f}s")
for (n, t0) in cues: print(f"  {n:12} {t0:6.2f}")
