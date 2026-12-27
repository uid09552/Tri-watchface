#!/usr/bin/env python3
"""Rebuild resources/fonts and the launcher icon from two TTF files.

usage: make_fonts.py Rajdhani-Bold.ttf RobotoCondensed-Bold.ttf
Glyphs are 1-bit: MIP screens have 64 colours, so smoothed edges look dirty.
"""
import pathlib
import sys
from PIL import Image, ImageDraw, ImageFont

RES = pathlib.Path(__file__).resolve().parent.parent / "resources"
RAJ, ROB = sys.argv[1:3]
ASCII = "".join(map(chr, range(32, 127))) + "°"
FONTS = {
    "time": (RAJ, 72, "0123456789:"),
    "big": (RAJ, 84, "0123456789:"),
    "seconds": (RAJ, 34, "0123456789"),
    "text": (ROB, 17, ASCII),
    "small": (ROB, 14, ASCII),
    "heart": (ROB, 22, "0123456789.-"),
}

for name, (path, size, chars) in FONTS.items():
    font = ImageFont.truetype(path, size)
    boxes = {}
    for c in chars:
        d = ImageDraw.Draw(Image.new("1", (1, 1)))
        d.fontmode = "1"
        boxes[c] = d.textbbox((0, 0), c, font=font, anchor="ls")
    base = max(-b[1] for b in boxes.values())
    line = base + max(0, max(b[3] for b in boxes.values()))
    width, x, y = 256, 1, 1
    height = 1 + (line + 1) * (1 + sum(b[2] - b[0] + 2 for b in boxes.values()) // (width - size))
    page = Image.new("1", (width, height))
    draw = ImageDraw.Draw(page)
    draw.fontmode = "1"
    rows = []
    for c in chars:
        x0, y0, x1, y1 = boxes[c]
        w, h = x1 - x0, y1 - y0
        if c == " ":
            w = h = 0
        if x + w + 1 > width:
            x, y = 1, y + line + 1
        assert y + h <= height, name
        if w:
            draw.text((x - x0, y - y0), c, fill=1, font=font, anchor="ls")
        rows.append(f"char id={ord(c)} x={x} y={y} width={w} height={h} xoffset={x0 if w else 0} "
                    f"yoffset={base + y0 if w else 0} xadvance={round(font.getlength(c))} page=0 chnl=15")
        x += w + 1
    mask = page.convert("L")
    Image.merge("RGBA", (mask,) * 4).save(RES / "fonts" / f"{name}.png")
    (RES / "fonts" / f"{name}.fnt").write_text("\n".join([
        f'info face="{name}" size={size} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
        f"common lineHeight={line} base={base} scaleW={width} scaleH={height} pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4",
        f'page id=0 file="{name}.png"',
        f"chars count={len(rows)}", *rows]) + "\n")

# Seven-segment digits for the retro LCD theme: which of a-g are lit.
LIT = ["abcdef", "bc", "abged", "abgcd", "fgbc", "afgcd", "afgedc", "abc", "abcdefg", "abcdfg"]


def segments(w, h, t):
    """Outlines of segments a-g in a w x h cell, t thick, with small gaps."""
    m, k = h // 2, t // 2

    def flat(y):
        return [(k + 1, y + k), (t, y), (w - 1 - t, y), (w - 2 - k, y + k), (w - 1 - t, y + t - 1), (t, y + t - 1)]

    def tall(x, y0, y1):
        return [(x + k, y0 + k + 1), (x + t - 1, y0 + t), (x + t - 1, y1 - t), (x + k, y1 - k - 1), (x, y1 - t), (x, y0 + t)]

    mid, r = m - t // 2, w - t
    return {"a": flat(0), "g": flat(mid), "d": flat(h - t), "f": tall(0, 0, mid + t - 1), "b": tall(r, 0, mid + t - 1),
            "e": tall(0, mid, h - 1), "c": tall(r, mid, h - 1)}


for name, w, h, t in (("lcdtime", 32, 49, 7), ("lcdseconds", 15, 24, 3)):
    page = Image.new("L", (256, 2 * h + 3))
    draw = ImageDraw.Draw(page)
    rows = []
    for i, lit in enumerate(LIT):
        x, y = 1 + (i % 6) * (w + 2), 1 + (i // 6) * (h + 1)
        for s in lit:
            draw.polygon([(x + a, y + b) for a, b in segments(w, h, t)[s]], fill=255)
        rows.append((48 + i, x, y, w))
    x, y = 1 + 5 * (w + 2), 1 + h + 1
    # The watch draws the colon 6 px above the digits' baseline; undo that here.
    for top in (h // 4 + 6, h - h // 4 - t + 6):
        draw.rectangle((x, y + top, x + t - 1, y + top + t - 1), fill=255)
    rows.append((58, x, y, t))
    Image.merge("RGBA", (page,) * 4).save(RES / "fonts" / f"{name}.png")
    (RES / "fonts" / f"{name}.fnt").write_text("\n".join([
        f'info face="{name}" size={h} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
        f"common lineHeight={h} base={h} scaleW=256 scaleH={2 * h + 3} pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4",
        f'page id=0 file="{name}.png"',
        f"chars count={len(rows)}",
        *(f"char id={c} x={x} y={y} width={cw} height={h} xoffset=0 yoffset=0 xadvance={cw} page=0 chnl=15" for c, x, y, cw in rows)]) + "\n")

icon = Image.new("RGB", (40, 40))
d = ImageDraw.Draw(icon)
for i, w in enumerate((26, 18, 22)):
    d.rectangle((7, 9 + i * 9, 7 + w, 13 + i * 9), fill="#ffaa00")
icon.save(RES / "drawables" / "launcher.png")
