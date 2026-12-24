# Phase 9 UI overhaul: the owner's mockups (campaign map with an army selected, battle HUD, display settings).
# Bases first (xvfb, see CLAUDE.md "Screenshots"):
#   tests/render_map3d_shot.gd -- --out=build/shots/ui_mock/map3d.png --size=medium --seed=5
#   tests/render_battle_shot.gd -- --out=build/shots/ui_mock/battle_base.png --preset=field --seconds=20
# Run: python3 tools/mockups/ui_overhaul.py  (writes build/shots/ui_mock/mock_*.png)
from PIL import Image, ImageDraw, ImageFilter, ImageFont

G = "/home/_59man/Desktop/SCRIPTS_coding/game_create/"
OUT = G + "build/shots/ui_mock/"
F = G + "assets/fonts/Alegreya.ttf"
H = G + "assets/fonts/IMFeENsc28P.ttf"
S = "/usr/share/fonts/TTF/DejaVuSans.ttf"
S2 = "/usr/share/fonts/noto/NotoSansSymbols2-Regular.ttf"  # hourglass  # symbols (stand-ins for ink icons)
PARCH = (228, 214, 176); INK = (42, 28, 16); GOLD = (224, 184, 74); BLUE = (62, 96, 170); RED = (160, 40, 30)
IRON = (34, 33, 30); IRON_EDGE = (92, 86, 74); TEXT = (232, 226, 206); DIM = (170, 160, 140); GREEN = (80, 150, 60)
W, HGT = 1280, 800


def font(sz, f=F):
    return ImageFont.truetype(f, sz)


def iron(d, box, r=6, alpha_img=None):
    d.rounded_rectangle(box, r, fill=IRON + (235,), outline=IRON_EDGE, width=2)


def note(d, xy, text, anchor="la"):
    # red design note (not part of the UI)
    d.text(xy, text, font=font(15), fill=(255, 90, 70), anchor=anchor, stroke_width=3, stroke_fill=(20, 10, 8))


def icon_btn(d, cx, cy, r, glyph, hot=False):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=IRON, outline=GOLD if hot else IRON_EDGE, width=3 if hot else 2)
    d.text((cx, cy), glyph, font=font(int(r * 0.95), S), fill=GOLD if hot else TEXT, anchor="mm")


def tooltip(d, x, y, title, lines):
    w = max(d.textlength(title, font=font(17, H)), *(d.textlength(t, font=font(15)) for t in lines)) + 24
    h = 30 + 20 * len(lines)
    d.rectangle((x, y, x + w, y + h), fill=PARCH, outline=INK, width=2)
    d.text((x + 12, y + 7), title, font=font(17, H), fill=RED)
    for i, t in enumerate(lines):
        d.text((x + 12, y + 29 + 20 * i), t, font=font(15), fill=INK)


def tip(d, x, y, w, title, lines):
    h = 70 + 22 * len(lines)
    d.rectangle((x, y, x + w, y + h), fill=PARCH, outline=GOLD, width=3)
    d.text((x + 16, y + 10), title, font=font(20, H), fill=RED)
    for i, t in enumerate(lines):
        d.text((x + 16, y + 40 + 22 * i), t, font=font(16), fill=INK)
    by = y + h - 30
    d.rectangle((x + w - 96, by, x + w - 16, by + 22), fill=IRON, outline=GOLD)
    d.text((x + w - 56, by + 11), "Got it", font=font(15), fill=TEXT, anchor="mm")
    d.rectangle((x + 16, by + 4, x + 30, by + 18), outline=INK, width=2)
    d.text((x + 36, by + 11), "No more tips", font=font(14), fill=INK, anchor="lm")


