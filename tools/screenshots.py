#!/usr/bin/env python3
"""Regenerate the README screenshots in design/screenshots (sample values)."""
import pathlib
import subprocess
import sys
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "design/screenshots"
SHOTS = {"amber": (0,), "matrix": (1,), "lcd-grey": (2,), "lcd-dark": (3,), "idle": (0, "idle"),
         "tri-colour": (0, "design=1"), "dials": (0, "design=2"), "ring": (0, "design=3"), "data": (0, "design=4")}

OUT.mkdir(parents=True, exist_ok=True)
for name, (style, *flags) in SHOTS.items():
    path = OUT / f"{name}.png"
    subprocess.run([sys.executable, str(ROOT / "tools/preview.py"), str(path), str(style), "2", "short", *flags], check=True)
    img = Image.open(path).convert("RGBA")
    mask = Image.new("L", img.size)
    ImageDraw.Draw(mask).ellipse((0, 0, img.width - 1, img.height - 1), fill=255)
    img.putalpha(mask)  # round watch screen on a transparent background
    img.save(path, optimize=True)
