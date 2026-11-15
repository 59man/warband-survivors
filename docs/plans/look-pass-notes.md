# Look pass — notes per task

What each task changed against `docs/plans/look-pass.md`, and what later tasks must know.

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
