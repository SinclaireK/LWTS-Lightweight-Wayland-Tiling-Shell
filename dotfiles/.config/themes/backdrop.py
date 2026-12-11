#!/usr/bin/env python3
"""Overview backdrop for niri, drawn by a second awww-daemon (namespace "backdrop") instead of a shell window.
One FIXED picture per theme and screen size: four soft radial blobs in the theme colours (smooth fall-off), darkened in dark themes, written ONCE to
~/.local/share/lwts/backdrops/<theme>-<W>x<H>.png and never recomputed. The picture is rendered at the screen's own size and dithered
(triangular noise of +-1 level before rounding to 8 bit), so a dark gradient shows no steps on an 8-bit panel; awww gets it 1:1 (no rescale).
usage: backdrop.py --current     set the gradient of the current theme on every output
       backdrop.py --pregen      write the pictures of ALL themes for the current outputs (nice 10, no display change)
       backdrop.py --off <surface>"""
import os, re, subprocess, sys, time
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path.home() / ".config/themes"))
import theme as T

OUT = Path.home() / ".local/share/lwts/backdrops"
# fixed layout: (centre x, centre y, radius) as shares of the screen (radius of max(w, h)); colour roles in the same order
BLOBS = [(0.14, 0.20, 0.78), (0.86, 0.26, 0.68), (0.24, 0.92, 0.72), (0.82, 0.86, 0.62)]
ROLES = ["primary", "tertiary", "secondary", "primary_container"]


def awww(*a):
    for _ in range(10):
        if subprocess.run(["awww", *a, "-n", "backdrop"], capture_output=True).returncode == 0:
            return True
        time.sleep(0.5)
    return False


def hexrgb(h):
    h = h.lstrip("#")[-6:]
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def outputs():
    q = subprocess.run(["awww", "query", "-n", "backdrop"], capture_output=True, text=True).stdout
    return [(m[0], int(m[1]), int(m[2])) for m in re.findall(r"(\S+): (\d+)x(\d+)", q)]


def colours(tid):
    d = T.render_data(tid)
    c = lambda k: d["colors"][k]["default"]["color"]
    return c("surface"), [c(r) for r in ROLES], bool(d["is_dark_mode"])


def render(w, h, surface, cols, dark):
    img = np.empty((h, w, 3), np.float32)
    img[:] = hexrgb(surface)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    big = float(max(w, h))
    for (bx, by, br), col in zip(BLOBS, cols):
        t = np.clip(1 - np.hypot(xx - bx * w, yy - by * h) / (br * big), 0, 1)
        a = (0.34 * t * t * (3 - 2 * t))[..., None]   # smoothstep: no visible edge where a blob ends
        img = img * (1 - a) + hexrgb(col) * a
    if dark:
        img *= 0.7
    rng = np.random.default_rng(12345)   # fixed: the same file every time
    noise = (rng.random((h, w), dtype=np.float32) + rng.random((h, w), dtype=np.float32) - 1.0)[..., None]   # triangular, +-1 level, the same on R G B (luma noise)
    return Image.fromarray(np.clip(np.floor(img + 0.5 + noise), 0, 255).astype(np.uint8))


def ensure(tid, w, h):
    f = OUT / f"{tid}-{w}x{h}.png"
    if not f.exists():
        OUT.mkdir(parents=True, exist_ok=True)
        surface, cols, dark = colours(tid)
        tmp = f.with_name(f".{f.stem}.{os.getpid()}.tmp.png")
        render(w, h, surface, cols, dark).save(tmp, optimize=False, compress_level=6)
        os.replace(tmp, f)   # atomic: awww may read the file at any moment
    return f


def outs_wait():
    for _ in range(10):
        o = outputs()
        if o:
            return o
        time.sleep(0.5)
    return []


def main():
    arg = sys.argv[1] if len(sys.argv) > 1 else ""
    if arg == "--off" and len(sys.argv) > 2:
        awww("clear", sys.argv[2].lstrip("#")[-6:])
    elif arg == "--current":
        tid = T.current_theme()
        for name, w, h in outs_wait():
            awww("img", str(ensure(tid, w, h)), "-o", name, "--transition-type", "fade", "--transition-duration", "0.6")
    elif arg == "--pregen":
        try:
            os.nice(10)
        except OSError:
            pass
        for name, w, h in outs_wait():
            for tid, _label, _mode in T.all_themes():
                ensure(tid, w, h)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
