#!/usr/bin/env python3
"""LWTS-Squircle: one icon theme for the whole desktop, built from KDE Breeze plus app icons from hicolor/pixmaps.

Rules (2026-12-10, user):
- source: Breeze first (`/usr/share/icons/breeze`), then the app's own icon in hicolor/pixmaps (svg, else png);
- every colour goes to its palette role by hue (greys -> on_surface), shaded by its own lightness: palette swap, not monochrome;
- app icons (svg and png) sit on one iOS squircle that fills the whole box: the plate fills transparency, the glyph keeps
  its native size and is clipped to the squircle (Claude 2026-12-11, after Haiku's version shrank/overflowed);
- everything else (places, mimetypes, devices, UI glyphs) is recoloured only, own shape, no plate;
- nothing from another palette: index.theme inherits hicolor only.

usage: icons-squircle.py <out dir>      (palette from ~/.cache/themes/current.json, re-run on every palette switch)
"""
import base64, io, json, math, os, re, shutil, subprocess, sys
import xml.etree.ElementTree as ET
from PIL import Image, ImageDraw

HOME = os.path.expanduser("~")
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HOME, ".local/share/icons/LWTS-Squircle")
BREEZE = "/usr/share/icons/breeze"
HICOLOR = ["/usr/share/icons/hicolor", "/usr/share/pixmaps", os.path.join(HOME, ".local/share/icons/hicolor")]   # last: Steam games, web apps
PLATE_CATS = {"apps"}   # the iOS form is for app icons only; files/folders/devices keep their own shape
UI_CATS = {"actions", "status", "emblems", "preferences", "categories", "places", "mimetypes", "devices"}
SIZE_ORDER = ["scalable", "48", "64", "32", "24", "22", "16"]

pal = json.load(open(os.path.join(HOME, ".cache/themes/current.json")))["colors"]
ROLE = lambda k: pal[k]["default"]["color"]
rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
PLATE_SHADE = (lambda v: None if v == "none" else float(v))(os.environ.get("LWTS_PLATE_SHADE", "-0.35"))   # plate = icon main colour shaded by this (None = neutral PLATE for all)
PLATE_ALPHA = 0.88   # plate opacity: the dock/bar shows through (user 2026-12-11)
PLATE = ROLE("surface_bright")   # fallback only: the plate takes the icon's own main colour (plate_fill)
EDGE = ROLE("outline")
NEUTRAL_RGB = rgb(ROLE("on_surface"))     # grey/black/white parts of an icon (shaded by their lightness)
# saturated colours -> the palette colour of the NEAREST hue among its terminal colours (has blue/cyan/magenta,
# unlike the M3 roles: Gruvbox had no blue role, so blue icons turned gold; user 2026-12-11: "too drastic")
TERM = json.load(open(os.path.join(HOME, ".cache/themes/current.json"))).get("term", {})
HUE_SET = [rgb(TERM[k]) for k in ("red", "yellow", "green", "cyan", "blue", "magenta") if k in TERM] or [rgb(ROLE("primary"))]
KEEP = 0.25   # share of the original colour kept, so a brand stays recognisable


def hexc(c):
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(v))) for v in c)


def hue_light(r, g, b):
    """(hue 0..360 or None for greys, lightness 0..1)"""
    mx, mn = max(r, g, b), min(r, g, b)
    l = (mx + mn) / 510
    if mx == 0 or (mx - mn) / mx < 0.2:
        return None, l
    d = mx - mn
    if mx == r:
        h = 60 * (((g - b) / d) % 6)
    elif mx == g:
        h = 60 * ((b - r) / d + 2)
    else:
        h = 60 * ((r - g) / d + 4)
    return h, l


def shade(col, dl):
    """move a palette colour lighter (dl > 0, towards white) or darker (towards black), hue kept"""
    if dl >= 0:
        return tuple(v + (255 - v) * dl for v in col)
    return tuple(v * (1 + dl) for v in col)


_cache = {}


def role_rgb(r, g, b):
    """one source colour -> its palette role (hue class; greys -> on_surface), shaded by the source's own
    lightness so an icon keeps its light/dark parts instead of becoming one flat colour (user 2026-12-10:
    'just substitute the palette', not monochrome)"""
    key = (r >> 2, g >> 2, b >> 2)
    if key in _cache:
        return _cache[key]
    h, l = hue_light(r, g, b)
    base = NEUTRAL_RGB
    if h is not None:
        base = min(HUE_SET, key=lambda c: min(abs(h - (hue_light(*c)[0] or 0)), 360 - abs(h - (hue_light(*c)[0] or 0))))
    out = shade(base, max(-0.6, min(0.5, (l - 0.5) * 0.9)))
    out = tuple(o * (1 - KEEP) + v * KEEP for o, v in zip(out, (r, g, b)))
    _cache[key] = out
    return out


