#!/usr/bin/env python3
"""Approximate the watch face at 280 x 280, without the Garmin simulator.

Reads the drawing calls in source/TriView.mc and the real bitmap fonts, and
fills in sample values. usage: preview.py out.png [theme 0-3] [scale] [idle|partly|widest|short]
"""
import math
import pathlib
import re
import sys
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = (ROOT / "source/TriView.mc").read_text()
theme = int(sys.argv[2]) if len(sys.argv) > 2 else 0
scale = int(sys.argv[3]) if len(sys.argv) > 3 else 3


def palette(name):
    return [int(v, 16) for v in re.search(rf"{name} = \[(.*?)\]", SRC)[1].split(",")]


COL = {"_bright": palette("BRIGHT")[theme], "_dim": palette("DIM")[theme], "_muted": palette("MUTED")[theme], "_red": palette("RED")[theme]}
img = Image.new("RGB", (280, 280), "#%06x" % palette("BACK")[theme])
d = ImageDraw.Draw(img)


def rgb(v):
    return (v >> 16, v >> 8 & 255, v & 255)


def load(name):
    text = (ROOT / f"resources/fonts/{name}.fnt").read_text()
    rows = [{k: int(v) for k, v in re.findall(r"(\w+)=(-?\d+)", l)} for l in text.splitlines() if l.startswith("char ")]
    page = Image.open(ROOT / f"resources/fonts/{name}.png").getchannel("A")
    return int(re.search(r"base=(\d+)", text)[1]), {r["id"]: r for r in rows}, page


FONTS = {"_" + n: load(n) for n in ("time", "seconds", "text", "small", "heart")}
if theme >= 2:
    FONTS["_time"], FONTS["_seconds"] = load("lcdtime"), load("lcdseconds")


