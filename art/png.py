"""Reads and writes pictures through ffmpeg, so no extra Python packages are needed."""
import subprocess, struct
import numpy as np
def load(p):
    w, h = struct.unpack(">II", open(p, "rb").read(24)[16:])
    return np.frombuffer(subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(p), "-f", "rawvideo", "-pix_fmt", "rgba", "-"], capture_output=True, check=True).stdout, np.uint8).reshape(h, w, 4).copy()
def save(p, a):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", f"{a.shape[1]}x{a.shape[0]}", "-i", "-", str(p)], input=a.astype(np.uint8).tobytes(), check=True)
def over(dst, src, x, y):
    h = min(src.shape[0], dst.shape[0] - y); w = min(src.shape[1], dst.shape[1] - x)
    if h <= 0 or w <= 0: return
    s = src[:h, :w].astype(float); d = dst[y:y + h, x:x + w].astype(float); a = s[..., 3:] / 255
    d[..., :3] = s[..., :3] * a + d[..., :3] * (1 - a); d[..., 3] = np.maximum(d[..., 3], s[..., 3]); dst[y:y + h, x:x + w] = d