NAMED = {"white": "#ffffff", "black": "#000000"}


def recolor_svg(text):
    def f(m):
        h = m.group(0).lower()
        if len(h) == 4:
            h = "#" + "".join(c * 2 for c in h[1:])
        return hexc(role_rgb(*rgb(h)))
    text = re.sub(r"#(?:[0-9a-fA-F]{3}){1,2}\b", f, text)
    return re.sub(r"((?:fill|stroke|stop-color|color)\s*[:=]\s*[\"']?)(white|black)\b",
                  lambda m: m.group(1) + hexc(role_rgb(*rgb(NAMED[m.group(2)]))), text)


def recolor_png(png_bytes, size=128):
    im = Image.open(io.BytesIO(png_bytes)).convert("RGBA")
    if max(im.size) > size:
        im.thumbnail((size, size), Image.LANCZOS)
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a:
                px[x, y] = tuple(round(v) for v in role_rgb(r, g, b)) + (a,)
    buf = io.BytesIO()
    im.save(buf, "PNG")
    return buf.getvalue(), im.size


def clean_svg_inner(text):
    """inner markup of the root <svg>, without editor namespaces that would break a nested parse"""
    text = re.sub(r"<metadata.*?</metadata>", "", text, flags=re.S)
    text = re.sub(r"<(/?)svg:", r"<\1", text)   # Inkscape writes svg:g etc.; the prefix is the default namespace here
    text = re.sub(r"</?(sodipodi|inkscape|rdf|cc|dc)[:][^>]*>", "", text)
    text = re.sub(r"<(sodipodi|inkscape|rdf|cc|dc)[:][^>]*/>", "", text)
    text = re.sub(r"\s(?!xlink:|xmlns)[\w-]+:[\w-]+=(\"[^\"]*\"|'[^']*')", "", text)
    return text


def squircle_d(x, y, w, h, n=5.0, steps=128):
    """iOS-like superellipse filling the icon's whole box"""
    cx, cy, rx, ry = x + w / 2, y + h / 2, w / 2, h / 2
    pts = []
    for k in range(steps):
        t = 2 * math.pi * k / steps
        cs, sn = math.cos(t), math.sin(t)
        pts.append((cx + rx * math.copysign(abs(cs) ** (2 / n), cs), cy + ry * math.copysign(abs(sn) ** (2 / n), sn)))
    return "M" + " L".join(f"{px:.3f},{py:.3f}" for px, py in pts) + " Z"


def main_colour(png_bytes):
    """the icon's most common opaque colour (coarse buckets), or None for an empty render"""
    im = Image.open(io.BytesIO(png_bytes)).convert("RGBA")
    if max(im.size) > 48:
        im.thumbnail((48, 48))
    count, total = {}, {}
    for r, g, b, a in (im.get_flattened_data() if hasattr(im, "get_flattened_data") else im.getdata()):
        if a < 200:
            continue
        k = (r >> 5, g >> 5, b >> 5)
        count[k] = count.get(k, 0) + 1
        t = total.setdefault(k, [0, 0, 0])
        t[0] += r; t[1] += g; t[2] += b
    if not count:
        return None
    k = max(count, key=count.get)
    return tuple(v / count[k] for v in total[k])


def plate_fill(colour):
    """plate = the icon's own main colour, a bit darker, so the glyph edge still shows (user 2026-12-11)"""
    if colour is None or PLATE_SHADE is None:
        return PLATE
    if hue_light(*colour)[1] < 0.45:   # dark icon (Steam): a darker plate would swallow it, go lighter instead
        return hexc(shade(colour, abs(PLATE_SHADE) * 0.8))
    return hexc(shade(colour, PLATE_SHADE))


def plate_svg(inner, x, y, w, h, fill=None):
    """plate = the squircle over the whole box: it fills the icon's transparent area, the glyph keeps its
    native size and is clipped to the same shape (so square or round app icons get the one form)"""
    d = squircle_d(x, y, w, h)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            f'width="{w:g}" height="{h:g}" viewBox="{x:g} {y:g} {w:g} {h:g}">'
            f'<defs><clipPath id="lwts-sq"><path d="{d}"/></clipPath></defs>'
            f'<path d="{d}" fill="{fill or PLATE}" fill-opacity="{PLATE_ALPHA:g}"/><g clip-path="url(#lwts-sq)">{inner}</g></svg>')   # no outline (user 2026-12-11)


