#!/usr/bin/env python3
"""Generate Riksdaler's primary app icon and Pro alternate-icon pack.

The primary icon uses Bookman Demi on a soft, green/gold coin. Alternate
icons vary the font, color, finish, and motif. Run with:

    python3 scripts/make_icon_pack.py

The PNGs are committed so Xcode does not need these fonts at build time.
"""
import json
import math
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "App", "Assets.xcassets")
S = 1024

FONT_BOOKMAN = "/usr/share/fonts/opentype/urw-base35/URWBookman-Demi.otf"
FONT_LATO = "/usr/share/fonts/truetype/lato/Lato-Heavy.ttf"
FONT_GARAMOND = "/usr/share/fonts/truetype/ebgaramond/EBGaramond12-Bold.ttf"
FONT_DEJAVU = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"

GREEN = {
    "bg_top": (28, 139, 103), "bg_bottom": (6, 60, 46),
    "glow": (67, 177, 133), "coin_inner": (255, 239, 174),
    "coin_outer": (218, 151, 40), "rim": (190, 126, 30),
    "ring": (255, 229, 153), "ink": (7, 60, 45),
}
OCEAN = {
    "bg_top": (30, 132, 180), "bg_bottom": (7, 40, 100),
    "glow": (80, 180, 220), "coin_inner": (255, 244, 190),
    "coin_outer": (180, 198, 211), "rim": (120, 145, 165),
    "ring": (235, 244, 239), "ink": (8, 45, 75),
}


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def linear_gradient(size, top, bottom, diagonal=False):
    grad = Image.linear_gradient("L").resize((size, size))
    if diagonal:
        # Rotate a larger gradient and crop the center to avoid edge bands.
        large = Image.linear_gradient("L").resize((size * 2, size * 2))
        rotated = large.rotate(35, resample=Image.Resampling.BICUBIC, expand=True)
        left = (rotated.width - size) // 2
        top_edge = (rotated.height - size) // 2
        grad = rotated.crop((left, top_edge, left + size, top_edge + size))
    return ImageOps.colorize(grad, black=top, white=bottom).convert("RGB")


def radial_gradient(size, inner, outer, center=(0.38, 0.32)):
    small = 256
    im = Image.new("RGB", (small, small))
    px = im.load()
    cx, cy = center[0] * small, center[1] * small
    maxd = max(
        math.hypot(cx, cy), math.hypot(small - cx, cy),
        math.hypot(cx, small - cy), math.hypot(small - cx, small - cy),
    )
    for y in range(small):
        for x in range(small):
            t = min(1, math.hypot(x - cx, y - cy) / maxd)
            px[x, y] = lerp(inner, outer, t)
    return im.resize((size, size), Image.Resampling.BICUBIC)


def rounded_mask(size, radius):
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), radius=radius, fill=255)
    return mask


def centered_text(draw, text, font, center, fill):
    box = draw.textbbox((0, 0), text, font=font)
    w, h = box[2] - box[0], box[3] - box[1]
    draw.text((center[0] - w / 2 - box[0], center[1] - h / 2 - box[1]),
              text, font=font, fill=fill)


def make_background(palette, flat=False):
    bg = linear_gradient(S, palette["bg_top"], palette["bg_bottom"], diagonal=not flat)
    glow = radial_gradient(S, palette["glow"], palette["bg_top"], (0.18, 0.12))
    glow_mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(glow_mask).ellipse((-S * .25, -S * .3, S * .75, S * .7), fill=70 if flat else 105)
    glow_mask = glow_mask.filter(ImageFilter.GaussianBlur(S * .12))
    bg = Image.composite(glow, bg, glow_mask).convert("RGBA")
    return bg


def add_shadow(bg, box, radius, flat=False):
    if flat:
        return bg
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    x0, y0, x1, y1 = box
    ImageDraw.Draw(shadow).rounded_rectangle(
        (x0, y0 + S * .025, x1, y1 + S * .025), radius=radius,
        fill=(0, 25, 18, 80))
    shadow = shadow.filter(ImageFilter.GaussianBlur(S * .018))
    return Image.alpha_composite(bg, shadow)


def paste_gradient_shape(bg, box, radius, inner, outer, center=(0.30, 0.24)):
    x0, y0, x1, y1 = [int(v) for v in box]
    w, h = x1 - x0, y1 - y0
    gradient = radial_gradient(max(w, h), inner, outer, center).crop((0, 0, w, h)).convert("RGBA")
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=255)
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    layer.paste(gradient, (x0, y0), mask)
    return Image.alpha_composite(bg, layer)


