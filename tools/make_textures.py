#!/usr/bin/env python3
"""Vygeneruje textúry sveta, logo a ikony v palete hlavného robota
(čierny kov, červené a azúrové svetlá).

Spustenie z koreňa projektu:  python tools/make_textures.py
Potrebuje:                    pip install pillow
"""
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "assets", "textures")
UI = os.path.join(ROOT, "assets", "ui")
FONT = os.path.join(ROOT, "assets", "fonts", "NotoSans.ttf")

TILE = 64
RED = (255, 48, 64)
CYAN = (40, 230, 255)
WHITE = (235, 245, 255)


def bold(size):
    font = ImageFont.truetype(FONT, size)
    font.set_variation_by_name("Bold")
    return font


def metal(rng, base=70, noise=10):
    """Tmavý kov s jemným šumom. Svetlo a farbu mu pridajú farby vrcholov levelu."""
    img = Image.new("RGB", (TILE, TILE))
    px = img.load()
    for y in range(TILE):
        for x in range(TILE):
            v = max(0, min(255, base + rng.randint(-noise, noise)))
            px[x, y] = (v, v, min(255, v + 6))
    return img.filter(ImageFilter.GaussianBlur(0.6))


def bevel(d, box, hi=130, lo=20):
    x0, y0, x1, y1 = box
    d.line((x0, y0, x1, y0), fill=(hi, hi, hi + 8))
    d.line((x0, y0, x0, y1), fill=(hi, hi, hi + 8))
    d.line((x1, y0, x1, y1), fill=(lo, lo, lo))
    d.line((x0, y1, x1, y1), fill=(lo, lo, lo))


def bolts(d, inset=5):
    for x in (inset, TILE - inset - 1):
        for y in (inset, TILE - inset - 1):
            d.rectangle((x - 1, y - 1, x + 1, y + 1), fill=(150, 150, 160))


def new_emission():
    return Image.new("RGB", (TILE, TILE), (0, 0, 0))


