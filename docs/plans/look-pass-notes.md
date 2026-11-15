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
## Task 6: Grim and real unit models

Triangles per `<key>_ss.glb` (counted by importing the files in Blender), budget = before + 30 %:

| model | before | after | budget |
|---|---|---|---|
| recruit | 522 | 458 | 678 |
| spearman | 592 | 616 | 769 |
| hunter | 564 | 564 | 733 |
| archer | 592 | 696 | 769 |
| hero | 812 | 812 | 1055 |
| squire | 838 | 862 | 1089 |
| rider | 1094 | 1094 | 1422 |
| swarm (Ghoul) | 292 | 308 | 379 |
| charger | 632 | 632 | 821 |
| shooter (Hexer) | 340 | 372 | 442 |

What changed (all in `tools/blender/units.py`, game code untouched):
- Palette: lighter, still muted. Vertex colours are linear, so the old darks (`#2a2622` = 2 % reflectance) rendered black in
  game; cloth, leather, mud, hide and wood are lifted, plate is a dirty light steel, new `mail` (darker, duller),
  `padded` (quilted linen), `rot` (dark green-grey patches on the Dead).
- Wear is baked into `_ss.glb` only (`weathered()`): mud rises from the ground to 0.65 m, every face varies a little
  (stains; on metal +-18 % so plate looks dented, and about 1 face in 6 rust-tinted), undersides darker.
  **Team faces now carry alpha 0.45 to 1** (dirt colour in rgb, lower alpha near the ground), so the existing shader
  `mix(rgb, side_color, alpha)` shows a stained, mud-hemmed tabard in any side colour. Non-team faces stay alpha 0.
- Foot troops (recruit, spearman, hunter, archer) scaled 1.04: about 1.78 m to the top of the head.
- Recruit: quilted jack in three padded bands, padded arming cap, wood-axe raised in the right fist, knife on the
  belt, **no shield** (was billhook + round shield; plan: "short weapon no shield").
- Spearman: mail hauberk and mail skirt, battered breastplate at the tabard neck, bigger heater shield (0.5 x 0.8 m),
  spear 0.2 m longer.
