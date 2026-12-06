"""Cuts the trailer from build/trailer/*.mp4, the radio lines (vo/) and comm boxes (comm/) into build/trailer/trailer.mp4.
python3 qa/trailer_cut.py        Needs qa/trailer.py, qa/trailer_vo.py and qa/trailer_comm.py first."""
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "build/trailer"
TMP = SRC / "cut"; TMP.mkdir(exist_ok=True)
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FPS = 60
V = ["-c:v", "libx264", "-crf", "16", "-preset", "medium", "-pix_fmt", "yuv420p", "-r", str(FPS)]
A = ["-c:a", "aac", "-b:a", "256k", "-ar", "48000", "-ac", "2"]


def run(*a):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *map(str, a)], check=True)


def text(t: str, size=84, y="h*0.55", fade_in=0.15, dur=3.0) -> str:
    """A big line in the lower third that fades in and out."""
    t = t.replace(":", r"\:").replace("'", "’")
    alpha = f"if(lt(t,{fade_in}),t/{fade_in},if(gt(t,{dur - 0.25}),max(0,({dur}-t)/0.25),1))"
    return (f"drawtext=fontfile={BOLD}:text='{t}':fontsize={size}:fontcolor=white:x=(w-text_w)/2:y={y}:"
            f"shadowcolor=black@0.8:shadowx=4:shadowy=4:alpha='{alpha}'")


segments = []        # (file, start, length, filter or "")


def clip(name, start, length, overlay=""):
    segments.append((SRC / f"{name}.mp4", start, length, overlay))


def card(lines, length):
    segments.append((None, 0, length, lines))


# 1. Where and when.
card([("NORWEGIAN SEA, 1998", 54, "(h-text_h)/2")], 3.0)
# 2. Two decks.
clip("tg_usa", 1.6, 5.4)
clip("tg_rus", 1.6, 5.4)
# 3. The duel, up to the moment they meet.
DUEL_LEN = 30.45
clip("tg_duel", 0.0, DUEL_LEN)
# 4. One black beat.
card([], 1.0)
# 5. The madness.
clip("strike_rus", 0.6, 3.2, text("PRESS R. PLAN THE STRIKE.", dur=3.2))
clip("launches", 5.0, 3.0, text("PRESS R AGAIN.", dur=3.0))
clip("ai_stack", 32.2, 4.2, text("IT ALL ARRIVES AT ONCE.", dur=4.2))
clip("reel", 9.0, 2.8)
clip("oscarfire", 5.5, 3.2)
clip("magazine", 15.8, 3.0)
clip("reel", 29.0, 2.8)
clip("sink", 16.8, 3.4, text("SINK THEIR CARRIER.", dur=3.4))
clip("deckhit", 4.0, 2.6)
clip("reel", 61.0, 3.0)
clip("menu", 0.3, 3.6, text("1V1 QUICK MATCH AGAINST HUMANS", size=72, dur=3.6))
# 6. The end card.
END_LEN = 6.5

parts = []
for i, (src, start, length, extra) in enumerate(segments):
    out = TMP / f"s{i:02d}.mp4"
    parts.append(out)
    if out.exists():
        continue
    if src is None:
        f = ",".join(text(t, size=s, y=y, dur=length) for t, s, y in extra) or "null"
        run("-f", "lavfi", "-i", f"color=black:s=1920x1080:r={FPS}:d={length}", "-f", "lavfi", "-i", f"anullsrc=r=48000:cl=stereo",
            "-t", length, "-vf", f, *V, *A, "-shortest", out)
    else:
        f = f"scale=1920:1080,fps={FPS}" + ("," + extra if extra else "")
        run("-ss", start, "-t", length, "-i", src, "-vf", f, "-af", f"afade=t=in:d=0.05,afade=t=out:st={length - 0.08}:d=0.08", *V, *A, out)

# End card: the cover over a blurred copy of itself.
cover = ROOT / "art/itch/cover_big.png"
end_png = TMP / "end.png"
subprocess.run(["magick", cover, "-resize", "1920x1080^", "-gravity", "center", "-extent", "1920x1080", "-blur", "0x18", "-fill", "black", "-colorize", "78%",
                "(", cover, "-resize", "x820", ")", "-gravity", "north", "-geometry", "+0+50", "-composite",
                "-font", BOLD, "-pointsize", "40", "-fill", "white", "-gravity", "south", "-annotate", "+0+118", "FREE  ·  IN YOUR BROWSER  ·  WINDOWS  ·  LINUX  ·  MACOS",
                "-pointsize", "44", "-fill", "#7fe3cf", "-annotate", "+0+54", "hexperienced.itch.io/vampire-inbound", end_png], check=True)
