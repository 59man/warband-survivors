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
