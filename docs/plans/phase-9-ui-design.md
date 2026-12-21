# Phase 9, Part 1: UI overhaul (design, approved by the owner 2026-12-17, all proposals stand)

Why: the owner cannot play the campaign ("I don't know how to move the hero and how clicks work"), the battle and
campaign UI "still do not feel great", and the game must take most resolutions and wide screens without setup
(`docs/plans/phase-9-owner-answers.md`, items 1 and the three UI rounds). This part comes before the rest of phase 9.

Pictures: `docs/mockups/ui_overhaul_2026-12-17/` (settings OK; campaign and battle round 2 with the owner's changes).
References: `docs/refs/` (Total War Troy and Warhammer 3). **(owner)** = he said or chose it; **(proposal)** = Claude's
call, open to change.

## Not in this part

- The town screen's look (phase 10, the looks pass) **(owner)**. Its controls follow the new click rules.
- Gamepad paths (phase 11); every new mouse-only control is listed under "Gamepad deferred to phase 11" in
  `docs/decisions.md`; existing pad bindings keep working.
- Hero stories, wounds, split / merge rules, battle list, new hero types, the siege rule: the later parts of phase 9.
  This part only draws the buttons for split / merge / swap and wires them when those rules exist.
- Better unit models (phase 10). The pictures here come from the models we have.

## 1. Display settings (`mock_settings`, OK by the owner)

- Options > Display: screen mode (windowed, borderless fullscreen, fullscreen), resolution, monitor, frame limit
  (monitor rate, 30, 60, 120, none), interface size (slider), 3D sharpness (render scale), V-sync, first-time tips
  on/off, hover names on/off; a live text sample at the chosen size **(owner)**.
- First start: native resolution, borderless fullscreen, interface size from the screen height (1280x800 = 100 %),
  all saved to `user://settings.cfg` (extends `game/settings.gd`) so nothing is set again **(owner)**.
- Apply a new mode, then "Keep this resolution? Going back in 12 s"; no answer restores the old one **(proposal)**.
- Layout keeps the base 1280x800 with `canvas_items` / `expand`; panels anchor to screen edges and corners, so wide
  screens (up to 3440x1440) widen the map and battlefield, never stretch the panels **(proposal)**. Interface size is
  the content scale factor. API details from `docs/engine-reference/godot/` before writing code.

## 2. Campaign clicks (Total War rules) **(owner)**

- Left click: select an army, a town (yours: opens nothing yet, shows it in the bottom panel; double click opens the
  town screen), or empty ground (deselects).
- Right click with an army selected: ground = march there; a foe army = attack it; a foe town = march on it and lay
  siege; an own army on the spot = merge (later part). The path shows while the mouse hovers, before any click: green
  this turn, red after, a numbered marker per turn.
- Esc deselects. Double click centres the camera **(proposal)**. The old "second left click marches" goes away.
- Hover over anything on the map shows its name and the one thing a right click would do, as icons (right mouse
  button, arrow, siege ladder / crossed swords / boot) **(owner: icons, not boxed text)**.

## 3. Campaign screen (`campaign.jpg` round 2)

- The map fills the screen; the right-hand side panel is removed **(owner)**.
- Top bar: faction banner and name; turn, gold, food (and bones, meat, converts for the factions that use them), each
  in its own sunken slot with its icon in its own square, numbers only, income in green beside it, the name on hover
  **(owner)**; Help (?) and menu buttons at the right.
- Bottom left, the hero card: face from his model, name, type and level, xp, moves bar; buttons for the hero panel
  (skills, gear) and a gold star when a skill point waits **(owner, mockup)**.
- Bottom centre, the army panel: one card per regiment with its model picture, men / full, men bar; "7 / 20
  regiments, 650 men, upkeep"; buttons split, merge, encamp / raid (the faction's own actions) **(owner: Total
  War bottom panel)**. A selected town shows its garrison here and an "Open town" button.
