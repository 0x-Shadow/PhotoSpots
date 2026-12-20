"""Build the Play Store listing images from the app's own artwork.

Run from the repository root:

    python tool/make_store_assets.py

Outputs `store/icon-512.png` and `store/feature-graphic.png`. The feature
graphic is a dark crop of the Lisbon hero photo with the wordmark, so it uses
the same light and type as the app and the site.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFont

ROOT = Path(__file__).resolve().parent.parent
STORE = ROOT / "store"
FONT = ROOT / "site" / "assets" / "fonts" / "Inter.ttf"
BRASS = (232, 194, 122)
INK = (245, 245, 247)
FAINT = (146, 152, 163)


def make_icon() -> None:
    icon = Image.open(ROOT / "assets" / "images" / "app_icon.png").convert("RGB")
    icon = icon.resize((512, 512), Image.LANCZOS)
    icon.save(STORE / "icon-512.png", optimize=True)


def make_feature() -> None:
    width, height = 1024, 500
    photo = Image.open(ROOT / "site" / "assets" / "img" / "hero.jpg").convert("RGB")

    # Cover the frame, then bias the crop to the skyline on the right.
    scale = max(width / photo.width, height / photo.height)
    photo = photo.resize(
        (round(photo.width * scale), round(photo.height * scale)), Image.LANCZOS
    )
    left = max(0, photo.width - width)
    top = max(0, (photo.height - height) // 2)
    photo = photo.crop((left, top, left + width, top + height))
    photo = ImageEnhance.Brightness(photo).enhance(0.55)
    photo = ImageEnhance.Color(photo).enhance(1.08)

    # Left-to-right scrim so the wordmark always has contrast.
    scrim = Image.new("L", (width, 1))
    for x in range(width):
        scrim.putpixel((x, 0), round(235 * (1 - x / width) ** 1.5))
    scrim = scrim.resize((width, height))
    canvas = Image.composite(Image.new("RGB", (width, height), (8, 9, 11)), photo, scrim)

    draw = ImageDraw.Draw(canvas)
    mark = Image.open(ROOT / "assets" / "images" / "app_icon.png").convert("RGB")
    mark = mark.resize((64, 64), Image.LANCZOS)
    canvas.paste(mark, (72, 78))

    word = ImageFont.truetype(str(FONT), 68)
    tagline = ImageFont.truetype(str(FONT), 27)
    label = ImageFont.truetype(str(FONT), 18)

    draw.text((72, 168), "PhotoSpot", font=word, fill=INK)
    draw.text(
        (72, 262),
        "Find the light. Save the spot.",
        font=tagline,
        fill=INK,
    )
    draw.text(
        (72, 316),
        "A community map of places worth standing still for.",
        font=label,
        fill=FAINT,
    )

    # A small brass rule is the only decoration; the photo does the rest.
    draw.line([(75, 300), (195, 300)], fill=BRASS, width=3)

    canvas.save(STORE / "feature-graphic.png", optimize=True)


def main() -> None:
    STORE.mkdir(exist_ok=True)
    make_icon()
    make_feature()
    print("wrote", STORE / "icon-512.png")
    print("wrote", STORE / "feature-graphic.png")


if __name__ == "__main__":
    main()
