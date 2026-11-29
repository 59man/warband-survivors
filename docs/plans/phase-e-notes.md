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

## Task 2: regiments in the sim

- A band is a regiment: `BattleSim._new_band(side, key, rid, order, at, facing, width)` is called only at spawn (`_place`,
  `_place_inside`, a wave's regiment, a lone `spawn`) and once per summon cast (`_spawn_summons`, the troops of a cast share
  `cast`). `bands[b]` = {order, key, rid, anchor, facing, goal, goal_facing, point, run, width, shape, ranks, offs, pace,
  slack, dirty, via}. `point` (not in the plan) is the HOLD order's point that several bands share: `anchor_of` and
  `SideAI._hold_ids` compare it (the anchor now marches). `class_band`, `_join_class_band`, `_common_shape`, `_band_size`,
  `_expand`, `Formations.hold` / `_classes` / `_figure` and the "army" layout are gone.
- Orders: `order_units`, `set_shape`, `halt_units`, `deploy_line`, `deploy_shape` reach every man on the ground of the bands
  of the ids given, plus the ids themselves on a wall-top (`_band_members`): a person's selection is a whole band, and a
  computer group order (`group_ids` leaves wall men out) still leaves wall posts alone. Several bands of one Hold stand side
  by side (`Formations.lay_bands`): each class a row, BAND_GAP (new, 3 m) apart, centred on the point plus the class offset
  when the bands are of several classes (as the old army layout); `width` > 0 is shared by men within each class row less
  its gaps. Halt forms each band afresh round its men, in a line (as the help says). `wall_order` is not a band order: it
  marks `SimUnit.wall_post` per man; its rest holds at the door first (so its band order cannot cancel the way up).
- Ranks (Ruling 3): `ranks` holds unit ids by index, rank = i / width, file = i % width (`SimUnit.rank`, `file`,
  `rank_face`), the last rank centred. `Formations.step_up` (from `_die`) and `sync` drop a man with the file behind
  stepping up and the band's last man filling the hole at the back (`_drop`): depth before width. A band forming afresh
  (after a Charge, a halt) lines up by where its men stand, its anchor at their front (`_line_up`); width is fixed until an
  order gives one.
- March and wheel (Ruling 4, controller ruling on speed): `GameData.WALK_MULT` 0.6 added; Hold walks, Follow and Charge
  run (`bands[b].run`); `BattleSim.set_run(side, ids, on)` added now (Task 8's interface). `_march` once per step per band in
  id order; `Formations.rank_slots` per marching band, one pass per man. The anchor follows the nav path round blocked
  ground (`Formations.via`, NavGrid waypoint); slack is off while a slot is on blocked ground (a 40-man block crossing an
  8 m bridge otherwise deadlocked: the men waiting at the bank blocked the laggers the anchor waited for).
- Loose (today's code): wall-top, ladder (a climber keeps his band now; `column` cleared), stairs and their way, `went_down`,
  routed, ladder columns (`SimUnit.column` per man, no column bands), a Charge band, and (beyond the brief, per the plan's
  architecture line) every man in a siege's town (inside the walls, the gateway, a breach: `BattleSim.in_town`) and every
  man of a band whose goal is there: loose ground men of a holding band stand as a block at its goal, as before phase E.
  Without that the attackers' Hold of the keep's yard stalled for good (men pressing on slots inside buildings; the
  wall-only siege of test_wall_tops never ended).
- BattleSetup: side `regiments` ({key, men, id}); `regiments_of(d)` uses them only while their counts equal `units` (tests
  and tools edit `units` after Presets.make's scale_units, which now stores regiments). `scale_units` scales each regiment
  (at least 1; 100 spearmen at 0.25 are 12 + 12, not 25). Waves: one regiment per arrival, WAVE_TIME / regiments apart, in
  ranks at the wave point (no shuffle, no SPAWN_GROUP / WAVE_JITTER). Spawn: the regiments laid out by lay_bands round
  `at`, facing the nearest other side, each man on his slot (PLACE_JITTER kept).
- Banner (Review Focus 2): `band_banners` sits over the larger part, ground or wall-top and ladders.
- Fixes found on the way: NavGrid cached a path to a goal in blocked ground under the same key as a free goal in the same
  8 m cell (`_key` gets a `wet` bit): a slot walking off the river left men on the bank for good.
- SideAI (minimum to keep its plans whole, Task 7 owns the rest): river posts and crossings by whole bands
  (`_whole_bands`; a band is over the river when most of its men are); the riders run to the wing point; the archers run to
  the bank while forcing a crossing.
- Help: the Orders page note says an order moves whole regiments, Hold walks in ranks and wheels, Charge runs.
- Tests: new `tests/test_regiments_sim.gd` (16). Changed to the regiment rules (each with a "phase E Task 2" comment):
  test_battle_scene (box order, right drag and click widths and points, wall order point), test_deploy (point width,
  army layout, deep block, order width), test_shapes (partial shapes, mixed holds, faces out per band, wedge of 60),
  test_selection_orders (two regiments), test_morale (rally keeps the regiment), test_wall_tops, test_stairs (blockers are
  regiments of one), test_ladder_queue (column per man; a gap bound of GAP - 2 x SLOT_TOLERANCE), test_breach (30 defenders),
  test_siege_ai (column per man; riders checked from 3 s), test_siege_class (scale per regiment); test_sim_core's
  `_expand` test removed.
- Re-pinned hashes (all by the regiments): test_classes (seven presets), test_effects CRY_HASHES, test_morale
  MORALE_STATE_SKIRMISH / SIEGE, test_sim_core field and test_armour (both 1885484682 -> 2781843018).
- Profile, size 1.99 seed 1, quiet machine (load 0.9): field step_avg 11.33 ms (baseline 13.04; limit 14.34), roster
  10.49 ms (12.42; limit 13.66). The base commit measured 13.08 on field in the same hour.
- Battles, seed 1, size 1: mirror 95.6 s (was 139.1), field 60.2 (69.2), siege 131.7 (151.3), defence 900 (900, the
  defender's archers all died, were 10 left), crossing 191.3 (174.4), skirmish and last_stand as before; Task 11 tunes
  length.