def make_atlas():
    """Atlas 4x4 po 64 px + rovnako veľká mapa žiarenia (iba svetlá)."""
    rng = random.Random(12)
    tiles = []

    def add(albedo, emission=None):
        tiles.append((albedo, emission or new_emission()))

    # 0 podlaha – plech
    t = metal(rng, 62)
    d = ImageDraw.Draw(t)
    bevel(d, (0, 0, 63, 63), 110, 18)
    d.line((32, 0, 32, 63), fill=(30, 30, 34))
    bolts(d)
    add(t)

    # 1 podlaha – mriežka
    t = metal(rng, 50)
    d = ImageDraw.Draw(t)
    for y in range(6, 60, 7):
        d.rectangle((5, y, 58, y + 3), fill=(12, 12, 16))
    bevel(d, (0, 0, 63, 63), 100, 15)
    add(t)

    # 2 podlaha – výstražné pruhy
    t = metal(rng, 40)
    d = ImageDraw.Draw(t)
    for i in range(-64, 128, 22):
        d.polygon([(i, 0), (i + 11, 0), (i + 75, 64), (i + 64, 64)], fill=(150, 30, 40))
    bevel(d, (0, 0, 63, 63), 100, 15)
    add(t)

    # 3 strop – panel
    t = metal(rng, 48)
    d = ImageDraw.Draw(t)
    d.rectangle((5, 5, 58, 58), outline=(20, 20, 24), width=2)
    bolts(d, 3)
    add(t)

    # 4 strop – azúrové svetlo
    t = metal(rng, 44)
    e = new_emission()
    d, de = ImageDraw.Draw(t), ImageDraw.Draw(e)
    d.rectangle((6, 24, 57, 39), fill=(200, 240, 250))
    de.rectangle((6, 24, 57, 39), fill=CYAN)
    d.rectangle((4, 22, 59, 41), outline=(18, 18, 22), width=2)
    add(t, e)

    # 5 stena – panel
    t = metal(rng, 72)
    d = ImageDraw.Draw(t)
    bevel(d, (0, 0, 63, 63))
    d.rectangle((8, 8, 55, 55), outline=(35, 35, 40), width=2)
    d.rectangle((14, 14, 49, 28), fill=(52, 52, 58))
    bolts(d)
    add(t)

    # 6 stena – červený pás
    t = metal(rng, 64)
    e = new_emission()
    d, de = ImageDraw.Draw(t), ImageDraw.Draw(e)
    bevel(d, (0, 0, 63, 63))
    d.rectangle((0, 40, 63, 45), fill=(255, 120, 130))
    de.rectangle((0, 40, 63, 45), fill=RED)
    d.rectangle((10, 8, 53, 30), outline=(35, 35, 40), width=2)
    add(t, e)

    # 7 stena – azúrový pás
    t = metal(rng, 64)
    e = new_emission()
    d, de = ImageDraw.Draw(t), ImageDraw.Draw(e)
    bevel(d, (0, 0, 63, 63))
    d.rectangle((0, 18, 63, 22), fill=(170, 245, 255))
    de.rectangle((0, 18, 63, 22), fill=CYAN)
    d.rectangle((10, 32, 53, 55), outline=(35, 35, 40), width=2)
    add(t, e)

    # 8 stena – vetranie
    t = metal(rng, 66)
    d = ImageDraw.Draw(t)
    bevel(d, (0, 0, 63, 63))
    d.rectangle((9, 10, 54, 53), fill=(16, 16, 20))
    for y in range(14, 52, 6):
        d.rectangle((11, y, 52, y + 2), fill=(90, 90, 98))
    bolts(d, 4)
    add(t)

    # 9 stena – serverový stojan s blikajúcimi diódami
    t = metal(rng, 30, 6)
    e = new_emission()
    d, de = ImageDraw.Draw(t), ImageDraw.Draw(e)
    for y in range(3, 64, 10):
        d.rectangle((3, y, 60, y + 7), fill=(22, 22, 28), outline=(55, 55, 62))
        for x in range(8, 56, 6):
            if rng.random() < 0.55:
                c = rng.choice([RED, CYAN, CYAN, (90, 255, 140)])
                d.rectangle((x, y + 3, x + 1, y + 4), fill=c)
                de.rectangle((x, y + 3, x + 1, y + 4), fill=c)
    add(t, e)

    # 10 stena – potrubie
    t = metal(rng, 50)
    d = ImageDraw.Draw(t)
    for x, w, tone in ((8, 12, 120), (26, 7, 90), (40, 14, 110)):
        for i in range(w):
            k = 0.35 + 0.65 * (1 - abs(i - w / 2) / (w / 2))
            c = int(tone * k)
            d.line((x + i, 0, x + i, 63), fill=(c, c, c + 6))
    d.rectangle((4, 30, 60, 35), fill=(30, 30, 34))
    add(t)

    # 11 dvere s červeným zámkom
    t = metal(rng, 58)
    e = new_emission()
    d, de = ImageDraw.Draw(t), ImageDraw.Draw(e)
    d.rectangle((30, 0, 33, 63), fill=(14, 14, 18))
    for x in (6, 38):
        d.rectangle((x, 8, x + 19, 55), outline=(32, 32, 38), width=2)
    d.rectangle((26, 27, 37, 36), fill=(255, 110, 120))
    de.rectangle((26, 27, 37, 36), fill=RED)
    add(t, e)

    # 12 stena – obrazovka so zlomkom
    t = metal(rng, 56)
    e = new_emission()
    d, de = ImageDraw.Draw(t), ImageDraw.Draw(e)
    bevel(d, (0, 0, 63, 63))
    d.rectangle((7, 8, 56, 50), fill=(6, 16, 20), outline=(30, 30, 36))
    font = bold(15)
    for target in (d, de):
        target.text((22, 18), "6", font=font, fill=CYAN, anchor="mm")
        target.rectangle((15, 28, 29, 29), fill=CYAN)
        target.text((22, 39), "8", font=font, fill=CYAN, anchor="mm")
        target.text((35, 29), "=", font=font, fill=WHITE, anchor="mm")
        target.text((47, 18), "3", font=font, fill=RED, anchor="mm")
        target.rectangle((40, 28, 54, 29), fill=RED)
        target.text((47, 39), "4", font=font, fill=RED, anchor="mm")
    add(t, e)

    # 13 stena – binárny výpis (easter egg 101 = 5)
    t = metal(rng, 40)
    e = new_emission()
    d, de = ImageDraw.Draw(t), ImageDraw.Draw(e)
    d.rectangle((5, 5, 58, 58), fill=(8, 10, 14), outline=(40, 40, 46))
    small = bold(9)
    for i, line in enumerate(("0110", "101=5", "1001", "0011")):
        color = RED if "=" in line else (60, 200, 230)
        d.text((9, 9 + i * 12), line, font=small, fill=color)
        de.text((9, 9 + i * 12), line, font=small, fill=color)
    add(t, e)

    # 14 stena – horný nosník
    t = metal(rng, 46)
    d = ImageDraw.Draw(t)
    d.rectangle((0, 0, 63, 12), fill=(28, 28, 32))
    d.rectangle((0, 52, 63, 63), fill=(28, 28, 32))
    for i in range(0, 64, 16):
        d.line((i, 12, i + 16, 52), fill=(30, 30, 34), width=3)
    add(t)

    # 15 stena – výstraha
    t = metal(rng, 60)
    e = new_emission()
    d, de = ImageDraw.Draw(t), ImageDraw.Draw(e)
    bevel(d, (0, 0, 63, 63))
    d.polygon([(32, 8), (52, 42), (12, 42)], fill=(200, 40, 50), outline=(20, 20, 20))
    de.polygon([(32, 8), (52, 42), (12, 42)], fill=(120, 20, 26))
    d.rectangle((30, 18, 33, 31), fill=(15, 15, 15))
    d.rectangle((30, 34, 33, 37), fill=(15, 15, 15))
    add(t)

    albedo = Image.new("RGB", (TILE * 4, TILE * 4))
    emission = Image.new("RGB", (TILE * 4, TILE * 4))
    for i, (a, e) in enumerate(tiles):
        pos = ((i % 4) * TILE, (i // 4) * TILE)
        albedo.paste(a, pos)
        emission.paste(e, pos)
    albedo.save(os.path.join(TEX, "station_albedo.png"))
    emission.save(os.path.join(TEX, "station_emission.png"))


def make_logo():
    """Logo sa kreslí malé a zväčší bez vyhladenia, aby bolo pixelové ako zvyšok hry."""
    w, h = 300, 56
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    font = bold(40)
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(glow).text((w / 2, h / 2), "FRAKTALITY", font=font, fill=RED + (255,), anchor="mm")
    glow = glow.filter(ImageFilter.GaussianBlur(3))
    img.alpha_composite(glow)
    d = ImageDraw.Draw(img)
    d.text((w / 2 + 2, h / 2 + 2), "FRAKTALITY", font=font, fill=(20, 4, 10, 255), anchor="mm")
    d.text((w / 2, h / 2), "FRAKTALITY", font=font, fill=WHITE + (255,), anchor="mm")
    # Azúrová zlomková čiara cez stred nápisu
    d.rectangle((14, h // 2 - 1, w - 14, h // 2), fill=CYAN + (220,))
    img = img.resize((w * 3, h * 3), Image.NEAREST)
    img.save(os.path.join(UI, "logo.png"))


def make_icon():
    img = Image.new("RGBA", (32, 32), (10, 10, 14, 255))
    d = ImageDraw.Draw(img)
    font = bold(13)
    d.text((16, 9), "1", font=font, fill=WHITE, anchor="mm")
    d.rectangle((8, 15, 23, 16), fill=CYAN)
    d.text((16, 23), "2", font=font, fill=RED, anchor="mm")
    d.rectangle((0, 0, 31, 31), outline=CYAN)
    img.resize((128, 128), Image.NEAREST).save(os.path.join(ROOT, "icon.png"))


def frame(w, h):
    """Rámik panelu na 9-slice: tmavá výplň s riadkami, tenký okraj a azúrové rohy.
    Kreslí sa malý a zväčší 3x bez vyhladenia, aby sedel k pixelovému obrazu."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((1, 1, w - 2, h - 1), fill=(5, 7, 11, 238))
    for y in range(3, h - 1, 2):
        d.line((2, y, w - 3, y), fill=(10, 16, 22, 238))
    d.rectangle((1, 1, w - 2, h - 1), outline=CYAN + (90,))
    k = 6
    for x0, y0, dx, dy in ((0, 0, 1, 1), (w - 1, 0, -1, 1), (0, h - 1, 1, -1), (w - 1, h - 1, -1, -1)):
        d.line((x0, y0, x0 + dx * k, y0), fill=CYAN + (255,))
        d.line((x0, y0, x0, y0 + dy * k), fill=CYAN + (255,))
    return img.resize((w * 3, h * 3), Image.NEAREST)


def terminal(w, h):
    """Okno terminálu pre pole na odpoveď: lišta s tromi svetielkami vpravo hore
    a čierno-zelená obrazovka s riadkami. 9-slice okraje: 2/8/11/2 px pred zväčšením."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, w - 1, h - 1), fill=(2, 9, 5, 245), outline=(70, 84, 92, 255))
    for y in range(9, h - 1, 2):
        d.line((1, y, w - 2, y), fill=(5, 18, 10, 245))
    d.rectangle((1, 1, w - 2, 6), fill=(26, 34, 42, 255))
    d.line((1, 7, w - 2, 7), fill=CYAN + (120,))
    for i, color in enumerate((RED, (255, 190, 60), (80, 255, 120))):
        x = w - 10 + i * 3
        d.rectangle((x, 3, x + 1, 4), fill=color + (255,))
    return img.resize((w * 3, h * 3), Image.NEAREST)


def make_frames():
    frame(24, 24).save(os.path.join(UI, "frame_panel.png"))
    terminal(24, 24).save(os.path.join(UI, "frame_answer.png"))


def main():
    os.makedirs(TEX, exist_ok=True)
    os.makedirs(UI, exist_ok=True)
    make_atlas()
    make_logo()
    make_icon()
    make_frames()
    print("Textúry vygenerované.")


if __name__ == "__main__":
    main()