def draw_coin(palette, font_path, flat=False):
    bg = make_background(palette, flat=flat)
    cx = cy = S / 2
    r = S * (0.285 if flat else 0.30)
    box = (cx - r, cy - r, cx + r, cy + r)
    bg = add_shadow(bg, box, r, flat=flat)
    if flat:
        layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        d.ellipse(box, fill=(*palette["coin_outer"], 255))
        d.ellipse((cx-r*.88, cy-r*.88, cx+r*.88, cy+r*.88),
                  outline=(*palette["ring"], 255), width=int(S*.009))
        bg = Image.alpha_composite(bg, layer)
    else:
        coin_size = int(r * 2)
        coin = radial_gradient(coin_size, palette["coin_inner"], palette["coin_outer"], (0.30, 0.24)).convert("RGBA")
        mask = Image.new("L", (coin_size, coin_size), 0)
        ImageDraw.Draw(mask).ellipse((0, 0, coin_size-1, coin_size-1), fill=255)
        layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        layer.paste(coin, (int(cx-r), int(cy-r)), mask)
        bg = Image.alpha_composite(bg, layer)
        d = ImageDraw.Draw(bg)
        d.ellipse(box, outline=(*palette["rim"], 220), width=int(S*.010))
        d.ellipse((cx-r*.89, cy-r*.89, cx+r*.89, cy+r*.89),
                  outline=(*palette["ring"], 115), width=int(S*.005))
        shine = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        ImageDraw.Draw(shine).ellipse(
            (cx-r*.78, cy-r*.82, cx+r*.15, cy-r*.05),
            fill=(255, 250, 211, 60))
        shine = shine.filter(ImageFilter.GaussianBlur(S*.045))
        bg = Image.alpha_composite(bg, shine)
    d = ImageDraw.Draw(bg)
    font = ImageFont.truetype(font_path, int(r * 1.35))
    centered_text(d, "R", font, (cx, cy-r*.035), (*palette["ink"], 255))
    return bg


def draw_bill(palette, font_path):
    bg = make_background(palette)
    note_rim = palette["ink"]
    note_ring = (225, 240, 214)
    cx = cy = S / 2
    w, h = S * .78, S * .46
    box = (cx-w/2, cy-h/2, cx+w/2, cy+h/2)
    bg = add_shadow(bg, box, S*.022)

    # Pale green paper and a dark-green border keep the bill distinct
    # from the gold coins while retaining small-size readability.
    x0, y0, x1, y1 = [int(v) for v in box]
    paper_w, paper_h = x1-x0, y1-y0
    paper = Image.linear_gradient("L").resize((paper_w, paper_h))
    paper = ImageOps.colorize(
        paper, black=(252, 252, 242), white=(198, 222, 190)).convert("RGBA")
    mask = Image.new("L", (paper_w, paper_h), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, paper_w-1, paper_h-1), radius=int(S*.022), fill=255)
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    layer.paste(paper, (x0, y0), mask)
    bg = Image.alpha_composite(bg, layer)

    d = ImageDraw.Draw(bg)
    d.rounded_rectangle(box, radius=S*.022, outline=(*note_rim, 240),
                        width=int(S*.008))
    inner = (box[0]+S*.018, box[1]+S*.018,
             box[2]-S*.018, box[3]-S*.018)
    d.rounded_rectangle(inner, radius=S*.016, outline=(*note_ring, 190),
                        width=int(S*.004))

    # Subtle non-text banknote details: corner ornaments, dotted
    # security strips, and short rules. R remains the only text.
    ornament = S*.035
    for x in (box[0]+S*.055, box[2]-S*.055):
        for y in (box[1]+S*.055, box[3]-S*.055):
            sx = 1 if x < cx else -1
            sy = 1 if y < cy else -1
            d.line((x, y, x+sx*ornament, y),
                   fill=(*note_rim, 180), width=int(S*.003))
            d.line((x, y, x, y+sy*ornament),
                   fill=(*note_rim, 180), width=int(S*.003))
    for x in (box[0]+S*.12, box[2]-S*.12):
        d.line((x, cy-S*.12, x, cy+S*.12),
               fill=(*note_rim, 170), width=int(S*.002))
        for offset in (-.09, -.045, 0, .045, .09):
            y = cy + S*offset
            d.ellipse((x-S*.005, y-S*.005, x+S*.005, y+S*.005),
                      fill=(*note_rim, 180))
    for y in (cy-S*.17, cy+S*.17):
        d.line((cx-S*.10, y, cx+S*.10, y),
               fill=(*note_rim, 170), width=int(S*.003))

    font = ImageFont.truetype(font_path, int(S*.30))
    centered_text(d, "R", font, (cx, cy), (*palette["ink"], 255))
    return bg


def draw_card(palette, font_path):
    bg = make_background(OCEAN)
    cx = cy = S / 2
    w, h = S * .74, S * .46
    box = (cx-w/2, cy-h/2, cx+w/2, cy+h/2)
    bg = add_shadow(bg, box, S*.060)
    bg = paste_gradient_shape(bg, box, S*.060, palette["coin_inner"], palette["coin_outer"])
    d = ImageDraw.Draw(bg)
    d.rounded_rectangle(box, radius=S*.060, outline=(*palette["rim"], 240), width=int(S*.010))
    # Magnetic stripe, chip, and a large R make this unmistakably a card.
    stripe = (box[0]+S*.018, box[1]+S*.075, box[2]-S*.018, box[1]+S*.145)
    d.rounded_rectangle(stripe, radius=S*.012, fill=(*palette["ink"], 230))
    chip = (box[0]+S*.065, box[1]+S*.185, box[0]+S*.185, box[1]+S*.285)
    d.rounded_rectangle(chip, radius=S*.018, outline=(*palette["rim"], 230), width=int(S*.007))
    d.line((chip[0]+S*.035, chip[1], chip[0]+S*.035, chip[3]), fill=(*palette["rim"], 180), width=int(S*.004))
    d.line((chip[0], chip[1]+S*.035, chip[2], chip[1]+S*.035), fill=(*palette["rim"], 180), width=int(S*.004))
    font = ImageFont.truetype(font_path, int(h*.62))
    centered_text(d, "R", font, (cx+S*.09, cy+S*.075), (*palette["ink"], 255))
    return bg


