#!/usr/bin/env python3
"""Approximate the watch face at 280 x 280, without the Garmin simulator.

Reads the drawing calls in source/TriView.mc and the real bitmap fonts, and
fills in sample values. usage: preview.py out.png [theme 0-3] [scale] [idle|partly|widest|short] [design=1-4]
Designs 1-4 are redrawn here by hand: keep them in step with TriView.mc.
"""
import math
import pathlib
import re
import sys
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = (ROOT / "source/TriView.mc").read_text()
theme = int(sys.argv[2]) if len(sys.argv) > 2 else 0
design = next((int(a[7:]) for a in sys.argv if a.startswith("design=")), 0)
if design:
    theme = 0
scale = int(sys.argv[3]) if len(sys.argv) > 3 else 3


def palette(name):
    return [int(v, 16) for v in re.search(rf"{name} = \[(.*?)\]", SRC)[1].split(",")]


COL = {"_bright": palette("BRIGHT")[theme], "_dim": palette("DIM")[theme], "_muted": palette("MUTED")[theme], "_red": palette("RED")[theme]}
if design:
    COL = {"_bright": 0xFFFFFF, "_dim": 0xAAAAAA, "_muted": 0xAAAAAA, "_red": 0xFF0000}
img = Image.new("RGB", (280, 280), "#%06x" % (0 if design else palette("BACK")[theme]))
d = ImageDraw.Draw(img)


def rgb(v):
    return (v >> 16, v >> 8 & 255, v & 255)


def load(name):
    text = (ROOT / f"resources/fonts/{name}.fnt").read_text()
    rows = [{k: int(v) for k, v in re.findall(r"(\w+)=(-?\d+)", l)} for l in text.splitlines() if l.startswith("char ")]
    page = Image.open(ROOT / f"resources/fonts/{name}.png").getchannel("A")
    return int(re.search(r"base=(\d+)", text)[1]), {r["id"]: r for r in rows}, page


FONTS = {"_" + n: load(n) for n in ("time", "seconds", "text", "small", "heart")}
FONTS["_big"] = load("big")
if theme >= 2:
    FONTS["_time"], FONTS["_seconds"] = load("lcdtime"), load("lcdseconds")