- Archer: quilted jack with team tabard, mail coif, **quiver on the back** with the arrows over the right shoulder
  (owner's fix list). Hunter's quiver was already on the back (checked in the back view), unchanged.
- Hero, rider: mail under the plate. Squire: quilted jack.
- The Dead: Ghoul gets rotten patches, a bone forearm and a rusty cleaver; Charger's lance head is rust; Hexer has
  bone hands and a rusted sickle.

Checks: `tests/test_unit_renderer.gd` gained `test_every_model_is_one_surface_with_team_faces` (every non-structure
key in `GameData.UNITS`: model loads, one surface, some alpha > 0.9, some alpha 0; mutation-checked). Selfcheck
TESTS 360/0, BATTLE and CAMPAIGN lines equal to before except the timing fields. Shots in `build/shots/t6/`
(`units.png`, `units_action.png`, `battle.png`, plus `battle_compare.png` before|after crop and `far_men_crop.png`
from the battle pitch).

Open points:
- `render_units_shot.gd` has no ambient light, so its pictures stay dark; the battle view's light is Task 7's.
- The Blender Cycles previews (`build/preview/`) were not re-rendered and show clean colours (wear is only in `_ss`).
- Archer and spearman both wear a grey kettle with a team tabard; they are told apart by the bow vs the long spear
  and big shield. If the owner mixes them up in play, give the archer a hood or a cap instead.
- Frame rate not measured here; every model is within its triangle budget (largest rise: archer +18 %).
## Task 7: battlefield ground, light and haze

- New `view/ground.gdshader`: muddy earth with grass patches, ruts and darker wet patches, from world-space noise. The
  noise is one 256x256 seamless fractal texture (r broad, g medium, b fine) that `BattleView._get_ground_noise()` makes in
  about 26 ms at start-up, so there are no texture files and any arena size or generated map works. Uniforms `tint`
  (also multiplied by the mesh's vertex colour), `grass_cover`, `roughness`, `puddles`.
- One material helper, `BattleView._ground_material()`, gives every ground surface its look: the arena ground, the outer
  ground (tint 0.35 darker, little grass), the hill (pale dry grass, vertex colour still darkens the foot), the forest
  floor (dark leaf mould) and the marsh (black-green, glossy, `MARSH_ROUGHNESS`). `_vertex_coloured()` and the old flat
  colours are gone.
- Light: sun lower (pitch -33 instead of -52, longer shadows), colder (`#c2d0ea`) and stronger (1.35) to make up for the
  lower angle; sky a little darker and colder; fog denser (0.0018) and colder, so the far edges fade into haze.
- Units still stand out: the ground is mid-dark brown and olive, the blue and red units read against it in the
  screenshots (`build/shots/t7/`: `before_*.png`, `field.png`, `defence.png`, `field_hill.png`).
- A first version with the noise computed per pixel (about 12 value-noise lookups) cost about 18 % of the frame rate on
  the integrated GPU (size 1: 144 to 118 fps); the baked texture removed all of it. Do not move the noise back into the
  fragment shader.
- Frame rate, `gamescope --backend headless ... tools/perf_game.sh --seconds=30`, before then after, back to back on a
  loaded machine (other sessions running, so absolute numbers are lower than in `docs/decisions.md`):

      before size=1 units=1001 avg_fps=147.1 p99_ms=9.18 low1_fps=98.8   after avg_fps=148.7 p99_ms=9.09 low1_fps=101.0
      before size=2 units=2001 avg_fps=88.7  p99_ms=17.64 low1_fps=42.3  after avg_fps=85.2  p99_ms=25.00 low1_fps=36.8
      before size=3 units=3001 avg_fps=45.7  p99_ms=38.90 low1_fps=17.4  after avg_fps=43.3  p99_ms=43.76 low1_fps=18.3

  Size 1 and 2 average within 4 %. Three more A/B runs of size 1 alone: 150.6/152.7, 144.3/146.9, 147.9/147.6 fps
  (before/after). The size 2 low-1 % difference is within the run-to-run noise seen between repeated runs.

## Task 5: battle HUD and garrison panel (branch `look-t5-hud`)

- Always-on parts (status text, order menu) stay light text on dark: Alegreya, black outline; the order menu is a dark
  plate in an iron frame (not parchment), so it hides no more of the field than before. Panels that appear (pause
  and help, result, garrison) are the `UiTheme` parchment panel with real buttons that take the focus.
- Hints: the order menu, status line and help read their keys from `UiTheme.hint` through `BattleHud._hint(action)`,
  which shows the key or the pad button depending on the last device used. `KEY_SELECT` / `PAD_SELECT` are gone
  (`Controls.SELECT` is used); pad names changed with it (RB / LB / RT / LT instead of R1 / L1 / R2 / L2).
- Back / leave: the `leave` action has NO key now, only pad B. Enter never leaves. Pause panel: Esc or the Continue
  button resumes (Continue has the focus, so Enter / A resume), the Leave button (B hint) leaves; pad B also leaves
  from the pause panel (after the 1 s lock, as before). Result panel: the Back button has the focus (Enter / A press
  it), Esc or B leave. The pause panel's page keys (Tab, RB, LB) are handled in `Battle._input`, because a focused
  button would take Tab for focus movement.
- Garrison panel: a `BattleHud.DeployPlan` control draws the town from `sim.blocks` (walls, towers, gate red, keep,
  houses) and a badge with the group's first letter at its post (walls: nearest wall spot, gate: `gate_inside`, keep:
  the keep yard), read live from the sim. No rule change. It is plain lines, not the Task 2 ink kit; swap it for
  `Ink` calls if you want the same hand-drawn wobble.
- Tests changed: the three old leave tests (Enter leaves, A is not leave) became Enter / A never leave, B leaves,
  Leave button and Back button leave, Esc / B leave the result; `result_text()` now ends with the Back button text
  ("Back to the campaign"); menu hint test and a size test of every HUD panel (>= 18 px, inside 1280x800).
- Screenshots: `build/shots/t5/{field,defence}_*.png`; the result panel and the pad menu were drawn with a scratch
  script, not a committed dev shot.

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

## Task 3: campaign map drawn, army selection made obvious

Done as planned, with these differences:

- **Layers:** `MapScreen._draw` paints only the dark backdrop; then the parchment (`Ink.parchment`), a ground layer
  (roads, stops, mountains, forests, castles; redrawn on `refresh()` only), the node Buttons (city names are the
  Buttons' own text in IM Fell 22 px with a parchment outline, under the castle), a top layer (marks on reachable
  places, the march path, every banner pin, the focus box; redrawn when focus or an army moves), the pin Buttons, the
  panel. The focus box on nodes and pins is drawn by the map (gold between two dark lines, `_draw_focus`), not by the
  theme's focus style, whose dark shadow hid the castle under it.
- **Selection:** every army of the faction whose turn it is has a pin Button (`army_pin(id)`): A / Enter / left click
  selects, right click marches to its place, D-pad up from a city reaches its banner. Selecting through the node still
  works. The selected pin is outlined in fresh red with a red ring at its foot; the path is a fresh red ink line as
  far as the army gets this turn, dashed beyond, with an arrowhead; reachable places get a red ring and a hostile one
  a red cross. The panel's first line says what to do next with `UiTheme.hint` keys (`next_text()`).
- **Esc:** with an army selected, Esc (and B) clears it; with nothing selected Esc is the scene's menu key as before.
- **Decoration:** `CampaignData.MAP.seed` (new, 1307) seeds it and the parchment. 22 clusters of mountains or
  forests at random centres, each symbol kept clear of roads, stops, every city's castle and name at the highest keep
  level (plus room for banners above), the burnt edge and each other (`_place_decoration`, tested). A generated map
  only needs `nodes`, `roads` and a `seed`.
- **Panel frame fix:** the frame was cut off because the wrapped labels had a 270 px minimum width, which with the
  panel's 26 px content margins made the panel 322 px wide instead of 302 (ending at 1284). Labels are now
  `PANEL_TEXT_W` (248) wide and the city title wraps; tested (`test_panel_frame_inside_the_screen`).
- **Public API added:** `army_pin(id)`, `path_points()`, `reachable()`, `decoration()`, `city_plate(n, level)`,
  `node_pos(n)` (was `_pos`), `next_text()`. Signals and `Campaign.move_army` as the only change are unchanged.
- **Ink changes in this task:** forests denser, map parchment tint a little darker (`Ink.PARCHMENT_TINT` #b49b6d).
- **Known:** the stop just west of Saint Orrin's Ruin (node 5) sits so close to it that its focus box covers the
  first letter of the name while focused (map data; the map generator should keep stops about 120 px from a city).

## Task 4: the town as an inked plan (branch `look-t4-town`)

- **Layers** (same recipe as the map): dark backdrop (`CityScreen._draw`), `Ink.parchment(PLAN_RECT, seed)`, an ink
  layer (`_draw_ink`, redrawn on `refresh()`), the place Buttons, a top layer (`_draw_top`, the cursor), the side panel.
  The seed comes from the city's map node, so each city has its own stains. `PLAN_MARGIN` (30 px) keeps the walls off
  the burnt edge: `plan_scale` is a little smaller than before (town 10 to 9.06, city 6.45 to 5.97, village stays 10).
- **Ink:** road (dotted, gate to keep, starting after the wall's name); scenery houses and any layout building a place
  does not stand for, by `Ink.building`; walls as stone-coloured bars with ink edges (a second course line at wall level
  2), dashed before the wall exists; gate as a plank door; tower blocks (`BattleSetup.TOWER_SIZE`) solid with a cross for
  the first `BUILDINGS.towers.count[level]` towers, dashed for the rest; keep in the faction colour (grey when unowned);
  other buildings by kind and level in paper colour. Unknown kinds draw as `Ink`'s plain house; every key of
  `CampaignData.BUILDINGS` has a place and every layout of `CityLayouts.BY_SIZE` draws (looked at village, town, city).
- **Place buttons** draw nothing but their name and level (18 px, ink with a paper outline) at the bottom of their
  box. The wall and towers places are "structures" (not a piece of the layout): their button is only a 150 x 48 name
  next to the wall line (towers stacked above the wall's), because the walls, gate and tower blocks are drawn where they
  stand; they have no building picture. Disabled places read in a slightly lighter ink, the reason is in the side row.
- **Cursor:** red ink outline (`Ink.FRESH`, 4.5 px, on a pale paper halo and a faint red wash) round the focused place;
  for the wall also round the gate, for towers round every tower block. Test hook `focus_outlines()` returns those rects.
  The theme's gold focus box is not used here (empty focus style), as on the map.
- **Side panel / X panel:** theme parchment as before. New: a "Back to the map" button (Esc · B, in the D-pad
  order, not first), `Garrison and recruits` and `Close` are `UiTheme.action_button`s, the hint lines and the "builds
  it" text read keys from `UiTheme.hint`. New API: `back_button()`, `focus_outlines()`.
- **Ink change:** `Ink.building` draws kind `towers` with the keep's tower mark (was a plain house). Nothing else.
- **New dev picture** `tests/render_city_shot.gd` (`--size=village|town|city --built --focus=<key> --out=...`), since
  `--campaign-shot` only shows Harrowgate (a town) half built. Shots in `build/shots/t4/` (`c_city.png`,
  `c_city_panel.png`, `village_built.png`, `city_built.png`).
- **Known:** the "Towers" and "Wall and gate" names stand beside the wall, not on the tower blocks, so in a town the
  towers' name floats in the middle left; the red outline on focus ties it to the blocks. The X panel keeps its 0.75
  black dim, so the plan behind it is barely visible. Not tested: a real gamepad.

## Task 9: close (main session, 2026-11-15)

- Full selfcheck on the merged branch: 386 tests, exit 0; BATTLE / CAMPAIGN lines equal to `main` (timings aside).
- Frame rate on a quiet machine, `main` vs `look-pass`: `docs/decisions.md` "Look pass frame rate" (about -2 % average,
  about -8 % on the slowest 1 % of frames at 2000 units).
- Whole-branch review (fresh reviewer). Fixed: pad B on the pause panel left the battle with no confirm, now it
  resumes (only the Leave button leaves); the map's "Choose where to march" text now says to move to a place first;
  new test that every building key has a place in every city layout. Checked and not a bug: the quick battle
  description uses INK_DIM, but it sits on the parchment panel. Left open (small, latent): a second glide of the same
  army can snap its pin (`map_screen.gd` `_glide_along`); `Ink.castle` resets the canvas transform after its shadow;
  `_draw_top` allocates per draw (small map); the result panel's Back hint is hard-coded "Esc · B".
- Moved the road stop next to Saint Orrin's Ruin (map data, drawing only) so its focus box no longer hides the name.