def card(d, img, x, y, ic, men, full, w=58, h=78, sel=False, colour=BLUE):
    d.rectangle((x, y, x + w, y + h), fill=PARCH, outline=GOLD if sel else (60, 50, 40), width=3 if sel else 1)
    d.rectangle((x + 2, y + 2, x + w - 2, y + 7), fill=colour)
    i2 = ic.copy()
    i2.thumbnail((w - 6, h - 30), Image.LANCZOS)
    d.rectangle((x + 3, y + 9, x + w - 3, y + h - 28), fill=(196, 180, 146))
    img.paste(i2, (x + (w - i2.width) // 2, y + 10), i2 if i2.mode == "RGBA" else None)
    d.text((x + w // 2, y + h - 20), f"{men}/{full}", font=font(14), fill=INK, anchor="mm")
    d.rectangle((x + 5, y + h - 9, x + w - 5, y + h - 5), fill=(110, 100, 80))
    d.rectangle((x + 5, y + h - 9, x + 5 + int((w - 10) * men / full), y + h - 5), fill=INK)


# icons from the battle banners (infantry, bow, horse, sword)
bb = Image.open(OUT + "battle_base.png").convert("RGB")
ICON = {"inf": bb.crop((483, 628, 519, 660)), "bow": bb.crop((484, 458, 520, 490)),
        "horse": bb.crop((850, 22, 886, 54)), "sword": bb.crop((769, 185, 805, 217))}


def model(key, part=1.0):
    """The model's portrait cropped to the figure; part < 1 keeps the top (head and chest) for card art."""
    im = Image.open(OUT + "portraits/%s.png" % key).convert("RGBA")
    im = im.crop(im.getbbox())
    return im.crop((0, 0, im.width, int(im.height * part))) if part < 1 else im


def bust(key, top=0.0, size=0.42):
    """Square crop of head and chest, centred on the body, not on a long spear or banner."""
    im = model(key)
    a = im.getchannel("A")
    h = im.height
    xs = sorted(x for y in range(int(h * 0.25), int(h * 0.6)) for x in range(im.width) if a.getpixel((x, y)))
    mid = xs[len(xs) // 2]
    half = int(h * 0.08)
    head = next(y for y in range(h)
                if sum(1 for x in range(max(0, mid - half), min(im.width, mid + half)) if a.getpixel((x, y))) > h * 0.04)
    sz = int(h * size)
    y0 = max(0, head - int(h * 0.03) + int(h * top))
    return im.crop((mid - sz // 2, y0, mid + sz // 2, y0 + sz))


def face(ov, key, cx, cy, r):
    """Round hero portrait from the model's head."""
    head = bust(key, 0.08, 0.3).resize((2 * r, 2 * r), Image.LANCZOS)
    bg = Image.new("RGBA", (2 * r, 2 * r), (196, 180, 146, 255))
    bg.alpha_composite(head)
    mask = Image.new("L", (2 * r, 2 * r), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, 2 * r - 1, 2 * r - 1), fill=255)
    ov.paste(bg, (cx - r, cy - r), mask)


def figure(ov, d, key, x, y, height, colour, men, sel=False):
    """An army on the map: the hero's own model standing, a banner, the men count on a shield."""
    im = model(key)
    im = im.resize((int(im.width * height / im.height), height), Image.LANCZOS)
    ring = GOLD if sel else colour
    d.ellipse((x - 26, y - 6, x + 26, y + 9), outline=ring, width=3)
    ov.alpha_composite(im, (x - im.width // 2, y - height))
    px = x + 26
    d.line((px, y - height - 20, px, y), fill=(60, 40, 20), width=4)
    d.polygon([(px + 2, y - height - 20), (px + 40, y - height - 14), (px + 34, y - height),
               (px + 40, y - height + 14), (px + 2, y - height + 10)], fill=colour)
    sx, sy = x - 44, y - height // 2
    d.polygon([(sx - 14, sy - 14), (sx + 14, sy - 14), (sx + 14, sy + 8), (sx, sy + 18), (sx - 14, sy + 8)],
              fill=PARCH, outline=INK, width=2)
    d.text((sx, sy), str(men), font=font(13), fill=INK, anchor="mm")


def wall_icon(d, x, y, s=16, col=TEXT):
    d.rectangle((x, y + s * 0.35, x + s, y + s), fill=col)
    for i in range(3):
        d.rectangle((x + i * s * 0.4, y + s * 0.1, x + i * s * 0.4 + s * 0.2, y + s * 0.35), fill=col)


def tower_icon(d, x, y, s=16, col=TEXT):
    d.rectangle((x + s * 0.2, y + s * 0.25, x + s * 0.8, y + s), fill=col)
    for i in range(3):
        d.rectangle((x + s * 0.1 + i * s * 0.3, y, x + s * 0.1 + i * s * 0.3 + s * 0.2, y + s * 0.25), fill=col)


def men_icon(ov, x, y, s=18):
    ov.paste(ICON["inf"].resize((s, s)), (x, y))


def mouse_icon(d, x, y, right=True):
    d.rounded_rectangle((x, y, x + 14, y + 20), 6, outline=TEXT, width=2)
    d.line((x + 7, y, x + 7, y + 8), fill=TEXT, width=2)
    d.pieslice((x + 1, y + 1, x + 13, y + 15), 270 if right else 180, 360 if right else 270, fill=GOLD)


def town_plate(ov, d, cx, cy, name, colour, men, towers):
    """Town label: faction pennant, name on a small ribbon, icons for garrison, wall and towers."""
    w = int(d.textlength(name, font=font(14, H))) + 40
    iron(d, (cx - w // 2, cy - 14, cx + w // 2, cy + 12))
    d.polygon([(cx - w // 2 + 6, cy - 10), (cx - w // 2 + 22, cy - 10), (cx - w // 2 + 22, cy + 8),
               (cx - w // 2 + 14, cy + 3), (cx - w // 2 + 6, cy + 8)], fill=colour)
    d.text((cx - w // 2 + 30, cy), name, font=font(14, H), fill=TEXT, anchor="lm")
    y = cy + 16
    iron(d, (cx - 62, y, cx + 62, y + 24))
    men_icon(ov, cx - 58, y + 3)
    d.text((cx - 38, y + 12), str(men), font=font(14), fill=TEXT, anchor="lm")
    wall_icon(d, cx + 4, y + 4)
    tower_icon(d, cx + 28, y + 4)
    d.text((cx + 48, y + 12), str(towers), font=font(14), fill=TEXT, anchor="lm")


def campaign():
    m = Image.open(OUT + "map3d.png").convert("RGB")
    base = m.crop((330, 250, 970, 650)).resize((W, HGT), Image.LANCZOS)
    img = base.convert("RGBA")
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    # --- top bar: faction, resources, small icon buttons
    d.rectangle((0, 0, W, 40), fill=IRON + (240,), outline=IRON_EDGE)
    d.rectangle((14, 9, 34, 31), fill=BLUE)
    d.text((44, 20), "The Lantern Holds", font=font(22, H), fill=TEXT, anchor="lm")
    # each value in its own sunken slot, the icon in its own square, so the bar colour never hides them
    x = 400
    for g, t, plus in (("⌛", "4", ""), ("●", "1 240", "+95"), ("❀", "310", "+12")):
        w = 44 + int(d.textlength(t, font=font(18))) + (int(d.textlength(plus, font=font(14))) + 10 if plus else 0) + 12
        d.rounded_rectangle((x, 5, x + w, 35), 4, fill=(18, 16, 13), outline=IRON_EDGE, width=1)
        d.rectangle((x + 3, 8, x + 31, 32), fill=(58, 50, 40), outline=(120, 104, 80))
        d.text((x + 17, 20), g, font=font(16, S2 if g == "⌛" else S), fill=GOLD, anchor="mm")
        d.text((x + 40, 20), t, font=font(18), fill=TEXT, anchor="lm")
        if plus:
            d.text((x + 50 + d.textlength(t, font=font(18)), 21), plus, font=font(14), fill=(140, 200, 110), anchor="lm")
        x += w + 14
    icon_btn(d, W - 70, 20, 15, "?")
    icon_btn(d, W - 30, 20, 15, "≡")
    # --- the army on the map: a hero figure with a banner and a men-count shield, beside the town
    tx, ty = 404, 256  # own town on the base (left middle one)
    hx, hy = tx + 70, ty + 40
    figure(ov, d, "marshal", hx, hy + 28, 82, BLUE, 650, sel=True)
    figure(ov, d, "ranger", 250, 470, 72, BLUE, 320)  # a second own army: another hero type, another model
    figure(ov, d, "cairn_lord", 640, 200, 72, RED, "~480")  # a foe army: the Dead's hero
    # town banner with the garrison count
    town_plate(ov, d, tx - 20, ty - 70, "Corvin's Rest", BLUE, 230, 2)
    # path: green this turn, red next turn, flag at the end
    pts = [(hx + 30, hy + 20), (560, 360), (660, 420), (760, 470), (860, 520), (960, 560)]
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        col = (120, 230, 90) if i < 3 else (230, 80, 60)
        for k in range(0, 10, 2):
            a, b = k / 10, (k + 1) / 10
            d.line((x0 + (x1 - x0) * a, y0 + (y1 - y0) * a, x0 + (x1 - x0) * b, y0 + (y1 - y0) * b), fill=col, width=5)
    d.ellipse((754, 464, 766, 476), fill=(120, 230, 90), outline=INK)
    d.text((770, 452), "1", font=font(16), fill=TEXT, stroke_width=2, stroke_fill=INK)
    d.text((966, 548), "2", font=font(16), fill=TEXT, stroke_width=2, stroke_fill=INK)
    # foe town with a hover tooltip
    fx, fy = 735, 225
    town_plate(ov, d, fx + 10, fy - 70, "Ashmoor", RED, "~200", 2)
    # hover: what a right click does, as icons (right mouse button, ladder = lay siege)
    iron(d, (fx + 80, fy - 56, fx + 196, fy - 28))
    mouse_icon(d, fx + 88, fy - 52)
    d.text((fx + 108, fy - 42), "\u2192", font=font(16, S), fill=TEXT, anchor="lm")
    for i in range(3):  # ladder
        d.line((fx + 134, fy - 52 + i * 7, fx + 148, fy - 52 + i * 7), fill=TEXT, width=2)
    d.line((fx + 134, fy - 54, fx + 134, fy - 34), fill=TEXT, width=2)
    d.line((fx + 148, fy - 54, fx + 148, fy - 34), fill=TEXT, width=2)
    d.text((fx + 156, fy - 42), "siege", font=font(13), fill=DIM, anchor="lm")
    # --- first-time tip
    tip(d, 860, 250, 360, "Moving an army", ["Left click an army to select it.", "Right click the ground to march there.",
                                           "Right click a foe army or town to attack."])
    # --- bottom left: hero portrait card
    iron(d, (8, 600, 238, 792))
    face(ov, "marshal", 70, 668, 44)
    d.text((128, 628), "Aldric Vane", font=font(19, H), fill=TEXT)
    d.text((128, 652), "Marshal, level 3", font=font(15), fill=DIM)
    d.text((128, 674), "xp 140 / 300", font=font(14), fill=DIM)
    d.text((20, 730), "Moves", font=font(15), fill=TEXT)
    d.rectangle((80, 736, 224, 744), fill=(70, 64, 54))
    d.rectangle((80, 736, 188, 744), fill=(120, 230, 90))
    d.text((20, 756), "6 / 8", font=font(14), fill=DIM)
    icon_btn(d, 150, 768, 13, "⚔")  # hero panel (skills, gear)
    icon_btn(d, 186, 768, 13, "★", hot=True)  # skill point waiting
    # --- bottom centre: army panel, one card per regiment
    iron(d, (246, 640, 952, 792))
    d.text((262, 650), "Army of Aldric Vane", font=font(18, H), fill=TEXT)
    d.text((936, 652), "7 / 20 regiments   650 men   upkeep -45", font=font(15), fill=DIM, anchor="ra")
    kinds = [("spearman", 120, 120), ("spearman", 120, 120), ("halberdier", 100, 100), ("archer", 80, 80),
             ("crossbowman", 74, 80), ("rider", 60, 60), ("knight", 40, 60)]
    for i, (k, men, full) in enumerate(kinds):
        card(d, ov, 262 + i * 64, 680, bust(k), men, full, sel=(i == 3))
    for i in range(len(kinds), 10):
        d.rectangle((262 + i * 64, 680, 320 + i * 64, 758), outline=IRON_EDGE, width=1)
    for i, (g, hot) in enumerate((("✂", False), ("⊕", False), ("⌂", False))):
        icon_btn(d, 905 - 0 * i, 694 + i * 34, 14, g, hot)
    tooltip(d, 560, 548, "Split", ["Selected regiments leave as a new army.", "Its leader: a hero from the town or a captain."])
    d.line((880, 600, 893, 682), fill=INK, width=2)
    # --- bottom right: event list, round minimap, end turn
    for i, g in enumerate(("!", "⚔", "⌂")):
        icon_btn(d, 1250, 470 + i * 42, 16, g, hot=(i == 0))
    mm = m.crop((165, 245, 1130, 635)).resize((190, 190))
    mask = Image.new("L", (190, 190), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, 189, 189), fill=255)
    ov.paste(mm, (1030, 600), mask)
    d.ellipse((1026, 596, 1224, 794), outline=IRON_EDGE, width=6)
    d.rectangle((1095, 650, 1140, 680), outline=(255, 255, 255), width=2)  # view box
    d.ellipse((1196, 690, 1276, 770), fill=IRON, outline=GOLD, width=4)
    d.text((1236, 730), "⌛", font=font(34, S2), fill=GOLD, anchor="mm")
    # design notes
    note(d, (980, 60), "Map fills the screen;", "la")
    note(d, (980, 80), "no side panel.", "la")
    note(d, (520, 300), "each hero type: its own model,", "la")
    note(d, (520, 320), "banner + men count on the shield", "la")
    note(d, (1040, 566), "minimap + end turn", "la")
    return Image.alpha_composite(img, ov).convert("RGB")


def battle():
    img = bb.convert("RGBA")
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    # --- top: balance of power, time, speed
    iron(d, (380, 6, 900, 50))
    d.text((396, 28), "The Lantern Holds", font=font(17, H), fill=TEXT, anchor="lm")
    d.text((884, 28), "The Hollow Host", font=font(17, H), fill=TEXT, anchor="rm")
    d.rectangle((560, 22, 720, 34), fill=RED)
    d.rectangle((560, 22, 655, 34), fill=BLUE)
    d.line((655, 18, 655, 38), fill=GOLD, width=2)
    d.text((640, 44), "4:12", font=font(13), fill=DIM, anchor="mm")
    for i, (g, hot) in enumerate((("❙❙", False), ("▶", True), ("▶▶", False))):
        icon_btn(d, 1160 + i * 38, 28, 15, g, hot)
    # --- bottom left: the Captain and his abilities
    iron(d, (8, 640, 226, 792))
    face(ov, "marshal", 64, 700, 42)
    d.text((118, 664), "Aldric Vane", font=font(18, H), fill=TEXT)
    d.rectangle((118, 692, 214, 700), fill=(70, 64, 54)); d.rectangle((118, 692, 200, 700), fill=GREEN)
    d.text((118, 704), "health", font=font(12), fill=DIM)
    icon_btn(d, 40, 766, 17, "⚔", hot=True)
    icon_btn(d, 82, 766, 17, "⚑")
    d.text((106, 766), "War cry ready", font=font(14), fill=GOLD, anchor="lm")
    # --- bottom centre: orders row over the card bar (groups as boxes)
    orders = ["⇩", "⚔", "➤", "⊘", "═", "∷", "○", "△"]
    for i, g in enumerate(orders):
        x = 386 + i * 46
        d.rounded_rectangle((x, 600, x + 40, 636), 4, fill=IRON, outline=GOLD if i == 1 else IRON_EDGE, width=2)
        d.text((x + 20, 618), g, font=font(18, S), fill=TEXT, anchor="mm")
    tooltip(d, 470, 520, "Charge", ["The selected regiments run at their target.", "Impact grows with speed."])
    iron(d, (236, 642, 1010, 792))
    cards = [("spearman", 120, 120, True), ("spearman", 116, 120, True), ("halberdier", 100, 100, False),
             ("archer", 80, 80, False), ("crossbowman", 71, 80, False), ("rider", 60, 60, False), ("knight", 52, 60, False)]
    x = 254
    for k, men, full, sel in cards:
        card(d, ov, x, 652, bust(k), men, full, w=82, h=130, sel=sel)
        d.rectangle((x + 5, 652 + 130 - 16, x + 77, 652 + 130 - 13), fill=GREEN)  # morale
        x += 88
    # --- bottom right: minimap
    iron(d, (1020, 600, 1272, 792))
    d.rectangle((1028, 610, 1264, 784), fill=(74, 88, 58))  # top-down field: forests, hills
    for e in ((1034, 618, 1080, 650), (1030, 660, 1070, 700)):
        d.ellipse(e, fill=(40, 74, 52))
    d.ellipse((1180, 720, 1250, 770), fill=(110, 100, 70))
    for px, py in ((1096, 680), (1110, 665), (1124, 650), (1138, 640), (1146, 628)):
        d.rectangle((px - 4, py - 3, px + 4, py + 3), fill=BLUE, outline=TEXT)
    for px, py in ((1180, 700), (1200, 690), (1220, 680)):
        d.rectangle((px - 4, py - 3, px + 4, py + 3), fill=RED, outline=TEXT)
    d.polygon([(1060, 760), (1220, 760), (1190, 650), (1090, 650)], outline=TEXT)  # camera view
    note(d, (40, 560), "Captain + ability, bottom left", "la")
    note(d, (1030, 570), "minimap", "la")
    note(d, (420, 480), "hover name on every button", "la")
    return Image.alpha_composite(img, ov).convert("RGB")


def settings():
    bg = Image.open(G + "assets/ui/menu/humans/street.webp").convert("RGB").resize((W, HGT))
    img = Image.blend(bg, Image.new("RGB", (W, HGT), (10, 8, 6)), 0.55).convert("RGBA")
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    d.text((60, 60), "Warband Survivors", font=font(40, H), fill=GOLD)
    for i, (t, hot) in enumerate((("Campaign", False), ("Quick battle", False), ("Options", True))):
        d.text((60, 300 + i * 44), t, font=font(26, H), fill=GOLD if hot else TEXT)
    for i, (t, hot) in enumerate((("Display", True), ("Sound", False), ("Controls", False), ("Game", False))):
        d.text((84, 436 + i * 34), t, font=font(20), fill=GOLD if hot else DIM)
    iron(d, (330, 120, 1230, 700), r=8)
    d.text((360, 140), "Display", font=font(30, H), fill=TEXT)
    rows = [("Screen", "Fullscreen (borderless)", ["Window", "Fullscreen (borderless)", "Fullscreen (exclusive)"]),
            ("Resolution", "Native: 1920 x 1080", None),
            ("Monitor", "1: DP-1  1920 x 1080", None),
            ("Frame limit", "Monitor rate (60)", None)]
    y = 210
    for label, val, opts in rows:
        d.text((360, y + 14), label, font=font(19), fill=TEXT, anchor="lm")
        d.rectangle((560, y, 860, y + 28), fill=(60, 54, 46), outline=IRON_EDGE)
        d.text((572, y + 14), val, font=font(17), fill=TEXT, anchor="lm")
        d.text((846, y + 14), "▾", font=font(17, S), fill=GOLD, anchor="mm")
        y += 48
    # sliders and checkboxes
    for label, pct, auto in (("Interface size", 0.5, "100 %  (auto for this screen)"), ("3D sharpness", 1.0, "100 %")):
        d.text((360, y + 14), label, font=font(19), fill=TEXT, anchor="lm")
        d.rectangle((560, y + 10, 860, y + 18), fill=(70, 64, 54))
        d.rectangle((560, y + 10, 560 + int(300 * pct), y + 18), fill=GOLD)
        d.ellipse((552 + int(300 * pct), y + 4, 572 + int(300 * pct), y + 24), fill=PARCH, outline=INK)
        d.text((880, y + 14), auto, font=font(16), fill=DIM, anchor="lm")
        y += 48
    for label, on in (("V-sync", True), ("Show first-time tips", True), ("Hover names on buttons", True)):
        d.rectangle((360, y + 4, 380, y + 24), outline=IRON_EDGE, width=2, fill=(60, 54, 46))
        if on:
            d.text((370, y + 14), "✓", font=font(18, S), fill=GOLD, anchor="mm")
        d.text((394, y + 14), label, font=font(19), fill=TEXT, anchor="lm")
        y += 40
    # sample text box at the chosen interface size
    d.rectangle((900, 210, 1210, 390), fill=PARCH, outline=GOLD, width=2)
    d.text((914, 222), "Text sample", font=font(18, H), fill=RED)
    d.text((914, 254), "Spearmen  120/120", font=font(17), fill=INK)
    d.text((914, 280), "Upkeep -45 gold per turn", font=font(17), fill=INK)
    d.text((914, 314), "Readable at 1280 x 800", font=font(14), fill=INK)
    d.text((914, 334), "(Steam Deck) and on wide", font=font(14), fill=INK)
    d.text((914, 354), "screens up to 3440 x 1440.", font=font(14), fill=INK)
    for i, (t, hot) in enumerate((("Apply", True), ("Back", False))):
        x = 980 + i * 120
        d.rectangle((x, 640, x + 100, 676), fill=IRON, outline=GOLD if hot else IRON_EDGE, width=2)
        d.text((x + 50, 658), t, font=font(18), fill=TEXT, anchor="mm")
    d.rectangle((360, 630, 940, 682), fill=PARCH, outline=GOLD, width=2)
    d.text((374, 646), "Keep this resolution?  Going back in 12 s", font=font(17), fill=INK, anchor="lm")
    d.text((374, 668), "(shown after Apply, so a bad mode never locks you out)", font=font(13), fill=INK, anchor="lm")
    note(d, (900, 510), "first start: native resolution,", "la")
    note(d, (900, 530), "borderless, interface size by height;", "la")
    note(d, (900, 550), "saved, no setup each time", "la")
    return Image.alpha_composite(img, ov).convert("RGB")


for name, fn in (("campaign", campaign), ("battle", battle), ("settings", settings)):
    fn().save(OUT + f"mock_{name}.png")
    print("wrote", OUT + f"mock_{name}.png")