def svg_plate(inner, vb):
    x, y, w, h = (float(v) for v in vb.replace(",", " ").split())
    bare = (f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            f'width="{w:g}" height="{h:g}" viewBox="{x:g} {y:g} {w:g} {h:g}">{inner}</svg>')
    try:
        png = subprocess.run(["rsvg-convert", "-w", "48", "-h", "48"], input=bare.encode(),
                             capture_output=True, check=True, timeout=10).stdout
        fill = plate_fill(main_colour(png))
    except (OSError, subprocess.SubprocessError):
        fill = PLATE
    return plate_svg(inner, x, y, w, h, fill)


def wrap_png_plate(png_bytes, size=48):
    """raster app icon (no Breeze version): recoloured like the svg ones, full box, same plate"""
    data, _ = recolor_png(png_bytes)
    b64 = base64.b64encode(data).decode()
    return plate_svg(f'<image x="0" y="0" width="{size}" height="{size}" href="data:image/png;base64,{b64}"/>',
                     0, 0, size, size, plate_fill(main_colour(data)))


def collect_breeze():
    """(cat, name) -> best svg path"""
    best = {}
    for cat in sorted(PLATE_CATS | UI_CATS):
        root = os.path.join(BREEZE, cat)
        if not os.path.isdir(root):
            continue
        for sub in os.listdir(root):
            size = sub.split("@")[0]
            rank = SIZE_ORDER.index(size) if size in SIZE_ORDER else len(SIZE_ORDER)
            d = os.path.join(root, sub)
            if not os.path.isdir(d):
                continue
            for f in os.listdir(d):
                if not f.endswith(".svg"):
                    continue
                key = (cat, f[:-4])
                cur = best.get(key)
                if cur is None or rank < cur[0]:
                    best[key] = (rank, os.path.join(d, f))
    return {k: v[1] for k, v in best.items()}


def collect_hicolor_apps(known):
    """app names with only a hicolor/pixmaps icon: (cat='apps', name) -> png path (largest) or svg"""
    found = {}
    for base in HICOLOR:
        for dp, _, files in os.walk(base):
            if "/apps" not in dp and not dp.endswith("pixmaps"):
                continue
            for f in files:
                name, ext = os.path.splitext(f)
                if ext not in (".svg", ".png") or ("apps", name) in known:
                    continue
                p = os.path.join(dp, f)
                cur = found.get(("apps", name))
                if cur is None or (ext == ".svg" and not cur.endswith(".svg")) or (
                        ext == cur[-4:] and os.path.getsize(p) > os.path.getsize(cur)):
                    found[("apps", name)] = p
    return found


def main():
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    os.makedirs(OUT)
    breeze = collect_breeze()
    extra = collect_hicolor_apps(breeze)
    written = {}
    skipped = []
    for (cat, name), path in list(breeze.items()) + list(extra.items()):
        dst_dir = os.path.join(OUT, cat, "scalable")
        os.makedirs(dst_dir, exist_ok=True)
        if path.endswith(".png"):
            svg = wrap_png_plate(open(path, "rb").read())
        else:
            s = open(path, errors="ignore").read()
            m = re.search(r"<svg[^>]*>(.*)</svg>", s, re.S)
            if not m:
                continue
            root = re.search(r"<svg[^>]*>", s).group(0)   # only the root tag: nested svgs have their own boxes
            vb = re.search(r'viewBox="([^"]+)"', root)
            if vb:
                vb = vb.group(1)
            else:   # no viewBox: the root width/height are the box (e.g. org.quickshell)
                wh = [re.search(rf'\s{k}="([\d.]+)', root) for k in ("width", "height")]
                vb = f"0 0 {wh[0].group(1)} {wh[1].group(1)}" if all(wh) else "0 0 48 48"
            inner = recolor_svg(clean_svg_inner(m.group(1)))
            if cat in PLATE_CATS:
                svg = svg_plate(inner, vb)
            else:
                svg = (f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
                       f'width="48" height="48" viewBox="{vb}">{inner}</svg>')
        try:
            ET.fromstring(svg.encode())   # a broken source (undefined entity, unbound prefix) is skipped, not shipped
        except ET.ParseError:
            skipped.append(f"{cat}/{name}")
            continue
        with open(os.path.join(dst_dir, name + ".svg"), "w") as f:
            f.write(svg)
        written[cat] = written.get(cat, 0) + 1
    cats = sorted(written)
    lines = ["[Icon Theme]", "Name=LWTS-Squircle", "Comment=Breeze + app icons on one squircle plate, palette tones (icons-squircle.py)",
             "Inherits=hicolor", "Directories=" + ",".join(f"{c}/scalable" for c in cats), ""]
    for c in cats:
        lines += [f"[{c}/scalable]", "Size=48", "MinSize=8", "MaxSize=512", "Type=Scalable", "Context=" + c.capitalize(), ""]
    open(os.path.join(OUT, "index.theme"), "w").write("\n".join(lines))
    print("written", written, "hicolor-only apps:", len(extra), "skipped:", skipped)


if __name__ == "__main__":
    main()
