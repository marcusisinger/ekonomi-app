#!/usr/bin/env python3
"""Compose App Store promo screenshots (1206x2622, iPhone "medium display")
from raw simulator screenshots in promo/raw/{sv,en}/ (one set per locale —
the app UI inside the phone frame must be in that locale). Deep-green brand
backdrop, phone in a bezel with shadow, headline + subtext above. Outputs
promo/{sv,en}/N-*.png, plus landscape 5244x2950 header / search-results
assets in promo/landscape/{sv,en}/header.png (home screen) and
promo/landscape/{sv,en}/search.png (loans screen).

The design canvas is 1320x2868 and the final image is downscaled to
1206x2622: ASC accepts only 1206x2622 / 1179x2556 for the required
medium-display set (1320x2868 is the optional large-display set, and Apple
scales the medium set up for it). One pixel off and ASC refuses the file.

Usage: python3 promo/make_promo.py
"""
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from pathlib import Path

W, H = 1320, 2868
OUT_W, OUT_H = 1206, 2622
ROOT = Path(__file__).parent
RAW = ROOT / "raw"

GREEN_TOP = (10, 52, 36)      # #0A3424 app-icon dark green
GREEN_BOT = (20, 88, 61)      # #14503D app-icon light green
GLOW = (30, 122, 90)          # teal glow behind phone
GOLD = (232, 184, 75)         # #E8B84B accent
WHITE = (255, 255, 255)
MINT = (201, 228, 214)

# Fonts live in the repo (promo/fonts/) so this runs on macOS and Linux alike.
FDIR = ROOT / "fonts"
def font(name, size):
    return ImageFont.truetype(str(FDIR / name), size)

BOLD = "InterDisplay-Bold.otf"
REG = "InterDisplay-Regular.otf"
SEMI = "InterDisplay-SemiBold.otf"

# Headline lines: list of (text, is_gold) segments. Subtext below.
SCREENS = {
    "sv": [
        ("tab0.png", "1-home",
         [[("Hela hushållets ", False), ("ekonomi", True)],
          [("på ett ställe", False)]],
         "Lån, budget och inkomst i en snabb översikt."),
        ("tab1.png", "2-income",
         [[("Din ", False), ("lön efter skatt", True)]],
         "Med Skatteverkets aktuella tabeller, per kommun."),
        ("tab2.png", "3-budget",
         [[("Bygg en budget", False), (" som håller", True)]],
         "Kategorier, saldo och förslag på nästa steg."),
        ("tab3.png", "4-loans",
         [[("Vad bankerna inte vill", False)],
          [("att du ska ", False), ("veta", True)]],
         "Ränta, amortering och när skulden är borta."),
        ("fkassa.png", "5-trial",
         [[("Planera din ", False), ("föräldrapenning", True)],
          [("i en kalender", False)]],
         "Planeringskalender och månadsöversikt på ett ställe."),
    ],
    "en": [
        ("tab0.png", "1-home",
         [[("Your whole", False), (" household", True)],
          [("economy, in one place", False)]],
         "Loans, budget and income at a glance."),
        ("tab1.png", "2-income",
         [[("Your ", False), ("take-home pay", True)]],
         "With Skatteverket's current tax tables, by municipality."),
        ("tab2.png", "3-budget",
         [[("Build a budget", False), (" that sticks", True)]],
         "Categories, balance and ideas for what to do next."),
        ("tab3.png", "4-loans",
         [[("What the banks don't want", False)],
          [("you to ", False), ("know", True)]],
         "Interest, amortization and when the debt is gone."),
        ("fkassa.png", "5-trial",
         [[("Plan your ", False), ("parental leave", True)],
          [("in one place", False)]],
         "Planning calendar and monthly breakdown in one place."),
    ],
}


