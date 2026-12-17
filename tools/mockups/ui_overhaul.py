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
    i2 = ic.resize((w - 16, w - 16))
    img.paste(i2, (x + 8, y + 10))
    d.text((x + w // 2, y + h - 20), f"{men}/{full}", font=font(14), fill=INK, anchor="mm")
    d.rectangle((x + 5, y + h - 9, x + w - 5, y + h - 5), fill=(110, 100, 80))
    d.rectangle((x + 5, y + h - 9, x + 5 + int((w - 10) * men / full), y + h - 5), fill=INK)


def portrait(d, cx, cy, r, colour, letter):
    d.ellipse((cx - r - 5, cy - r - 5, cx + r + 5, cy + r + 5), fill=IRON, outline=GOLD, width=3)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(70, 60, 50))
    # simple helmeted head silhouette
    d.ellipse((cx - r * 0.38, cy - r * 0.55, cx + r * 0.38, cy + r * 0.15), fill=(150, 150, 150))
    d.rectangle((cx - r * 0.38, cy - r * 0.2, cx + r * 0.38, cy - r * 0.12), fill=(60, 60, 60))
    d.pieslice((cx - r * 0.8, cy + r * 0.05, cx + r * 0.8, cy + r * 1.4), 180, 360, fill=colour)


# icons from the battle banners (infantry, bow, horse, sword)
bb = Image.open(OUT + "battle_base.png").convert("RGB")
ICON = {"inf": bb.crop((483, 628, 519, 660)), "bow": bb.crop((484, 458, 520, 490)),
        "horse": bb.crop((850, 22, 886, 54)), "sword": bb.crop((769, 185, 805, 217))}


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
    x = 430
    for g, t in (("⌛", "Turn 4"), ("●", "Gold 1 240  +95"), ("❀", "Food 310  +12")):
        d.text((x, 20), g, font=font(16, S2 if g == "⌛" else S), fill=GOLD, anchor="lm")
        d.text((x + 22, 20), t, font=font(18), fill=TEXT, anchor="lm")
        x += d.textlength(t, font=font(18)) + 60
    icon_btn(d, W - 70, 20, 15, "?")
    icon_btn(d, W - 30, 20, 15, "≡")
    # --- the army on the map: a hero figure with a banner and a men-count shield, beside the town
    tx, ty = 404, 256  # own town on the base (left middle one)
    hx, hy = tx + 70, ty + 40
    d.ellipse((hx - 34, hy + 18, hx + 34, hy + 38), outline=GOLD, width=4)  # selection ring
    d.line((hx + 14, hy - 70, hx + 14, hy + 26), fill=(60, 40, 20), width=4)  # banner pole
    d.polygon([(hx + 16, hy - 70), (hx + 56, hy - 64), (hx + 50, hy - 50), (hx + 56, hy - 36), (hx + 16, hy - 40)], fill=BLUE)
    d.ellipse((hx - 12, hy - 34, hx + 4, hy - 18), fill=(170, 170, 170))  # head
    d.polygon([(hx - 18, hy - 16), (hx + 10, hy - 16), (hx + 8, hy + 28), (hx - 16, hy + 28)], fill=(60, 70, 110))
    d.polygon([(hx - 40, hy - 10), (hx - 14, hy - 10), (hx - 14, hy + 12), (hx - 27, hy + 22), (hx - 40, hy + 12)],
              fill=PARCH, outline=INK, width=2)  # men shield
    d.text((hx - 27, hy + 3), "650", font=font(13), fill=INK, anchor="mm")
    # town banner with the garrison count
    d.rectangle((tx - 30, ty - 62, tx + 30, ty - 38), fill=BLUE, outline=INK)
    d.text((tx, ty - 50), "Corvin's Rest  230", font=font(13), fill=TEXT, anchor="mm")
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
    d.rectangle((fx - 30, fy - 62, fx + 30, fy - 38), fill=RED, outline=INK)
    d.text((fx, fy - 50), "Ashmoor  ~200", font=font(13), fill=TEXT, anchor="mm")
    tooltip(d, fx + 40, fy - 70, "Ashmoor", ["The Hollow Host (the Dead)", "Garrison about 200, wall, 2 towers",
                                             "Right click: march on it and lay siege"])
    # --- first-time tip
    tip(d, 16, 56, 360, "Moving an army", ["Left click an army to select it.", "Right click the ground to march there.",
                                           "Right click a foe army or town to attack."])
    # --- bottom left: hero portrait card
    iron(d, (8, 600, 238, 792))
    portrait(d, 70, 668, 46, BLUE, "A")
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
    kinds = [("inf", 120, 120), ("inf", 120, 120), ("sword", 100, 100), ("bow", 80, 80), ("bow", 74, 80),
             ("horse", 60, 60), ("horse", 40, 60)]
    for i, (k, men, full) in enumerate(kinds):
        card(d, ov, 262 + i * 64, 680, ICON[k], men, full, sel=(i == 3))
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
    note(d, (520, 300), "hero figure beside the town,", "la")
    note(d, (520, 320), "men count on the shield", "la")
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
    portrait(d, 64, 700, 42, BLUE, "A")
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
    groups = [("1  Line", [("inf", 120, 120, True), ("inf", 116, 120, True), ("sword", 100, 100, False)]),
              ("2  Bows", [("bow", 80, 80, False), ("bow", 71, 80, False)]),
              ("3  Riders", [("horse", 60, 60, False), ("horse", 52, 60, False)])]
    x = 250
    for name, cards in groups:
        d.text((x, 650), name, font=font(14), fill=DIM)
        for k, men, full, sel in cards:
            card(d, ov, x, 670, ICON[k], men, full, w=60, h=110, sel=sel)
            d.rectangle((x + 5, 670 + 110 - 16, x + 55, 670 + 110 - 13), fill=GREEN)  # morale
            x += 66
        x += 14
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
    bg = Image.open(G + "assets/ui/backdrop.png").convert("RGB").resize((W, HGT))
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
