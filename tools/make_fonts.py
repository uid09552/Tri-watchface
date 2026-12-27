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
    "seconds": (RAJ, 27, "0123456789"),
    "text": (ROB, 17, ASCII),
    "small": (ROB, 14, "0123456789kmi"),
    "heart": (ROB, 22, "0123456789-"),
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

icon = Image.new("RGB", (40, 40))
d = ImageDraw.Draw(icon)
for i, w in enumerate((26, 18, 22)):
    d.rectangle((7, 9 + i * 9, 7 + w, 13 + i * 9), fill="#ffaa00")
icon.save(RES / "drawables" / "launcher.png")
