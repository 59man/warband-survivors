# Phase E notes

## Task 0: baselines (main fa1e701, 2026-11-29)

- Profiles, size 1.99 seed 1: field step_avg 13.04 ms (peak 1988 units), roster 12.42 ms (peak 1973). Task limits (+10 %):
  field 14.34, roster 13.66; the phase ends at 13.6 or under on field.
- Durations, size 1, seeds 1 to 3 (s): mirror 139.1, 74.6, 118.8; field 69.2, 64.6, 70.7; siege 151.3, 151.2, 149.8;
  defence 900, 900, 900 (time limit). Mirror is already under Ruling 12's 150 to 210 s (and the 150 to 200 s noted in the
  brainstorm): Task 11 must lengthen it.
- Auto-resolve: AUTO 23/24 (0.168), AUTO_HOLDOUT 29/32 (0.185), AUTO_SIEGE 14/24 (0.226), AUTO_ROSTER 4/8 (0.171),
  AUTO_MANGONEL 4/4 (0.163), AUTO_LOSER loser_err 0.157.
- Phase 7 exit test: shield_shot plain 2/3, forest 3/3 (5/6); horse_bow plain 0/3, forest 0/3 (0/6, about 2 % left).
- Siege balance: walls_hold 5/5, gate_time 5/5 (no gate break in 900 s without rams), no_walls 0/5, assault 0/5 (gate broken
  at 316 s); runtime 704 s.
- Scripted campaign seed 1: 7 turns, loss for the Humans (dead win), 1 battle fought, 1 siege assault.

## Task 1: regiment sizes and `Regiments`

- `GameData.CLASSES[cls]` gained `regiment` (inf 60, rng 60, cav 40, mage 4, siege 1) and `impact` (cav 1.0, inf 0.25, others 0).
- Unit `regiment` overrides: `halberdier`, `longbowman`, `pyre_warden` 40 (tier-3 foot and shooters); `knight`, `stampede_lord` 30
  (tier-3 riders); `swarm` 120; `colossus`, `bound_horror` 1 (single-figure monsters).
- Differs from the plan: `ash_fiend` (a 30 hp summoned demon, called several per cast) keeps the infantry 60, not 1, since its
  model is a normal-size figure; Task 2 or the summon rule may revisit. The hero and structures give `size_of` 1 (no `regiment`).
- Constants added as named: `WHEEL_RATE`, `WHEEL_WIDTH`, `RANK_SLACK_MAX`, `SLOT_SLACK`, `SECOND_RANK_REACH`, `CONTACT_GAP`,
  `IMPACT_DMG`, `IMPACT_MIN`, `MORALE.impact_shock`. No `RUN_MULT` exists in GameData; none added (Task 2 decides).
- `split` spreads evenly, so 90 recruits are 45 + 45 (not 60 + 30).
- Nothing uses any of it yet; the state hashes are unchanged.

## Task 10: variety inside a regiment (view only)

- `tools/blender/units.py --variants 3` writes `<key>_v1_ss.glb` and `<key>_v2_ss.glb` (variant 0 is the plain `<key>_ss.glb`,
  not rebuilt, so the old files are byte-identical). The shared builders look at the module global `VARIANT`: `head` (v1 dark
  beard, v2 headband and grey stubble; human heads only), `kettle` (nasal bar / rust crest), `cap` (felt brim / feather),
  `hood` (cowl / scarf), `sword` (longer blade / shorter rusty blade), `polearm` spear (broad blade / team pennon). A troop
  none of them changed has no variants (`write_variants` skips it). `NO_VARIANTS`: the Captain, the three engines, `centaur_bow`.
- 27 troops have three looks (list `VARIED` in `tests/test_unit_models.gd`): every human-headed troop of the Humans and the
  Dead, the Cult's human troops. One look: monsters, the Beasts, `swarm`, `charger`, `shooter`, `corpse_candle`, `rot_cantor`,
  `gravedigger`, `fiend_caller`, `ash_fiend`, `bound_horror`, engines, Captain. 54 new `.glb` plus their `.import`.
- `UnitRenderer`: look = `id % count` (it probes `<key>_v<i>_ss.glb` until one is missing), size +-4 % (`SIZE_JITTER`), tint
  +-6 % brightness (`TINT_JITTER`), both from a hash of the id; the Captain has no jitter. The tint is a `tint` uniform in
  `view/team_colour.gdshader` (touched beside the task's list) and `TINTS` = 5 shared materials per side, not an
  instance uniform: the shader's own comment says instance variables are limited to 4096 slots and a siege has about 2000 units.
- Render cost (llvmpipe, xvfb, field `--battle-size=1.99`, static frame): draw calls 2018 before and after (still one
  MeshInstance3D per unit, no multimesh); verts 1 391 164 to 1 449 606 (+4 %, the variants carry 5 to 40 triangles more);
  distinct meshes 50 to 104, materials 2 to 10. No sim change, so `step_avg` is unchanged. Frame time on software rendering
  is noise (102 to 112 ms either way); the owner's `tools/perf_game.sh` on the real GPU stays the final word.