STYLES = {
    # The primary icon is the user's preferred Bookman coin.
    "AppIcon": {"motif": "coin", "font": FONT_BOOKMAN, "palette": GREEN, "flat": False},
    "AppIcon-Lato": {"motif": "coin", "font": FONT_LATO, "palette": GREEN, "flat": False},
    "AppIcon-Flat": {"motif": "coin", "font": FONT_BOOKMAN, "palette": GREEN, "flat": True},
    "AppIcon-Ocean": {"motif": "coin", "font": FONT_BOOKMAN, "palette": OCEAN, "flat": False},
    "AppIcon-Bill": {"motif": "bill", "font": FONT_BOOKMAN, "palette": GREEN, "flat": False},
    "AppIcon-Card": {"motif": "card", "font": FONT_BOOKMAN, "palette": OCEAN, "flat": False},
}

# filename suffix, pixel size, idiom, scale
ICON_SIZES = [
    ("20x20@2x", 40, "iphone", "2x"), ("20x20@3x", 60, "iphone", "3x"),
    ("29x29@1x", 29, "iphone", "1x"), ("29x29@2x", 58, "iphone", "2x"),
    ("29x29@3x", 87, "iphone", "3x"), ("40x40@2x", 80, "iphone", "2x"),
    ("40x40@3x", 120, "iphone", "3x"), ("60x60@2x", 120, "iphone", "2x"),
    ("60x60@3x", 180, "iphone", "3x"),
    ("20x20@1x", 20, "ipad", "1x"), ("20x20@2x", 40, "ipad", "2x"),
    ("29x29@1x", 29, "ipad", "1x"), ("29x29@2x", 58, "ipad", "2x"),
    ("29x29@3x", 87, "ipad", "3x"), ("40x40@1x", 40, "ipad", "1x"),
    ("40x40@2x", 80, "ipad", "2x"), ("40x40@3x", 120, "ipad", "3x"),
    ("76x76@1x", 76, "ipad", "1x"), ("76x76@2x", 152, "ipad", "2x"),
    ("83.5x83.5@2x", 167, "ipad", "2x"),
]


def make_master(name, spec):
    if spec["motif"] == "bill":
        return draw_bill(spec["palette"], spec["font"])
    if spec["motif"] == "card":
        return draw_card(spec["palette"], spec["font"])
    return draw_coin(spec["palette"], spec["font"], flat=spec["flat"])


def write_icon_set(name, master):
    folder = os.path.join(ASSETS, name + ".appiconset")
    os.makedirs(folder, exist_ok=True)
    entries = []
    # App Store marketing icons must be opaque RGB, without an alpha channel.
    opaque_master = master.convert("RGB")
    for suffix, px, idiom, scale in ICON_SIZES:
        size = suffix.split("@")[0]
        filename = f"{name}-{suffix}.png"
        opaque_master.resize((px, px), Image.Resampling.LANCZOS).save(os.path.join(folder, filename))
        entries.append({"filename": filename, "idiom": idiom, "scale": scale, "size": size})
    entries.append({"filename": f"{name}-1024x1024.png", "idiom": "ios-marketing",
                    "scale": "1x", "size": "1024x1024"})
    opaque_master.resize((1024, 1024), Image.Resampling.LANCZOS).save(
        os.path.join(folder, f"{name}-1024x1024.png"))
    contents = {"images": entries, "info": {"author": "xcode", "version": 1}}
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump(contents, f, indent=2)


def write_preview(name, master):
    folder = os.path.join(ASSETS, name + "-Preview.imageset")
    os.makedirs(folder, exist_ok=True)
    preview = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    preview.paste(master, (0, 0), rounded_mask(S, int(S*.225)))
    preview = preview.resize((512, 512), Image.Resampling.LANCZOS)
    filename = name + "-Preview.png"
    preview.save(os.path.join(folder, filename))
    contents = {"images": [{"filename": filename, "idiom": "universal"}],
                "info": {"author": "xcode", "version": 1}}
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump(contents, f, indent=2)


def main():
    for name, spec in STYLES.items():
        master = make_master(name, spec)
        write_icon_set(name, master)
        write_preview(name, master)
        print(f"generated {name}")
    print(f"wrote icon pack to {ASSETS}")


if __name__ == "__main__":
    main()
