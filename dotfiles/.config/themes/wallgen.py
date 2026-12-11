#!/usr/bin/env python3
"""Default wallpapers of LWTS: one soft aurora per palette family (dark + light), 3840x2160, painted from the theme's own colours: a few huge, very
smooth light blobs on the surface colour, nothing else (no pattern). Dithered (triangular noise of ~+-1.4 levels, a little more than one level so it
survives the screen scaling) so a smooth dark gradient shows no steps on an 8-bit panel.
Written to ~/.local/share/lwts/wallpapers/<family>/<theme>.png.   usage: wallgen.py [<family> ...]    (default: all)"""
import os, sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path.home() / ".config/themes"))
import theme as T

OUT = Path.home() / ".local/share/lwts/wallpapers"
W, H = 3840, 2160
DITHER = 1.4
# per family: three blobs (centre x, centre y, radius as a share of the width) for primary / tertiary / secondary; each family has its own composition
LAYOUT = {
    "amber":     [(0.78, 0.30, 0.55), (0.18, 0.88, 0.50), (0.45, 0.60, 0.38)],
    "amethyst":  [(0.22, 0.25, 0.58), (0.85, 0.75, 0.52), (0.55, 0.45, 0.34)],
    "garnet":    [(0.82, 0.78, 0.56), (0.15, 0.30, 0.46), (0.50, 0.12, 0.36)],
    "malachite": [(0.30, 0.78, 0.58), (0.88, 0.22, 0.48), (0.60, 0.55, 0.36)],
    "moonstone": [(0.70, 0.25, 0.60), (0.20, 0.80, 0.52), (0.50, 0.50, 0.40)],
    "sapphire":  [(0.20, 0.20, 0.60), (0.80, 0.85, 0.54), (0.62, 0.38, 0.36)],
}


def hexrgb(h):
    h = h.lstrip("#")[-6:]
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def colours(tid):
    d = T.render_data(tid)
    c = lambda k: d["colors"][k]["default"]["color"]
    return c("surface"), c("primary"), c("tertiary"), c("secondary"), c("primary_container"), bool(d["is_dark_mode"])


def draw(family, tid):
    surface, primary, tertiary, secondary, container, dark = colours(tid)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    img = np.empty((H, W, 3), np.float32)
    img[:] = hexrgb(surface)
    # a wide wash of the container colour first (depth), then the three blobs
    wash = np.exp(-(((xx / W - 0.5) ** 2) + ((yy / H - 0.55) ** 2)) / 0.32)[..., None] * (0.40 if dark else 0.35)
    img = img * (1 - wash) + hexrgb(container) * wash
    strengths = (0.24, 0.17, 0.12) if dark else (0.20, 0.15, 0.10)
    for (bx, by, br), col, k in zip(LAYOUT[family], (primary, tertiary, secondary), strengths):
        d2 = ((xx - bx * W) ** 2 + (yy - by * H) ** 2) / (br * W) ** 2
        a = (k * np.exp(-d2 * 2.2))[..., None]   # gaussian: no edge anywhere
        img = img * (1 - a) + hexrgb(col) * a
    if dark:   # a very light vignette keeps the corners quiet
        v = 1 - 0.16 * np.clip(np.hypot(xx / W - 0.5, yy / H - 0.5) / 0.75, 0, 1) ** 2
        img *= v[..., None]
    rng = np.random.default_rng(2026)
    n = (rng.random((H, W), dtype=np.float32) + rng.random((H, W), dtype=np.float32) - 1.0) * DITHER   # triangular, the same on R G B
    return Image.fromarray(np.clip(np.floor(img + 0.5 + n[..., None]), 0, 255).astype(np.uint8))


def main():
    try:
        os.nice(10)
    except OSError:
        pass
    fams = [a for a in sys.argv[1:] if not a.startswith("--")] or list(LAYOUT)
    for tid, _label, _mode in T.all_themes():
        fam = tid.rsplit("-", 1)[0]
        if fam not in fams:
            continue
        f = OUT / fam / f"{tid}.png"
        f.parent.mkdir(parents=True, exist_ok=True)
        tmp = f.with_name(f".{f.stem}.{os.getpid()}.tmp.png")
        draw(fam, tid).save(tmp, compress_level=6)
        os.replace(tmp, f)
        print(f"{tid:20s} {os.path.getsize(f) // 1024} KB")


if __name__ == "__main__":
    main()
