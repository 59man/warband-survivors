# Phase E: the owner's card-layout mockups (A, B, C) drawn over build/shots/regi/now_15s.png
# (take it first: xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -- --preset=field --shot=build/shots/regi/now).
from PIL import Image, ImageDraw, ImageFont
import sys
G = "/home/_59man/Desktop/SCRIPTS_coding/game_create/"
base = Image.open(G + "build/shots/regi/now_15s.png").convert("RGB")
OUT = G + "build/shots/regi/"
F = G + "assets/fonts/Alegreya.ttf"
H = G + "assets/fonts/IMFeENsc28P.ttf"
PARCH = (228, 214, 176); INK = (42, 28, 16); GOLD = (224, 184, 74); BLUE = (52, 84, 150)
PANEL = (35, 38, 28); TEXT = (232, 228, 212); RED = (150, 30, 20); GREEN = (70, 120, 50)
# icons cropped from the current cards (spear, archers, rider, banner)
ICON = {k: base.crop((x + 6, 702, x + 62, 748)) for k, x in
        {"spear": 489, "bow": 567, "horse": 645, "capt": 723}.items()}
for _ic in ICON.values():
    ImageDraw.Draw(_ic).rectangle((0, 0, 21, 19), fill=_ic.getpixel((30, 44)))
PLATES = base.crop((230, 625, 1050, 688))


def font(sz, f=F):
    return ImageFont.truetype(f, sz)


def card(d, img, x, y, w, h, kind, name, men, full, morale, sel=False, grp=None, small=False):
    d.rectangle((x, y, x + w, y + h), fill=PARCH, outline=GOLD if sel else (60, 50, 40), width=3 if sel else 1)
    d.rectangle((x + 2, y + 2, x + w - 2, y + 6), fill=BLUE)
    ic = ICON[kind]
    if small:
        ic = ic.resize((38, 31))
    img.paste(ic, (x + (w - ic.width) // 2, y + 9))
    ty = y + 9 + ic.height + 1
    if not small:
        d.text((x + w // 2, ty), name, font=font(13), fill=INK, anchor="mt")
        ty += 15
    d.text((x + w // 2, ty), f"{men}/{full}" if not small else str(men), font=font(15 if not small else 14), fill=INK, anchor="mt")
    # men bar and morale bar
    by = y + h - 12
    d.rectangle((x + 5, by, x + w - 5, by + 4), fill=(90, 80, 60))
    d.rectangle((x + 5, by, x + 5 + int((w - 10) * men / full), by + 4), fill=INK)
    mc = GREEN if morale > 0.6 else (GOLD if morale > 0.3 else RED)
    d.rectangle((x + 5, by + 6, x + 5 + int((w - 10) * morale), by + 9), fill=mc)
    if grp:
        d.rectangle((x, y, x + 18, y + 18), fill=INK)
        d.text((x + 9, y + 9), str(grp), font=font(13), fill=TEXT, anchor="mm")


ARMY = [("capt", "Captain", 1, 1, 1.0), ("spear", "Spearmen", 60, 60, 0.9), ("spear", "Spearmen", 52, 60, 0.7),
        ("spear", "Swordsmen", 60, 60, 0.95), ("spear", "Swordsmen", 41, 60, 0.4), ("bow", "Archers", 60, 60, 0.9),
        ("bow", "Archers", 57, 60, 0.85), ("bow", "Crossbows", 60, 60, 0.8), ("horse", "Riders", 40, 40, 1.0),
        ("horse", "Knights", 28, 30, 0.6)]
GROUP = {"spear": 1, "bow": 2, "horse": 3, "capt": None}


def clean():
    img = base.copy()
    d = ImageDraw.Draw(img)
    # cover the old bottom bar with the field colour band
    strip = base.crop((0, 540, 1280, 620)).resize((1280, 180))
    img.paste(strip, (0, 620))
    return img, d


def title(d, t):
    d.rectangle((0, 760 - 0, 1280, 800), fill=(0, 0, 0))
    d.text((640, 780), t, font=font(20, H), fill=TEXT, anchor="mm")


# A: one row, Total War style, the plates above
img, d = clean(); d = ImageDraw.Draw(img)
w, h, gap = 74, 100, 4
x0 = 640 - (len(ARMY) * (w + gap)) // 2
img.paste(PLATES, (640 - PLATES.width // 2, 580))
for i, (k, n, m, f, mo) in enumerate(ARMY):
    card(d, img, x0 + i * (w + gap), 652, w, h, k, n, m, f, mo, sel=i in (1, 2), grp=GROUP[k])
title(d, "A  One row of regiment cards (Total War)")
img.save(OUT + "mock_A.png")

# B: grouped by class, a number tab per group
img, d = clean(); d = ImageDraw.Draw(img)
img.paste(PLATES, (640 - PLATES.width // 2, 556))
groups = [("Captain", [ARMY[0]]), ("1 Infantry", ARMY[1:5]), ("2 Ranged", ARMY[5:8]), ("3 Cavalry", ARMY[8:])]
total = sum(len(g) * (w + gap) for _, g in groups) + 18 * (len(groups) - 1)
x = 640 - total // 2
for gname, g in groups:
    gw = len(g) * (w + gap) - gap
    d.rectangle((x - 3, 646, x + gw + 3, 756), outline=(20, 18, 14), fill=PANEL)
    d.text((x + gw // 2, 640), gname, font=font(14), fill=TEXT, anchor="mb")
    for j, (k, n, m, f, mo) in enumerate(g):
        card(d, img, x + j * (w + gap), 652, w, h, k, n, m, f, mo, sel=gname.startswith("1") and j < 2)
    x += gw + gap + 18
title(d, "B  Cards grouped by class, group number on each group")
img.save(OUT + "mock_B.png")

# C: big army, small cards in two rows, at the left like Rome; plates at the bottom right
img, d = clean(); d = ImageDraw.Draw(img)
big = ARMY + ARMY[1:9] + [("spear", "Levy", 60, 60, 0.8)] * 4
sw, sh = 50, 70
per = 11
for i, (k, n, m, f, mo) in enumerate(big):
    r, c = divmod(i, per)
    card(d, img, 12 + c * (sw + 3), 608 + r * (sh + 4), sw, sh, k, n, m, f, mo, sel=i in (1, 2, 3), small=True,
         grp=GROUP[k] if c == 0 or big[i - 1][0] != k else None)
pl = PLATES.resize((int(PLATES.width * 0.78), int(PLATES.height * 0.78)))
img.paste(pl, (1270 - pl.width, 700 - pl.height // 2 - 6))
d.text((12, 600), "23 regiments (6 more waiting off the field)", font=font(14), fill=TEXT, anchor="lb")
title(d, "C  Big army: small cards in two rows, bottom left")
img.save(OUT + "mock_C.png")
print("ok")