def put(x, y, font, colour, text, align):
    base, chars, page = FONTS[font]
    width = sum(chars[ord(c)]["xadvance"] for c in text)
    x -= {"LEFT": 0, "CENTER": width // 2, "RIGHT": width}[align]
    for c in text:
        g = chars[ord(c)]
        box = (g["x"], g["y"], g["x"] + g["width"], g["y"] + g["height"])
        img.paste(rgb(COL[colour]), (x + g["xoffset"], y - base + g["yoffset"]), page.crop(box))
        x += g["xadvance"]


# Sample value for each text expression, in source order within its function.
SAMPLES = {
    "drawTop": ["07:13", "21:37"],
    "drawTime": ["2", "0", ":", "4", "8", "WED 30 DEC // D364"],
    "drawSeconds": ["3", "6"],
    "drawHeart": ["162"],
}
SPORTS = [("RUN", "24.3", "40km", .61), ("BIKE", "196.5", "250km", .79), ("SWIM", "14.2", "16km", .89)]


def run(name, env=None, samples=None):
    env = env or {}
    samples = list(samples or SAMPLES.get(name, []))
    body = re.search(rf"function {name}\(.*?\n    }}\n", SRC, re.S)[0]
    colour, pen = "_bright", 1
    ev = lambda e: int(eval(e.replace(".toNumber()", ""), {}, env))
    loop = None
    for line in body.splitlines():
        s = line.strip()
        if s.startswith("for (var i"):
            break  # stair icon, drawn below
        if m := re.match(r"dc.setColor\((\w+),", s):
            colour = m[1]
        elif m := re.match(r"dc.setPenWidth\((\d+)", s):
            pen = int(m[1])
        elif m := re.match(r"dc.fillRectangle\((.*)\);", s):
            x, y, w, h = map(ev, m[1].split(","))
            if w > 0:
                d.rectangle((x, y, x + w - 1, y + h - 1), fill=rgb(COL[colour]))
        elif m := re.match(r"dc.drawRectangle\((.*)\);", s):
            x, y, w, h = map(ev, m[1].split(","))
            d.rectangle((x, y, x + w - 1, y + h - 1), outline=rgb(COL[colour]))
        elif m := re.match(r"dc.fillCircle\((.*)\);", s):
            x, y, r = map(ev, m[1].split(","))
            d.ellipse((x - r, y - r, x + r, y + r), fill=rgb(COL[colour]))
        elif m := re.match(r"dc.fillEllipse\((.*)\);", s):
            x, y, a, b = map(ev, m[1].split(","))
            d.ellipse((x - a, y - b, x + a, y + b), fill=rgb(COL[colour]))
        elif m := re.match(r"dc.fillPolygon\((.*)\);", s):
            d.polygon([tuple(p) for p in eval(m[1])], fill=rgb(COL[colour]))
        elif m := re.match(r"dc.drawArc\(140, 140, (\d+), \S+ (\d+), (\d+)\)", s):
            r, a, b = map(int, m.groups())
            b += 360 if b < a else 0
            for t in range(a * 10, b * 10):
                for k in range(pen):
                    q = math.radians(t / 10)
                    img.putpixel((round(140 + (r - 1 + k) * math.cos(q)), round(140 - (r - 1 + k) * math.sin(q))), rgb(COL[colour]))
        elif m := re.match(r"put\(dc, (\d+), (\w+), (\w+), (\w+), ", s):
            align = re.findall(r"(LEFT|CENTER|RIGHT)\);", body[body.index(s):])[0]
            put(int(m[1]), ev(m[2]), m[3], m[4], samples.pop(0), align)
    assert not samples, (name, samples)


def weather(text, calories):
    chars = FONTS["_text"][1]
    width = lambda t: sum(chars[ord(c)]["xadvance"] for c in t)
    gap = 12 if text else 0
    x = 140 - (width(text) + gap + 14 + width(calories)) // 2
    put(x, 57, "_text", "_bright", text, "LEFT")
    x += width(text) + gap
    flame = re.search(r"fillPolygon\((\[\[x .*?)\);", SRC)[1]
    d.polygon([tuple(p) for p in eval(flame, {}, {"x": x})], fill=rgb(COL["_red"]))
    put(x + 14, 57, "_text", "_bright", calories, "LEFT")


weather("-12\u00b0C // PT.CLOUD" if "widest" in sys.argv else "9\u00b0C // PT.CLOUD" if "partly" in sys.argv else "9\u00b0C // CLOUDY", "4850" if "widest" in sys.argv else "2450")
def stats(battery, charge, steps, floors):
    chars = FONTS["_text"][1]
    width = lambda t: sum(chars[ord(c)]["xadvance"] for c in t)
    dim, box = rgb(COL["_dim"]), lambda x, y, w, h: d.rectangle((x, y, x + w - 1, y + h - 1), fill=rgb(COL["_dim"]))
    bw, sw, fw = 19 + width(battery), 16 + width(steps), 21 + width(floors)
    x = 140 - (bw + sw + fw + 32) // 2
    put(x + 19, 183, "_text", "_bright", battery, "LEFT")
    d.rectangle((x, 172, x + 13, 181), outline=dim)
    box(x + 14, 175, 2, 4)
    box(x + 2, 174, charge // 10, 6)
    x += bw + 16
    for cx, cy in ((x + 2, 174), (x + 9, 171)):
        d.ellipse((cx - 2, cy - 4, cx + 2, cy + 4), fill=dim)
        d.ellipse((cx - 1, cy + 6, cx + 1, cy + 8), fill=dim)
    put(x + 16, 183, "_text", "_bright", steps, "LEFT")
    x += sw + 16
    for i in range(4):
        box(x + i * 4, 181 - i * 4, 5, 2)
        if i:
            box(x + i * 4, 181 - i * 4, 2, 6)
    put(x + 21, 183, "_text", "_bright", floors, "LEFT")


if "short" in sys.argv:
    stats("82%", 82, "412", "2")
else:
    stats("100%", 100, "24812", "128")
for part in ("drawFrame", "drawTop", "drawTime", "drawSeconds", "drawHeart"):
    if part not in ("drawSeconds", "drawHeart") or "idle" not in sys.argv:
        run(part)
for i, (name, dist, goal, part) in enumerate(SPORTS):
    run("drawSport", {"y": 204 + i * 18, "part": part}, [name, dist, goal])

mask = Image.new("L", (280, 280))
ImageDraw.Draw(mask).ellipse((0, 0, 279, 279), fill=255)
out = Image.new("RGB", (280, 280), "#4a4641")
out.paste(img, mask=mask)
out.resize((280 * scale,) * 2, Image.NEAREST).save(sys.argv[1])
