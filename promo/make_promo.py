#!/usr/bin/env python3
"""Compose App Store promo screenshots (1320x2868, 6.9") from raw simulator
screenshots in promo/raw/. Deep-green brand backdrop, phone in a bezel with
shadow, headline + subtext above. Outputs promo/{sv,en}/N-*.png.

Usage: python3 promo/make_promo.py
"""
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from pathlib import Path

W, H = 1320, 2868
ROOT = Path(__file__).parent
RAW = ROOT / "raw"

GREEN_TOP = (10, 52, 36)      # #0A3424 app-icon dark green
GREEN_BOT = (20, 88, 61)      # #14503D app-icon light green
GLOW = (30, 122, 90)          # teal glow behind phone
GOLD = (232, 184, 75)         # #E8B84B accent
WHITE = (255, 255, 255)
MINT = (201, 228, 214)

FDIR = Path("/usr/share/fonts/opentype/inter")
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
         [[("Bli ", False), ("skuldfri", True), (" snabbare", False)]],
         "Ränta, amortering och när skulden är borta."),
        ("paywall.png", "5-pro",
         [[("Pro för ", False), ("hela familjen", True)]],
         "Obegränsade medlemmar, lån och kategorier."),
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
         [[("Become ", False), ("debt-free", True), (" faster", False)]],
         "Interest, amortization and when the debt is gone."),
        ("paywall.png", "5-pro",
         [[("Pro for the ", False), ("whole family", True)]],
         "Unlimited members, loans and categories."),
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


def phone_layer(path, top, bottom_margin):
    shot = Image.open(RAW / path).convert("RGB")
    max_h = H - top - bottom_margin
    scale = max_h / shot.height
    pw, ph = round(shot.width * scale), max_h
    shot = shot.resize((pw, ph), Image.LANCZOS)
    bezel, side = 12, 8  # side = room for physical buttons
    ox, oy = bezel + side, bezel
    cw, ch = pw + bezel * 2 + side * 2, ph + bezel * 2
    layer = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # physical side buttons (dark titanium)
    btn = (42, 42, 46, 255)
    d.rounded_rectangle([0, 260, side, 380], radius=4, fill=btn)   # silent switch
    d.rounded_rectangle([0, 410, side, 540], radius=4, fill=btn)   # volume up
    d.rounded_rectangle([0, 560, side, 690], radius=4, fill=btn)   # volume down
    d.rounded_rectangle([cw - side, 300, cw, 470], radius=4, fill=btn)  # power
    d.rounded_rectangle([side, 0, cw - side, ch], radius=96, fill=(13, 13, 15, 255))
    mask = Image.new("L", (pw, ph), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, pw, ph], radius=84, fill=255)
    layer.paste(shot, (ox, oy), mask)
    # Dynamic Island (raw simulator captures have no notch/island)
    iw, ih = 252, 56
    d.rounded_rectangle([ox + (pw - iw) // 2, oy + 16, ox + (pw - iw) // 2 + iw, oy + 16 + ih],
                        radius=ih // 2, fill=(0, 0, 0, 255))
    return layer, cw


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

    # phone with shadow
    layer, pw = phone_layer(shot, top, 84)
    shadow = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([0, 0, pw, layer.height], radius=96, fill=(0, 0, 0, 140))
    shadow = shadow.filter(ImageFilter.GaussianBlur(24))
    px = (W - pw) // 2
    img.alpha_composite(shadow, (px, top + 12))
    img.alpha_composite(layer, (px, top))

    out = ROOT / locale / f"{out_name}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(out, optimize=True)
    print("wrote", out)


for locale, screens in SCREENS.items():
    for shot, name, headline, sub in screens:
        compose(locale, shot, name, headline, sub)
