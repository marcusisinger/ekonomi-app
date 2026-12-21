#!/usr/bin/env python3
"""Generate the Riksdaler app icon (flat, PIL-drawn, supersampled).

Design: gold riksdaler coin with a bold serif "R" on a deep-green
gradient. Professional finish rules:
  * No baked-in drop shadow -- iOS applies its own shadow and masks
    the corners, so the artwork fills the square edge to edge.
  * No hard glimmer arc -- lighting is a soft, blurred sheen that
    falls off to nothing, plus a gentle radial gradient on the coin.
  * One incised ring (dark groove + faint light catch below it),
    not a stack of competing strokes.
  * The R is embossed very subtly (faint light copy offset down-right)
    to suggest a struck coin without looking cheap.
Run: python3 scripts/make_icon.py
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "App", "Assets.xcassets", "AppIcon.appiconset")
SS = 4  # supersample factor
SIZE = 1024 * SS

# Palette
GREEN_LIGHT = np.array([27, 122, 86], dtype=float)    # top-left glow
GREEN_DARK = np.array([7, 42, 29], dtype=float)       # edges
COIN_HI = np.array([251, 233, 168], dtype=float)      # lit metal
COIN_MID = np.array([234, 199, 94], dtype=float)
COIN_EDGE = np.array([201, 154, 46], dtype=float)     # rim edge
FIELD_HI = np.array([246, 217, 126], dtype=float)
FIELD_MID = np.array([231, 190, 82], dtype=float)
FIELD_EDGE = np.array([210, 166, 60], dtype=float)
INK = (8, 46, 33)

FONT_CANDIDATES = [
    "/usr/share/fonts/truetype/noto/NotoSerifDisplay-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",
]


def lerp3(c0, c1, t):
    return tuple(int(round(c0[i] + (c1[i] - c0[i]) * t)) for i in range(3))


def radial_gradient(size, stops, center=(0.5, 0.5), radius=0.7071):
    """size x size RGB image. stops: list of (t, color) from centre to edge.
    radius is in units of the half-width (0.7071 reaches the corners)."""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    cx, cy = center[0] * size, center[1] * size
    t = np.hypot(xx - cx, yy - cy) / (radius * size * 0.5)
    t = np.clip(t, 0, 1)
    img = np.zeros((size, size, 3), dtype=np.float32)
    for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
        w = np.clip((t - t0) / (t1 - t0), 0, 1)[..., None]
        seg = np.array(c0, dtype=np.float32) * (1 - w) + np.array(c1, dtype=np.float32) * w
        m = (t >= t0) & (t <= t1)
        img[m] = seg[m]
    return Image.fromarray(np.round(img).astype(np.uint8), "RGB")


def circle_mask(size, cx, cy, r):
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    return mask


def ring(draw, cx, cy, r, width, fill):
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=fill, width=width)


def make_master():
    # Background: soft radial glow, brightest upper-left, no hard vignette.
    bg = radial_gradient(
        SIZE,
        [(0.0, GREEN_LIGHT), (0.55, (14, 84, 58)), (1.0, GREEN_DARK)],
        center=(0.42, 0.38), radius=0.85,
    )

    cx = cy = SIZE / 2
    R = SIZE * 0.355          # coin radius (~71% of width, iOS-safe margin)
    rim_w = SIZE * 0.016      # raised rim thickness
    field_r = R - rim_w

    # --- Coin body: offset highlight gives a lit, not flat, metal feel ---
    coin = radial_gradient(
        int(R * 2),
        [(0.0, COIN_HI), (0.45, COIN_MID), (1.0, COIN_EDGE)],
        center=(0.38, 0.36), radius=0.72,
    )
    bg.paste(coin, (int(cx - R), int(cy - R)), circle_mask(int(R * 2), R, R, R))

    # --- Inner field: slightly deeper, its own soft highlight ---
    field = radial_gradient(
        int(field_r * 2),
        [(0.0, FIELD_HI), (0.5, FIELD_MID), (1.0, FIELD_EDGE)],
        center=(0.38, 0.36), radius=0.72,
    )
    bg.paste(field, (int(cx - field_r), int(cy - field_r)),
             circle_mask(int(field_r * 2), field_r, field_r, field_r))

    d = ImageDraw.Draw(bg, "RGBA")

    # Rim bevel: light catch on the outer edge, shadow line inside the field.
    ring(d, cx, cy, R - 2, 3, (255, 240, 200, 130))
    ring(d, cx, cy, field_r - 2, 4, (110, 75, 12, 110))
    ring(d, cx, cy, field_r - 7, 2, (255, 238, 180, 70))

    # One incised ring: dark groove, faint light catch just below it.
    groove_r = field_r * 0.845
    ring(d, cx, cy, groove_r, 4, (120, 80, 10, 110))
    ring(d, cx + 3, cy + 3, groove_r, 2, (255, 235, 170, 80))

    # Soft specular sheen, upper-left only, blurred to nothing at the edges.
    sheen = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sheen)
    sr = R * 0.72
    sd.ellipse([cx - sr * 0.55, cy - sr * 1.15, cx + sr * 1.25, cy + sr * 0.55],
               fill=(255, 246, 210, 26))
    sheen = sheen.filter(ImageFilter.GaussianBlur(SIZE * 0.035))

    # Gentle grounding: darkest at the very bottom of the field only.
    shade = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    for i, y in enumerate(range(int(cy), int(cy + field_r))):
        a = int(38 * (i / field_r) ** 2)  # 0 -> ~15% black at the rim
        ImageDraw.Draw(shade).line([(0, y), (SIZE, y)], fill=(60, 40, 4, a))

    # Clip both overlays to the field and alpha-composite (paste with an
    # L mask would ignore the source alpha and paint solid colour).
    from PIL import ImageChops
    field_mask = circle_mask(SIZE, cx, cy, field_r)
    bg = bg.convert("RGBA")
    for overlay in (sheen, shade):
        overlay.putalpha(ImageChops.multiply(overlay.split()[3], field_mask))
        bg = Image.alpha_composite(bg, overlay)
    d = ImageDraw.Draw(bg, "RGBA")

    # --- The R: embossed (faint light copy offset down-right), then ink ---
    font_path = next((p for p in FONT_CANDIDATES if os.path.exists(p)),
                     FONT_CANDIDATES[-1])
    target_h = R * 1.02  # cap height, about half the coin diameter
    font = ImageFont.truetype(font_path, int(target_h))
    bbox = d.textbbox((0, 0), "R", font=font)
    while bbox[3] - bbox[1] > target_h and font.size > 10:
        font = ImageFont.truetype(font_path, font.size - 4)
        bbox = d.textbbox((0, 0), "R", font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    x = cx - tw / 2 - bbox[0]
    y = cy - th / 2 - bbox[1] + R * 0.015  # optical centre sits slightly low
    d.text((x + 3, y + 3), "R", font=font, fill=(255, 238, 180, 110))
    d.text((x, y), "R", font=font, fill=INK)
    return bg


# Exactly the idioms present in the committed Contents.json.
SIZES = [
    ("20x20@2x", 40), ("20x20@3x", 60),
    ("29x29@1x", 29), ("29x29@2x", 58), ("29x29@3x", 87),
    ("40x40@2x", 80), ("40x40@3x", 120),
    ("60x60@2x", 120), ("60x60@3x", 180),
    ("76x76@1x", 76), ("76x76@2x", 152),
    ("83.5x83.5@2x", 167), ("1024x1024", 1024),
]


def main():
    os.makedirs(OUT, exist_ok=True)
    master = make_master().resize((1024, 1024), Image.LANCZOS)
    for spec, px in SIZES:
        name = f"AppIcon-{spec}.png"
        master.resize((px, px), Image.LANCZOS).save(os.path.join(OUT, name))
    print(f"wrote {len(SIZES)} icons to {OUT}")


if __name__ == "__main__":
    main()