def put(x, y, font, colour, text, align):
    base, chars, page = FONTS[font]
    width = sum(chars[ord(c)]["xadvance"] for c in text)
    x -= {"LEFT": 0, "CENTER": width // 2, "RIGHT": width}[align]
    for c in text:
        g = chars[ord(c)]
        box = (g["x"], g["y"], g["x"] + g["width"], g["y"] + g["height"])
        img.paste(rgb(COL.get(colour, colour)), (x + g["xoffset"], y - base + g["yoffset"]), page.crop(box))
        x += g["xadvance"]


# Sample value for each text expression, in source order within its function.
SAMPLES = {
    "drawTop": ["07:13", "21:37", "-12\u00b0C | PT.CLOUD" if "widest" in sys.argv else "9\u00b0C | PT.CLOUD"],
    "drawTime": ["2", "0", ":", "4", "8", "WED 30 DEC | D364"],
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


def stats(battery, charge, steps, floors, calories, base=183):
    chars = FONTS["_text"][1]
    width = lambda t: sum(chars[ord(c)]["xadvance"] for c in t)
    dim, box = rgb(COL["_dim"]), lambda x, y, w, h: d.rectangle((x, y, x + w - 1, y + h - 1), fill=rgb(COL["_dim"]))
    bw, sw, fw = 19 + width(battery), 16 + width(steps), 21 + width(floors)
    cw = 14 + width(calories)
    x = 140 - (bw + sw + fw + cw + 36) // 2
    put(x + 19, base, "_text", "_bright", battery, "LEFT")
    d.rectangle((x, base - 11, x + 13, base - 2), outline=dim)
    box(x + 14, base - 8, 2, 4)
    box(x + 2, base - 9, charge // 10, 6)
    x += bw + 12
    for cx, cy in ((x + 2, base - 9), (x + 9, base - 12)):
        d.ellipse((cx - 2, cy - 4, cx + 2, cy + 4), fill=dim)
        d.ellipse((cx - 1, cy + 6, cx + 1, cy + 8), fill=dim)
    put(x + 16, base, "_text", "_bright", steps, "LEFT")
    x += sw + 12
    for i in range(4):
        box(x + i * 4, base - 2 - i * 4, 5, 2)
        if i:
            box(x + i * 4, base - 2 - i * 4, 2, 6)
    put(x + 21, base, "_text", "_bright", floors, "LEFT")
    x += fw + 12
    flame = re.search(r"fillPolygon\((\[\[x .*?)\);", SRC)[1]
    d.polygon([tuple(p) for p in eval(flame, {}, {"x": x, "base": base})], fill=rgb(COL["_red"]))
    put(x + 14, base, "_text", "_bright", calories, "LEFT")


BLUE, ORANGE, GREEN, TRACK = 0x00AAFF, 0xFFAA00, 0x55FF00, 0x555555
VALUES = ("82%", 82, "412", "2", "640") if "short" in sys.argv else ("100%", 100, "24812", "128", "4850")


SPORT_VALUES = [("SWIM", "4.2", 6, .70, BLUE), ("BIKE", "196.5", 250, .79, ORANGE), ("RUN", "24.3", 40, .61, GREEN)]


def box(x, y, w, h, c):
    if w <= 0:
        return
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=rgb(c))


def arc(x, y, r, colour, start, sweep, pen):
    for t in range(sweep * 10):
        q = math.radians(start - t / 10)
        for k in range(pen * 2):
            rr = r - pen / 2 + k / 2
            img.putpixel((round(x + rr * math.cos(q)), round(y - rr * math.sin(q))), rgb(colour))


def data_design():
    d.polygon([(87, 26), (92, 17), (97, 26)], fill=rgb(ORANGE))
    d.polygon([(148, 17), (158, 17), (153, 26)], fill=rgb(0xFF5500))
    put(100, 26, "_text", "_muted", "07:13", "LEFT")
    put(161, 26, "_text", "_muted", "21:37", "LEFT")
    put(140, 44, "_text", "_bright", SAMPLES["drawTop"][2], "CENTER")
    put(140, 60, "_small", "_muted", "H 12\u00b0 L 4\u00b0 | RAIN 20% | 14 km/h", "CENTER")
    for x, c in zip((59, 96, 160, 197), "2048"):
        put(x, 118, "_time", "_bright", c, "CENTER")
    put(128, 112, "_time", "_bright", ":", "CENTER")
    put(140, 137, "_text", "_bright", "WED 30 DEC | D364", "CENTER")
    stats(*VALUES, base=156)
    box(40, 162, 200, 1, TRACK)
    box(40, 200, 200, 1, TRACK)
    gauges = (("BODY", "78", 28, GREEN), ("STRESS", "31", 11, GREEN), ("RECOV h", "18", 9, ORANGE), ("TSS~", "96", 23, ORANGE))
    for i, (label, value, width, colour) in enumerate(gauges):
        x = 62 + i * 52
        put(x, 180, "_heart", "_bright", value, "CENTER")
        put(x, 192, "_small", "_muted", label, "CENTER")
        box(x - 18, 195, 36, 3, TRACK)
        box(x - 18, 195, width, 3, colour)
    for i, (name, value, goal, part, colour) in enumerate(SPORT_VALUES):
        x = 72 + i * 68
        put(x, 213, "_small", colour, f"{name} /{goal}", "CENTER")
        put(x, 229, "_text", "_bright", value, "CENTER")
        box(x - 24, 232, 48, 4, TRACK)
        box(x - 24, 232, int(part * 48), 4, colour)
    put(140, 249, "_small", "_muted", "TRAIN 1:15 | 8.4 km", "CENTER")
    if "idle" not in sys.argv:
        for x, c in zip((228, 245), "36"):
            put(x, 118, "_seconds", "_muted", c, "CENTER")
        pulse(268)


def pulse(heart):
    for cx in (126, 133):
        d.ellipse((cx - 4, heart - 12, cx + 4, heart - 4), fill=rgb(COL["_red"]))
    d.polygon([(122, heart - 7), (138, heart - 7), (130, heart + 1)], fill=rgb(COL["_red"]))
    put(142, heart, "_heart", "_bright", "162", "LEFT")


def designed():
    sky, weather, clock, date, base, secs, heart = [
        (30, 52, 126, 148, 174, 126, 268), (27, 47, 115, 136, 157, 115, 262), (40, 59, 130, 156, 179, 130, 260)][design - 1]
    d.polygon([(87, sky), (92, sky - 9), (97, sky)], fill=rgb(ORANGE))
    d.polygon([(148, sky - 9), (158, sky - 9), (153, sky)], fill=rgb(0xFF5500))
    put(100, sky, "_text", "_muted", "07:13", "LEFT")
    put(161, sky, "_text", "_muted", "21:37", "LEFT")
    put(140, weather, "_text", "_bright", SAMPLES["drawTop"][2], "CENTER")
    for x, c in zip((48, 91, 165, 208), "2048"):
        put(x, clock, "_big", "_bright", c, "CENTER")
    put(128, clock - 7, "_big", "_bright", ":", "CENTER")
    put(140, date, "_text", "_muted" if design == 1 else "_bright", "WED 30 DEC | D364", "CENTER")
    stats(*VALUES, base=base)
    for i, (name, value, goal, part, colour) in enumerate(SPORT_VALUES):
        if design == 1:
            y = 201 + i * 19
            put(52, y, "_text", colour, name, "LEFT")
            put(136, y, "_text", "_bright", value, "RIGHT")
            for k in range(10):
                box(143 + k * 6, y - 10, 5, 10, colour if k < round(part * 10) else TRACK)
            put(207, y, "_small", "_muted", str(goal), "LEFT")
        elif design == 2:
            x = 66 + i * 74
            arc(x, 199, 30, TRACK, 225, 270, 7)
            arc(x, 199, 30, colour, 225, int(part * 270), 7)
            put(x, 204, "_heart", "_bright", value, "CENTER")
            put(x, 219, "_small", "_muted", f"/ {goal}", "CENTER")
            put(x, 236, "_small", colour, name, "CENTER")
        else:
            x, start = 72 + i * 68, (207, 87, 327)[i]
            arc(140, 140, 134, TRACK, start, 114, 8)
            arc(140, 140, 134, colour, start, int(part * 114), 8)
            put(x, 203, "_small", colour, name, "CENTER")
            put(x, 224, "_heart", "_bright", value, "CENTER")
            put(x, 238, "_small", "_muted", f"{goal} km", "CENTER")
    if design == 1:
        box(45, 156, 191, 1, TRACK)
        box(45, 181, 191, 1, TRACK)
    if "idle" not in sys.argv:
        for x, c in zip((238, 255), "36"):
            put(x, secs, "_seconds", 0xFF5500 if design == 2 else "_muted", c, "CENTER")
        pulse(heart)


if design == 4:
    data_design()
elif design:
    designed()
else:
    if "short" in sys.argv:
        stats("82%", 82, "412", "2", "640")
    else:
        stats("100%", 100, "24812", "128", "4850")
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
