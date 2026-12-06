"""Radio lines for the trailer: Piper voices through a radio filter, into build/trailer/vo/NAME.wav.
python3 qa/trailer_vo.py PIPER_BIN VOICE_DIR

Terms: US multi-service brevity (FOX THREE, NOTCH, MERGED, TRASHED, FOX TWO, FLARES, GUNS, JINK, HEAD).
Russian side as heard in published Russian pilot radio traffic (пуск, палка, засветилась, мимо прошла) and left untranslated."""
import subprocess, sys
from pathlib import Path

PIPER, VOICES = sys.argv[1], Path(sys.argv[2])
OUT = Path(__file__).resolve().parent.parent / "build/trailer/vo"; OUT.mkdir(parents=True, exist_ok=True)

PILOT = "en_US-ryan-high"      # Tomcat front seat.
RIO = "en_US-joe-medium"       # Tomcat back seat.
IVAN = "ru_RU-denis-medium"    # Su-33.

# name, voice, text, speed (lower is faster)
LINES = [
    ("rio_bandit", RIO, "Bandit, nose, twenty miles, hot.", 0.9),
    ("pilot_fox3", PILOT, "Fox three.", 0.95),
    ("ivan_lit", IVAN, "Засветился! Пуск по мне!", 0.8),
    ("ivan_notch", IVAN, "Ухожу вниз.", 0.85),
    ("rio_trashed", RIO, "Trashed. He notched it.", 0.9),
    ("pilot_shit", PILOT, "Shit.", 1.0),
    ("pilot_merged", PILOT, "Merged. Tally one.", 0.9),
    ("ivan_pusk", IVAN, "Захват. Пуск!", 0.8),
    ("rio_flares", RIO, "Missile, six o'clock! Flares, flares! Break right!", 0.8),
    ("ivan_cyka", IVAN, "Сука, мимо прошла, блядь.", 0.85),
    ("pilot_guns", PILOT, "Guns, guns!", 0.85),
    ("rio_jink", RIO, "Jink! Jink!", 0.8),
    ("rio_head", RIO, "He's coming around. Head on!", 0.85),
    ("ivan_davai", IVAN, "Ну давай, давай.", 0.9),
    ("pilot_here", PILOT, "Here we go.", 0.95),
]

# Radio: narrow band, a little crunch, squelch clicks, hiss.
RADIO = ("highpass=f=380,lowpass=f=3200,acompressor=threshold=0.08:ratio=8:attack=2:release=60,"
         "volume=2.2,alimiter=limit=0.7,aformat=sample_rates=44100:channel_layouts=mono")

for name, voice, text, speed in LINES:
    raw = OUT / f"{name}_raw.wav"
    subprocess.run([PIPER, "-m", str(VOICES / f"{voice}.onnx"), "-f", str(raw), "--length-scale", str(speed),
                    "--noise-scale", "0.75", "--sentence-silence", "0.05"], input=text, text=True, check=True, capture_output=True)
    # Click, voice with hiss under it, click.
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error",
                    "-f", "lavfi", "-i", "anoisesrc=color=white:amplitude=0.35:duration=0.05,highpass=f=1500,afade=t=out:d=0.05",
                    "-i", str(raw),
                    "-f", "lavfi", "-i", "anoisesrc=color=pink:amplitude=0.035:duration=30,highpass=f=500,lowpass=f=4000",
                    "-f", "lavfi", "-i", "anoisesrc=color=white:amplitude=0.25:duration=0.07,highpass=f=1200,afade=t=out:d=0.07",
                    "-filter_complex",
                    f"[1]{RADIO},apad=pad_dur=0.05[v];[v][2]amix=inputs=2:duration=first:normalize=0[vh];"
                    "[0]aformat=sample_rates=44100:channel_layouts=mono[c1];[3]aformat=sample_rates=44100:channel_layouts=mono[c2];"
                    "[c1][vh][c2]concat=n=3:v=0:a=1[o]",
                    "-map", "[o]", str(OUT / f"{name}.wav")], check=True)
    raw.unlink()
    print(name)
