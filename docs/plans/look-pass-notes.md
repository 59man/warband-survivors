# Look pass — notes per task

What each task changed against `docs/plans/look-pass.md`, and what later tasks must know.

## Task 1: fonts, iron-and-parchment theme, key hints, Back

Done as planned, with these differences and facts for Tasks 2-5:

- **Fonts** in `assets/fonts/` (licences, `SOURCES.txt`). Alegreya is one variable file (weight 400-900), so bold is a
  `FontVariation` (wght 700), not a second file. `UiTheme.font("body" | "bold" | "head")` returns them (cached);
  buttons use bold, `UiTheme.label()` uses the head font by itself for size >= `TITLE`.
- **Textures** `assets/ui/panel.png` (9-slice, riveted iron frame + stained parchment + burnt edge) and
  `iron_{normal,hover,pressed,disabled}.png` come from `tools/make_ui_textures.gd` (deterministic; rerun, then
  `godot --headless --path . --import`). Panel stretches its centre, so a big panel shows larger stains.
- **Colours: two sets, pick by surface.** On parchment (inside any `PanelContainer`): `INK` text, `INK_DIM` secondary,
  `BLOOD` headings, `WARN` messages. On the dark backdrop or on iron plates: `TEXT`, `DIM`, `GOLD` (unchanged values).
  `UiTheme.label()` now defaults to `INK` (was `TEXT`), the theme's Label colour is `INK`; text drawn straight on the
  dark backdrop must pass `UiTheme.TEXT` explicitly. `UiTheme.heading(parent, text, size)` = blood-red head font.
- **Focus**: gold 4 px outline, faint gold wash, dark halo (`UiTheme._focus()`); checked on iron and on parchment in
  the screenshots. Disabled buttons use `#8a8678` text on the dark plate.
- **API**: `UiTheme.hint(action) -> "C · Y"` (key, then pad; one alone if the action has only that: `pick`,
  `pick_add`, `clear_pick` have no key, `cam_in`/`cam_out` have no key; unknown action gives ""),
  `UiTheme.action_button(parent, text, action, min_size)` (child Label with the hint at the right, 18 px).
  Keys are read from the physical keycode, so they show the US-layout name (Esc, F3, Space).
- **Back / Enter**: quick battle menu: Back (Esc · B) is last, focus starts on the first preset, a "New seed" button
  (R · Y) replaces the seed label. Main menu load view: Back (Esc · B); focus starts on the first save (on Back only
  when there are no saves, where it is the only button). Campaign pause menu: Resume shows `pause` (Esc · Start) and
  keeps the first focus (it is not a Back). `ui_cancel` is Esc and B only, Enter is `ui_accept` only (tested).
  **Not changed (outside these menus):** in `Battle`, the `leave` action is Enter and pad B (pause and result panel,
  `game/battle.gd` around line 218): that is probably where the owner met "Enter goes back". Task 5 / the gameplay
  phase should look at it.
- **Touched outside the plan's file list** (colour changes only, so text stays readable on the new parchment):
  `ui/map_screen.gd`, `ui/city_screen.gd`, `ui/battle_hud.gd` (deploy panel). Tasks 3, 4 and 5 rewrite those screens:
  keep the INK/BLOOD/WARN colours for text in panels.
- Quick battle menu was compacted (title 40, buttons 44) so all six presets and a 3-line description fit 800 px.
## Task 8: five sounds (main session, 2026-11-15)

- clash 1-3: three hits cut from a real sword recording in the Sonniss bundle (344 Audio, Historical Weapons Vol. 2),
  0.7 s each (was 1.0 s), light compression, peak -3 dB; about -21 to -23 LUFS (the old ones -11 to -20).
- arrow (1.25 s, was 1.0 s) and order horn (2.5 s, about -16 LUFS like the old one): ElevenLabs sound effects.
  The spectrograms look right (arrow: noise whoosh then a thud, no tonal sweep; horn: a low harmonic tone), but
  nobody has listened yet: owner task.
- File names unchanged, so `view/battle_audio.gd` is untouched. Sources and prompts in `assets/sounds/SOURCES.txt`.

## Task 2: ink kit and parchment

Done as planned. Differences and the API for Task 4:

- **Files:** `ui/ink.gd` (`class_name Ink`, static only), `ui/parchment.gdshader`, test `tests/test_ink.gd`, dev
  picture `tests/render_ink_shot.gd` (`xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s
  tests/render_ink_shot.gd` writes `build/shots/t2/ink_kit.png`).
- **Parchment:** `Ink.parchment(rect, seed, tint := Ink.PARCHMENT_TINT, burn := 1.0) -> ColorRect` (mouse ignored,
  shader uniforms `seed`, `tint`, `burn`, `size`). It is a child Control, so it covers its parent's own `_draw`: draw
  the ink on a sibling Control added after it (the map uses `draw.connect` on two plain Controls).
- **Colours:** `INK` (brown-black), `INK_SOFT`, `FADED` (old brown, roads), `FADED_RED`, `BLOOD` (dried), `FRESH`
  (fresh red: selection and march), `PAPER` / `PAPER_DARK` (light text on dark flags, building fill),
  `PARCHMENT_TINT`.
- **Pure geometry (tested):** `wobble(points, seed, amount, step)` (ends stay put), `dashes(points, dash, gap)`,
  `circle_points(centre, r, seed)`, `castle_parts(base, level)` / `castle_size(level)` (keep from level 2, four
  towers from 3, stops growing at `KEEP_MAX` 4), `banner_rect(base, text_w)`.
- **Drawing** (all take the CanvasItem first and a seed last; same seed, same picture): `line`, `outline` (closed),
  `dotted`, `ring`, `mountain(ci, foot, size, seed)`, `tree(ci, foot, size, seed)` (one in five or so is dead),
  `forest(ci, centre, radius, seed)`, `castle(ci, base, level, colour, seed) -> Rect2` (base = bottom centre),
  `banner_pin(ci, base, colour, text, font, font_size, selected, seed) -> Rect2` (flag rect; the pin's foot is at
  `base`, the flag 58 px above), `building(ci, rect, kind, level, colour, seed)`.
- **For Task 4, `building`:** level 0 is a dashed plan; from 1 a house in elevation with a storey of windows per
  level; `keep` adds a tower, `barracks` crossed spears, `market` a striped awning, `wall` battlements; any other kind
  (e.g. `towers`) is a plain house, so new building kinds need no new code. It fits whatever rect it gets, so the
  town layout decides the size; check it reads at the town screen's scale.