def gradient_bg():
    img = Image.new("RGB", (W, H), GREEN_TOP)
    px = img.load()
    for y in range(H):
        t = y / (H - 1)
        # diagonal-ish: blend by y and slight x influence handled after
        c = tuple(int(GREEN_TOP[i] + (GREEN_BOT[i] - GREEN_TOP[i]) * t) for i in range(3))
        for x in range(W):
            px[x, y] = c
    # subtle diagonal lightening top-right
    overlay = Image.new("L", (W, H), 0)
    od = ImageDraw.Draw(overlay)
    od.ellipse([W * 0.35, -H * 0.35, W * 1.5, H * 0.35], fill=70)
    overlay = overlay.filter(ImageFilter.GaussianBlur(200))
    img = Image.blend(img, Image.new("RGB", (W, H), (32, 110, 82)), 0)
    img = Image.composite(img, Image.new("RGB", (W, H), (32, 110, 82)), overlay.point(lambda v: v // 3))
    return img.convert("RGBA")


def add_glow(img, cx, cy, radius):
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([cx - radius, cy - radius, cx + radius, cy + radius], fill=GLOW + (110,))
    glow = glow.filter(ImageFilter.GaussianBlur(160))
    img.alpha_composite(glow)


def add_rings(draw):
    # faint decorative rings, mostly off-canvas top-left and bottom-right
    for cx, cy, r, a in [(-70, 130, 210, 34), (-70, 130, 320, 20),
                         (W + 70, H - 130, 230, 34), (W + 70, H - 130, 340, 20)]:
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(255, 255, 255, a), width=3)


def text_width(draw, segs, fnt):
    return sum(draw.textlength(t, font=fnt) for t, _ in segs)


def draw_centered_lines(draw, lines, y, size, line_gap=18):
    fnt = font(BOLD, size)
    # shrink until widest line fits 1120px
    while size > 48 and max(text_width(draw, ln, fnt) for ln in lines) > 1120:
        size -= 4
        fnt = font(BOLD, size)
    for ln in lines:
        total = text_width(draw, ln, fnt)
        x = (W - total) / 2
        for t, gold in ln:
            draw.text((x, y), t, font=fnt, fill=GOLD if gold else WHITE)
            x += draw.textlength(t, font=fnt)
        y += size + line_gap
    return y, size


FRAME = ROOT / "frames" / "iphone-16-pro-frame.png"
# Measured from the frame PNG (FeatureFrame, free for commercial use):
# screen hole is 1206x2624 at x=188, y=141. The site's "y 142" leaves a
# 1px gap; stretching the 2622px capture to 2624 is invisible.
HOLE_X, HOLE_Y, HOLE_W, HOLE_H = 188, 141, 1206, 2624

def build_phone_layer(path):
    """Framed phone at natural size (1690x3093), before any scaling."""
    frame = Image.open(FRAME).convert("RGBA")
    shot = Image.open(RAW / path).convert("RGB").resize((HOLE_W, HOLE_H), Image.LANCZOS)
    # Clip the shot to the hole's rounded-corner shape. A rectangular shot
    # pasted at the hole bbox would poke white sharp corners out past the
    # body silhouette at all four corners.
    fa = frame.getchannel("A").load()
    hole_mask = Image.new("L", frame.size, 0)
    hm = hole_mask.load()
    # The hole is the transparent run *between* the left and right bezel on
    # each row. Transparent pixels outside the body (the soft shadow) must
    # stay empty, or the shot's sharp corners show past the silhouette.
    for y in range(HOLE_Y, HOLE_Y + HOLE_H):
        # Rim (side rails / top / bottom bands) lies outside the hole bbox,
        # so scan the full width to find the bracketing opaque pixels.
        first = last = None
        for x in range(frame.width):
            if fa[x, y] >= 128:
                if first is None:
                    first = x
                last = x
        if first is None:
            continue
        for x in range(first, last + 1):
            if fa[x, y] < 128:
                hm[x, y] = 255
    layer = Image.new("RGBA", frame.size, (0, 0, 0, 0))
    layer.paste(shot, (HOLE_X, HOLE_Y),
                hole_mask.crop((HOLE_X, HOLE_Y, HOLE_X + HOLE_W, HOLE_Y + HOLE_H)))
    layer.alpha_composite(frame)  # bezel, Dynamic Island, buttons, own shadow
    return layer


def phone_layer(path, top, bottom_margin):
    layer = build_phone_layer(path)
    max_h = H - top - bottom_margin
    scale = max_h / layer.height
    return layer.resize((round(layer.width * scale), max_h), Image.LANCZOS)


def compose(locale, shot, out_name, headline, sub):
    img = gradient_bg()
    # header budget: kicker ~150, headline starts 230; phone below subtext
    top = 630
    # glow centered on phone area
    phone_h = H - top - 84
    add_glow(img, W // 2, top + phone_h // 2, 620)
    draw = ImageDraw.Draw(img)
    add_rings(draw)

    # kicker
    kf = font(SEMI, 38)
    kicker = "R I K S D A L E R"
    draw.text(((W - draw.textlength(kicker, font=kf)) / 2, 148), kicker, font=kf, fill=GOLD)

    # headline
    y, hsize = draw_centered_lines(draw, headline, 232, 112)
    y += 34
    # subtext (auto-shrink)
    sf = font(REG, 48)
    while draw.textlength(sub, font=sf) > 1080 and sf.size > 30:
        sf = font(REG, sf.size - 2)
    draw.text(((W - draw.textlength(sub, font=sf)) / 2, y), sub, font=sf, fill=MINT)

    # phone (frame PNG already includes its own soft shadow)
    layer = phone_layer(shot, top, 84)
    img.alpha_composite(layer, ((W - layer.width) // 2, top))

    out = ROOT / locale / f"{out_name}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").resize((OUT_W, OUT_H), Image.LANCZOS).save(out, optimize=True)
    print("wrote", out)


for locale, screens in SCREENS.items():
    for shot, name, headline, sub in screens:
        compose(locale, f"{locale}/{shot}", name, headline, sub)

# --- Landscape header / search-results assets ---------------------------------
# 5244x2950 (16:9) is accepted for both the App Store header and the search
# results asset, so one file per locale covers both slots. Headline on the
# left, phone on the right; reuses the home screen and headline of each locale.
LAND_W, LAND_H = 5244, 2950


def gradient_bg_landscape(w, h):
    # Vertical gradient via a 1px strip, then stretch — the per-pixel loop
    # over 15.5M pixels would take minutes.
    strip = Image.new("RGB", (1, h))
    px = strip.load()
    for y in range(h):
        t = y / (h - 1)
        px[0, y] = tuple(int(GREEN_TOP[i] + (GREEN_BOT[i] - GREEN_TOP[i]) * t) for i in range(3))
    img = strip.resize((w, h), Image.BILINEAR).convert("RGBA")
    overlay = Image.new("L", (w, h), 0)
    od = ImageDraw.Draw(overlay)
    od.ellipse([w * 0.5, -h * 0.4, w * 1.4, h * 0.4], fill=70)
    overlay = overlay.filter(ImageFilter.GaussianBlur(400))
    # Image.composite returns RGB (mode of the second image); restore RGBA
    # so alpha_composite works on the result.
    return Image.composite(img, Image.new("RGB", (w, h), (32, 110, 82)),
                           overlay.point(lambda v: v // 3)).convert("RGBA")


def draw_left_lines(draw, lines, x, y, size, max_width, line_gap=30):
    fnt = font(BOLD, size)
    while size > 48 and max(text_width(draw, ln, fnt) for ln in lines) > max_width:
        size -= 4
        fnt = font(BOLD, size)
    for ln in lines:
        cx = x
        for t, gold in ln:
            draw.text((cx, y), t, font=fnt, fill=GOLD if gold else WHITE)
            cx += draw.textlength(t, font=fnt)
        y += size + line_gap
    return y, size


def compose_landscape(locale, shot, headline, sub, out_name):
    w, h = LAND_W, LAND_H
    img = gradient_bg_landscape(w, h)
    phone_h = h - 360
    phone_w = round(phone_h * 1690 / 3093)
    px, py = w - phone_w - 340, (h - phone_h) // 2
    # soft glow behind the phone
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([px + phone_w // 2 - 950, py + phone_h // 2 - 950,
                px + phone_w // 2 + 950, py + phone_h // 2 + 950],
               fill=GLOW + (110,))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(320)))
    draw = ImageDraw.Draw(img)
    for cx, cy, r, a in [(-260, 380, 380, 34), (-260, 380, 560, 20)]:
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(255, 255, 255, a), width=6)
    kf = font(SEMI, 80)
    # Text block vertically centered against the phone (block ~850px tall).
    draw.text((320, 1050), "R I K S D A L E R", font=kf, fill=GOLD)
    y, _ = draw_left_lines(draw, headline, 320, 1230, 200, px - 320 - 160)
    y += 70
    sf = font(REG, 96)
    while draw.textlength(sub, font=sf) > px - 320 - 160 and sf.size > 40:
        sf = font(REG, sf.size - 4)
    draw.text((320, y), sub, font=sf, fill=MINT)
    layer = build_phone_layer(shot)
    scale = phone_h / layer.height
    layer = layer.resize((round(layer.width * scale), phone_h), Image.LANCZOS)
    img.alpha_composite(layer, (px, py))
    out = ROOT / "landscape" / locale / f"{out_name}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(out, optimize=True)
    print("wrote", out)


for locale, screens in SCREENS.items():
    shot, _name, headline, sub = screens[0]  # home -> header slot
    compose_landscape(locale, f"{locale}/{shot}", headline, sub, "header")
    shot, _name, headline, sub = screens[3]  # loans -> search-results slot
    compose_landscape(locale, f"{locale}/{shot}", headline, sub, "search")