- Bottom right: a round minimap (whole map, fog, own and seen armies as dots, a box for the view; click to jump)
  with the round End turn button beside it **(owner: minimap)**.
- Right edge: small round event buttons (armies marching on you, a skill point, a finished building); a click centres
  on it. They replace the "Marching on you" panel **(proposal)**.

## 4. Armies and towns on the map **(owner)**

- An army is its hero's own 3D model (every hero type its own model; all 12 exist), 25 % smaller than in the round 2
  mockup, i.e. a bit under a town keep. It scales with zoom but never drops below a minimum size on screen; a banner
  in the faction colour and a shield with the men count stay readable. A selected army has a gold ring, others a ring
  in their colour. An army without a hero (a captain) uses the faction's base troop model **(proposal)**.
- A town label is an icon plate: the faction's pennant and the name on one plate, under it garrison (helmet icon and
  number, "~" when only seen), wall and towers icons with their count. A foe town shows what was last seen.

## 5. Battle HUD (`battle.jpg` round 2)

- Top: a slim balance bar between the two side names with the clock under it; pause / play / fast at the top right
  **(mockup)**.
- Bottom left: the Captain card (face, health, his abilities as round buttons with a ready / waiting ring).
- Bottom centre: ONE card bar in army order, no boxes by kind **(owner)**. A card shows the unit's model picture,
  men / full, a men bar and a morale bar, the frame by state (amber wavering, red routing). A regiment in a saved
  control group (Ctrl+N) gets a small number badge in its corner; N still selects the group **(proposal)**. The
  regiments waiting to enter stay in a separate "Waiting" box at the end (they are not on the field) **(proposal)**.
- The order and formation buttons sit in one row above the cards.
- Bottom right: a battle minimap (ground, both sides' regiments as marks, the camera's view, click to jump).
- The unit stats panel (hold Space) stays as it is.

## 6. Unit pictures **(owner: more detailed)**

- A picture per troop and hero type, rendered from its model (3/4 view, head and chest; the mockups used
  `tools/mockups/model_portraits.gd`), made by a tool script into `assets/ui/portraits/<key>.png` and committed,
  like the UI textures. Every `UnitCard` (battle, army panel, town, builder, result) uses it; the ink icon stays on
  the banners above the regiments and where space is too small for a picture **(proposal)**.
- A new troop or hero type gets its picture by rerunning the tool: no code per type (data-driven rule).

## 7. Help: tips and hover names **(owner)**

- Every button has a hover name (and one line of what it does) after a short delay; on/off in settings.
- First-time tips: a short box (title, at most three lines, "Got it", "No more tips") the first time something can be
  done: select an army, march, attack, a town, end turn, the army panel, the first battle (camera, select, orders),
  deployment, a siege. Seen tips are saved in the settings file.
- The full help pages stay behind the ? button; their text is updated for the new clicks.

## Order (Claude decides, owner 2026-12-16)

1. Display settings and the anchored layout (everything else is laid out against it).
2. Campaign clicks and the screen (the blocker): bottom panels, top bar, minimap, event buttons, side panel removed.
3. Map figures and town plates.
4. Unit pictures.
5. Battle HUD (one card bar, minimap, Captain card).
6. Tips and hover names; help text.

## How it is checked

- Screenshots of every screen at 1280x800, 1920x1080 and 3440x1440 on the virtual display, looked at.
- Tests: settings save / load and first-start defaults; the campaign click rules (`test_map_clicks` rewritten for left
  select / right order); the card bar without class boxes (`test_card_bar`); pictures present for every troop and hero
  type in `GameData`.
- `tools/selfcheck.sh` on the merged part; the frame rate on the large map with the hero models
  (`tools/perf_game.sh`, owner), since figures and the minimap must not cost the frame rate much (the minimap draws from data
  on a Control, not a second 3D camera) **(proposal)**.
