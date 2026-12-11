#!/usr/bin/env python3
# Renders the LWTS Plymouth theme pictures (Pillow: Lua has no image library). Run: python3 gen.py  -> ./lwts/*.png
# Wordmark = Nothing NDOT font from the rice fonts; dots are supersampled circles (crisp on black).
import os
from PIL import Image, ImageDraw, ImageFont
here = os.path.dirname(os.path.abspath(__file__)); out = os.path.join(here, "lwts")
FONT = os.path.expanduser("~/.local/share/fonts/nothing/Handjet[ELGR,ELSH,wght].ttf")   # same as Theme.dot (Handjet, ELSH default 2)
SS = 8

def dot(name, d, rgb):
    im = Image.new("RGBA", (d * SS, d * SS), (0, 0, 0, 0))
    ImageDraw.Draw(im).ellipse((0, 0, d * SS - 1, d * SS - 1), fill=rgb + (255,))
    im.resize((d, d), Image.LANCZOS).save(os.path.join(out, name))

f = ImageFont.truetype(FONT, 130 * SS // 2)   # ~320 px wide: sized for 1440p, still fine on 1080p
x0, y0, x1, y1 = f.getbbox("LWTS")
im = Image.new("RGBA", (x1 - x0 + 4 * SS, y1 - y0 + 4 * SS), (0, 0, 0, 0))
ImageDraw.Draw(im).text((2 * SS - x0, 2 * SS - y0), "LWTS", font=f, fill=(255, 255, 255, 255))
im.resize((im.width * 2 // SS, im.height * 2 // SS), Image.LANCZOS).save(os.path.join(out, "logo.png"))
dot("dot-dim.png", 6, (52, 52, 52))
dot("dot-lit.png", 6, (255, 255, 255))
dot("dot-red.png", 8, (215, 25, 33))   # Nothing red
# password mode label (pre-rendered: the initramfs carries no fonts for plymouth text)
fl = ImageFont.truetype(FONT, 16 * SS)
x0, y0, x1, y1 = fl.getbbox("PASSWORD")
im = Image.new("RGBA", (x1 - x0 + 2 * SS, y1 - y0 + 2 * SS), (0, 0, 0, 0))
ImageDraw.Draw(im).text((SS - x0, SS - y0), "PASSWORD", font=fl, fill=(150, 150, 150, 255))
im.resize((im.width // SS, im.height // SS), Image.LANCZOS).save(os.path.join(out, "label-pass.png"))