end = TMP / "end.mp4"
if not end.exists(): run("-loop", 1, "-framerate", FPS, "-t", END_LEN, "-i", end_png, "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo",
    "-vf", f"fade=t=in:d=0.6,fade=t=out:st={END_LEN - 0.8}:d=0.8", "-t", END_LEN, *V, *A, end)
parts.append(end)

N_INTRO = 5        # Card, two decks, the duel, the black beat: the part with radio boxes.


def concat(name, files):
    (TMP / f"{name}.txt").write_text("".join(f"file '{p}'\n" for p in files))
    out = TMP / f"{name}.mp4"
    run("-f", "concat", "-safe", 0, "-i", TMP / f"{name}.txt", "-c", "copy", out)
    return out


def length(p):
    return float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", p], capture_output=True, text=True).stdout)


intro = concat("intro", parts[:N_INTRO])
rest = concat("rest", parts[N_INTRO:])
DUEL_AT = sum(length(p) for p in parts[:3])
MAD_AT = length(intro)

# Radio: (line, seconds after the duel starts). The Tomcat speaks bottom left, the Su-33 top right.
RADIO = [("rio_bandit", -3.4), ("pilot_fox3", 0.25), ("ivan_lit", 1.4), ("ivan_notch", 4.0), ("rio_trashed", 4.8), ("pilot_shit", 7.0),
         ("pilot_merged", 7.6), ("ivan_pusk", 8.7), ("rio_flares", 10.4), ("ivan_cyka", 14.6), ("rio_jink", 16.4), ("ivan_davai", 17.4),
         ("rio_head", 21.4), ("pilot_here", 25.6), ("pilot_guns", 28.3)]
side = lambda n: "ivan" if n.startswith("ivan") else "us"

# Pass 1, video: the boxes over the intro only.
inputs = ["-i", intro]
graph = []
v = "[0:v]"
for k, (name, rel) in enumerate(RADIO):
    at = DUEL_AT + rel
    later = [DUEL_AT + r for n, r in RADIO if side(n) == side(name) and DUEL_AT + r > at]
    until = min(later) if later else at + 30
    inputs += ["-i", SRC / "comm" / f"{name}.mov"]
    x, y = ("1040", "60") if side(name) == "ivan" else ("60", "888")
    graph.append(f"[{k + 1}:v]fps={FPS},format=yuva420p,setpts=PTS-STARTPTS+{at:.3f}/TB[c{k}]")
    graph.append(f"{v}[c{k}]overlay={x}:{y}:eof_action=pass:repeatlast=0:enable='between(t,{at:.3f},{until:.3f})'[v{k}]")
    v = f"[v{k}]"
boxed = TMP / "intro_boxed.mp4"
run(*inputs, "-filter_complex", ";".join(graph), "-map", v, "-map", "0:a", *V, "-c:a", "copy", boxed)
body = concat("body", [boxed, rest])
total = length(body)

# Pass 2, sound: game, radio and music over the finished picture.
inputs = ["-i", body, "-i", ROOT / "assets/music/calm.ogg", "-i", ROOT / "assets/music/hot.ogg"]
mix = ["[0:a]volume=1.0[ga]"]
labels = ["[ga]"]
for k, (name, rel) in enumerate(RADIO):
    ms = int((DUEL_AT + rel) * 1000)
    inputs += ["-i", SRC / "vo" / f"{name}.wav"]
    mix.append(f"[{k + 3}:a]aformat=sample_rates=48000:channel_layouts=stereo,volume=2.0,adelay={ms}|{ms}[r{k}]")
    labels.append(f"[r{k}]")
# Music: the calm layer under the launches and the duel, the hot one from the first cut of the madness on.
mix.append(f"[1:a]aformat=sample_rates=48000:channel_layouts=stereo,atrim=0:{MAD_AT - 0.9:.2f},volume=0.32,afade=t=in:d=2.5,afade=t=out:st={MAD_AT - 2.0:.2f}:d=1.1[calm]")
hot_len = total - MAD_AT
mix.append(f"[2:a]aformat=sample_rates=48000:channel_layouts=stereo,atrim=0:{hot_len:.2f},volume=0.62,afade=t=out:st={hot_len - 2.5:.2f}:d=2.5,"
           f"adelay={int(MAD_AT * 1000)}|{int(MAD_AT * 1000)}[hot]")
labels += ["[calm]", "[hot]"]
mix.append(f"{''.join(labels)}amix=inputs={len(labels)}:normalize=0:duration=first,alimiter=limit=0.95[a]")
run(*inputs, "-filter_complex", ";".join(mix), "-map", "0:v", "-map", "[a]", "-c:v", "copy", *A, "-movflags", "+faststart", SRC / "trailer.mp4")
print(f"trailer {total:.1f}s  duel at {DUEL_AT:.1f}s  madness at {MAD_AT:.1f}s")
