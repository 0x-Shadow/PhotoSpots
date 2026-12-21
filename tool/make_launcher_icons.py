"""Generate PhotoSpot launcher artwork and platform sizes with Pillow."""

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
S = 1024


def bezier(a, b, c, d, steps=32):
    return [
        tuple((1-t)**3*a[i] + 3*(1-t)**2*t*b[i]
              + 3*(1-t)*t*t*c[i] + t**3*d[i] for i in range(2))
        for t in (n / steps for n in range(steps + 1))
    ]


def mark():
    # A pin with a sunrise and a level horizon inside its circular aperture.
    layer = Image.new("RGBA", (S, S))
    draw = ImageDraw.Draw(layer)
    points = []
    for curve in [
        ((512, 217), (347, 217), (246, 334), (246, 465)),
        ((246, 465), (246, 606), (408, 760), (493, 840)),
        ((493, 840), (504, 851), (520, 851), (531, 840)),
        ((531, 840), (616, 760), (778, 606), (778, 465)),
        ((778, 465), (778, 334), (677, 217), (512, 217)),
    ]:
        points.extend(bezier(*curve))
    draw.polygon(points, fill="#F7E8CA")
    draw.ellipse((328, 281, 696, 649), fill="#10243A")
    draw.ellipse((411, 358, 613, 560), fill="#F5A34C")
    draw.rectangle((410, 485, 614, 560), fill="#10243A")
    draw.rounded_rectangle((370, 506, 654, 523), radius=8, fill="#F7E8CA")
    draw.rounded_rectangle((414, 544, 610, 557), radius=6, fill="#70B7C7")
    return layer


def main():
    bg = Image.new("RGB", (S, S))
    pixels = bg.load()
    for y in range(S):
        for x in range(S):
            glow = max(0, 1 - math.hypot((x-260)/1200, (y-100)/1200))
            pixels[x, y] = (int(8+12*glow), int(20+25*glow), int(35+32*glow))
    foreground = mark()
    full = Image.alpha_composite(bg.convert("RGBA"), foreground).convert("RGB")
    full.save(ROOT / "assets/images/app_icon.png", optimize=True)
    res = ROOT / "android/app/src/main/res"
    sizes = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for density, size in sizes.items():
        folder = res / f"mipmap-{density}"
        folder.mkdir(exist_ok=True)
        full.resize((size, size), Image.Resampling.LANCZOS).save(folder / "ic_launcher.png")
        # Adaptive icons have a 108 dp canvas. Keep the mark in the safe center.
        fg = Image.new("RGBA", (S, S))
        small = foreground.resize((740, 740), Image.Resampling.LANCZOS)
        fg.alpha_composite(small, (142, 142))
        fg.resize((round(size*2.25),)*2, Image.Resampling.LANCZOS).save(folder / "ic_launcher_foreground.png")
    icons = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    contents = json.loads((icons / "Contents.json").read_text())
    for item in contents["images"]:
        filename = item.get("filename")
        if filename:
            path = icons / filename
            with Image.open(path) as old:
                size = old.size
            full.resize(size, Image.Resampling.LANCZOS).save(path)


if __name__ == "__main__":
    main()
