#!/usr/bin/env python3
"""Generate the Riksdaler app icon (flat, PIL-drawn, supersampled).

Design: gold riksdaler coin with a bold serif "R" on a deep-green
gradient. No text besides the R, no fine detail — legible at 29pt.
Run: python3 scripts/make_icon.py
"""
import json
import math
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "App", "Assets.xcassets", "AppIcon.appiconset")
SS = 4  # supersample factor
SIZE = 1024 * SS

FONT_SERIF_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"

GREEN_TOP = (20, 92, 64)
GREEN_BOT = (7, 43, 30)
GOLD_LIGHT = (252, 222, 138)
GOLD_MID = (233, 178, 61)
GOLD_DARK = (168, 114, 24)
RIM = (120, 82, 16)
INK = (10, 52, 36)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def radial(size, inner, outer, center=(0.5, 0.5)):
    """Radial gradient image (inner at center -> outer at edge)."""
    img = Image.new("RGB", (size, size))
    px = img.load()
    cx, cy = center[0] * size, center[1] * size
    maxd = math.hypot(cx, cy, size - cx, size - cy)
    for y in range(size):
        for x in range(size):
            t = math.hypot(x - cx, y - cy) / maxd
            px[x, y] = lerp(inner, outer, min(1.0, t))
    return img


def vertical(size, top, bot):
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        col = lerp(top, bot, y / size)
        for x in range(size):
            px[x, y] = col
    return img


def make_master():
    bg = vertical(SIZE, GREEN_TOP, GREEN_BOT)
    # soft glow behind the coin
    glow = radial(SIZE, (52, 150, 100), GREEN_TOP)
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).ellipse(
        [SIZE * 0.08, SIZE * 0.08, SIZE * 0.92, SIZE * 0.92], fill=90
    )
    mask = mask.filter(ImageFilter.GaussianBlur(SIZE * 0.12))
    bg.paste(glow, (0, 0), mask)

    d = ImageDraw.Draw(bg, "RGBA")
    cx = cy = SIZE / 2
    R = SIZE * 0.36  # coin radius

    # soft drop shadow (blurred, so it grounds the coin without a hard edge)
    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).ellipse(
        [cx - R, cy - R + SIZE * 0.018, cx + R, cy + R + SIZE * 0.018],
        fill=(0, 0, 0, 75))
    bg = Image.alpha_composite(bg.convert("RGBA"),
                               shadow.filter(ImageFilter.GaussianBlur(SIZE * 0.008)))
    d = ImageDraw.Draw(bg, "RGBA")
    # coin body: radial gold, highlight nudged upper-left, clipped to a circle
    coin_size = int(R * 2)
    coin = radial(coin_size, GOLD_LIGHT, GOLD_MID, center=(0.42, 0.42))
    coin_mask = Image.new("L", (coin_size, coin_size), 0)
    ImageDraw.Draw(coin_mask).ellipse([0, 0, coin_size, coin_size], fill=255)
    bg.paste(coin, (int(cx - R), int(cy - R)), coin_mask)
    # outer rim
    d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=RIM, width=int(SIZE * 0.012))
    d.ellipse([cx - R * 0.92, cy - R * 0.92, cx + R * 0.92, cy + R * 0.92],
              outline=(200, 150, 50), width=int(SIZE * 0.006))
    # inner ring
    d.ellipse([cx - R * 0.78, cy - R * 0.78, cx + R * 0.78, cy + R * 0.78],
              outline=GOLD_DARK, width=int(SIZE * 0.007))
    # highlight arc, upper left -- drawn thick and pale-yellow on its own
    # layer, then blurred heavily so it diffuses into the gold like light
    # catching the rim, not a painted neon line
    arc = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ImageDraw.Draw(arc).arc(
        [cx - R * 0.82, cy - R * 0.82, cx + R * 0.82, cy + R * 0.82],
        start=200, end=320, fill=(255, 226, 140, 90),
        width=int(SIZE * 0.014))
    bg = Image.alpha_composite(bg, arc.filter(ImageFilter.GaussianBlur(SIZE * 0.014)))
    d = ImageDraw.Draw(bg, "RGBA")

    # the R
    font = ImageFont.truetype(FONT_SERIF_BOLD, int(R * 1.35))
    bbox = d.textbbox((0, 0), "R", font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    d.text((cx - tw / 2 - bbox[0], cy - th / 2 - bbox[1] - R * 0.04),
           "R", font=font, fill=INK)
    return bg


def main():
    os.makedirs(OUT, exist_ok=True)
    master = make_master().resize((1024, 1024), Image.LANCZOS)
    sizes = [
        ("20x20@2x", 40), ("20x20@3x", 60),
        ("29x29@1x", 29), ("29x29@2x", 58), ("29x29@3x", 87),
        ("40x40@1x", 40), ("40x40@2x", 80), ("40x40@3x", 120),
        ("60x60@2x", 120), ("60x60@3x", 180),
        ("76x76@1x", 76), ("76x76@2x", 152),
        ("83.5x83.5@2x", 167), ("1024x1024", 1024),
    ]
    entries = []
    for spec, px in sizes:
        name = f"AppIcon-{spec.replace('@', '@')}.png"
        master.resize((px, px), Image.LANCZOS).save(os.path.join(OUT, name))
        entries.append({
            "idiom": "ios-marketing" if spec == "1024x1024" else "iphone" if "@3x" in spec or px >= 120 else "ipad",
            "filename": name,
            "size": spec.split("@")[0],
            "scale": spec.split("@")[1] if "@" in spec else "1x",
        })
    # fix idioms properly: marketing only for 1024; phone vs pad by size
    for e in entries:
        w = float(e["size"].split("x")[0])
        if e["size"] == "1024x1024":
            e["idiom"] = "ios-marketing"
        elif w >= 76:
            e["idiom"] = "ipad"
        else:
            e["idiom"] = "iphone"
    contents = {"images": entries, "info": {"author": "xcode", "version": 1}}
    with open(os.path.join(OUT, "Contents.json"), "w") as f:
        json.dump(contents, f, indent=2)
    print(f"wrote {len(entries)} icons to {OUT}")


if __name__ == "__main__":
    main()
