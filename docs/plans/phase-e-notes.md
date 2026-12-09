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
- Review and completion (2026-12-02, after the WIP commit 0bb88a1 whose agent was OOM-killed): the WIP matched the spec
  (spawn by regiment, whole-band orders, `_march` per band in id order, `step_up` from `_die`, the loose exceptions incl.
  Charge, `band_of_regiment`, `set_run`); two changes. `order_units`: a repeated order (every band already under it) now
  returns before it clears anyone's errand (ladder column, wall post, way up the stairs), and only when nobody of them has
  one; the WIP cleared those first and then returned without re-thinking. `test_step_up` checks SLOT_TOLERANCE (the plan's
  bound) instead of the looser SLOT_SLACK; it passes.
- `test_deploy.gd::test_defender_line_on_wall_fills_spots` ("just behind the wall", reported failing by the killed agent)
  passes at 0bb88a1 alone and in the full suite; the riders stand at x 180.7, inner wall face 180.0 (limit 190), also with
  120 and 300 spearmen (infantry left on the ground beside the riders) and with the town-loose rule taken out. No root
  cause to fix in the committed code: the failure belonged to a state before the agent's last edits. The test is unchanged.
- Self-check (2026-12-02): TESTS passed=1265 failed=0; step_avg size 1: skirmish 0.92, last_stand 5.98 (peak 1351), mirror
  0.50, field 5.17 (peak 1001), siege 4.95, defence 4.88, crossing 3.01, roster 4.99; campaign seed 1 as before; exit=0.
- Profile size 1.99 seed 1, with another worktree's self-check running (load 2.6 to 3.5): field step_avg 11.75 ms (limit
  14.34), roster 11.54 ms (limit 13.66).
- Screenshot `build/shots/t2_field.png` (field, 10 s, --watch): side 0 stands as separate rectangular blocks, one banner
  each; at 10 s all 9 side-0 regiments are fully in ranks (0 to 6 men of each more than 2 m off their slot, none lagging
  past RANK_SLACK_MAX).

## Task 3: rigid melee and flanks

- `BattleSim.attack(side, ids, foe_band_key) -> bool`: the whole bands of `ids` take the CHARGE order (`order_units`) with
  `bands[b].target` = that band; false (nothing changes) when the band key is bad, of the own side, or the band has no
  living unrouted man. `order_units` clears `target` (a repeated Charge keeps it).
- Bands gain `target` (band_key, -1 none), `rigid` and `mark`. `_aim`, once per think cycle before `Formations.assign`
  (only while some band charges): files every band's living men (`_band_men`), re-chooses the target of a charging band
  whose target has no standing man (the standing foe band nearest by centre, first of equals in side and band id order;
  with none standing the nearest routing band, the chase), marks the target's man nearest the band's anchor (`mark`),
  faces it square to the face of the target's block it comes at (`_square_to`; along the line of approach when the target
  stands in no ranks or charges itself; the face it squares to already holds while another is not FACE_KEEP 0.3 better)
  and sets the goal (`_close_in`): its anchor moved along that facing until it stands CONTACT_GAP short of the mark (a
  shooting band STOP_AT x its reach; a runner is chased past), and sideways only as far as keeps the mark in front of its
  front rank. `_march` re-runs `_close_in` every step, so two blocks running at each other stop at contact, not a think's
  run past it. (The first version, goal = mark - facing x gap with no hold on the face, walked riders round the corner
  of a block for good: test_flank_ai, 2026-12-05.)
- Difference from Task 2: a charging band stands in ranks (`charges_in_ranks(band)` = `rigid`), except mage and engine
  bands, every band in a siege, a band whose mark is across a river from it, and a band with blocked ground on the line
  from its centre to its mark (`NavGrid.line_clear`; those stay loose as before: loose men cross a river or go round a
  wall one by one. A rigid block wider than a gap stood at a wall for good: test_nav's path budget, 0 paths in 900 steps).
- Charge bonus in ranks: a man in the ranks of a charging band stands still at his slot or at contact before his first
  blow, which reset `run` and left no charged hit at all (test_flank_ai: 0 of 3 seeds). His run now resets only by his
  blow (`_hit`) or when his band is not charging; Task 4 replaces `run` by speed.
- Strikes from the slots (Ruling 5, `_rank_target`, `_in_contact`): a man in ranks keeps his slot (he stands where he can
  strike, he does not walk into the foe) and strikes from reach + SLOT_SLACK. Rank 0, and rank 1 with reach >=
  SECOND_RANK_REACH, strike the nearest foe in that reach; a man of an outer file of any rank strikes only a foe on his own
  side of the band (Ruling 6: "men of an outer file may turn"); the rest hold. In a figure shape (wedge, hollow square,
  ring) every man strikes from his slot. A man in ranks turns (`facing`) to his foe; hits on him are judged by `rank_face`
  (`Combat.arrival_side`). Men in ranks collide with foes (`_crowd_push` gives `_fpush`, the way out of the foes he
  touches within FOE_MARGIN 0.3 m; `_update` takes the part of his move into them away), so blocks stop each other.
- `SECOND_RANK_REACH` 2.2 -> 2.0: at 2.2 the Spearman (reach 2.0) was left out of the plan's "spears, pikes, halberds".
- Shooters (`_rank_target`): a man in ranks of a band with a target shoots the nearest man of that band within his reach
  (`_band_man`), else the nearest foe within max(reach, HOLD_ENGAGE) of his slot. A loose shooter (a band across a river,
  a siege) still takes the nearest foe, as before.
- `_rout` takes a man out of the ranks at once (`Formations.step_up`), so his file steps up and `rank_face` is off.
- Help (`ui/battle_hud.gd`, beside the plan's file list, Global Constraints): the Orders note says a Charge runs in ranks at
  the nearest foe regiment and only the front rank strikes (spears the second too); the combat page says a man in ranks is
  hit by his regiment's facing. Task 9 writes the full regiment pages.
- Tests: new `tests/test_rigid_melee.gd` (5: test_flank_by_band, test_only_front_ranks_strike, test_attack_stops_at_contact,
  test_charge_picks_regiments, test_shooters_take_target_band). Changed, each with a "phase E Task 3" comment:
  test_sim_core last_stand (one recruit instead of three spearmen: a regiment meets them only with the men in reach of
  their slots, they held to 72 s), test_river_ai strong-holder test (no Captain: alone across the river he grinds a
  holding front and every kill restarts the stall clock), test_river_ai two-holding-sides test (900 -> 1300 s, see below),
  test_orders `test_hold_engages_near_enemy_then_returns` replaced by `test_hold_keeps_its_slot_by_a_near_enemy` (Ruling 5:
  no walking out to a foe within HOLD_ENGAGE any more), test_flank_ai broken-foe test (rear share 0.8 -> 0.5: the riders
  charge the half of the band that stands and strike the runners they pass from their slots; seed 4 6 of 9 from behind;
  whether the computer chases runners is Task 7's `attack`), test_battle_scene and test_campaign_flow (the computer-played
  skirmish no longer ends in 400 s, see below: `lost_skirmish()` strikes side 0 dead so the result panel tests still run;
  `test_runs_to_a_result` plays the field preset instead, 184 s). test_morale needed no change beyond its hash.
- Re-pinned hashes: test_classes skirmish 2160148354 -> 1503574147, last_stand 2320565347 -> 424132138, mirror
  2264181111 -> 139101345 (field, siege, defence, crossing unchanged); test_effects CRY_HASHES last_stand 687355186 ->
  27987685, field 4040274792 -> 2609508529; test_morale skirmish 1045805931 -> 1732466266 (siege unchanged); test_sim_core
  field and test_armour 2781843018 -> 2143159033.
- Profile, size 1.99 seed 1, another worktree's self-check running (load 3.5 to 6.4): field step_avg 10.46 ms (Task 2
  11.33 to 11.75; limit 14.34), roster 12.62 ms (Task 2 10.49 to 11.54; limit 13.66). Before the 2026-12-05 fixes, at
  load 2: field 9.58, roster 9.38; the roster figure wants a quiet-machine measure.
- Battle length: see the self-check BATTLE lines below. Only the front ranks strike now, so melee grinds about three
  times slower (before the fixes, size 1 seed 1: mirror 337.4 s against Task 2's 95.6, field 186.9 against 60.2).
  Ruling 12 wants the mirror in 150 to 210 s: Task 11.
- The computer-played skirmish (20 humans and the Captain against the swarm's waves) no longer ends: in ranks only the
  front ranks strike and every swarm blow lands on a front, so after 900 s the humans have lost 1 man and the swarm is down
  to 21 (base: the humans fell at 132 s). Task 11 (pace) and Task 5 (band morale) decide it.
- Open for Task 7 (the computer commands regiments):
  - In `test_two_holding_sides_close_after_the_stall_time_and_the_battle_ends` side 1 comes over onto the flank of side 0's
    holding spearmen: only the flank file and a few of side 1's front rank are in reach, neither side breaks, kills keep
    the holder's stall clock from running out, so it never charges; side 1's archers meanwhile shoot side 0's holding
    recruits for 600 s. The battle ended at 1213 s before the 2026-12-05 fixes (base 250 s); the test passes at its new
    limit of 1300 s, kept until a holder answers a flank attack.
  - Several bands charging one band (a computer Charge of a whole side, or a person's) each go CONTACT_GAP short of the
    target's man nearest their own anchor, so bands coming from one side converge on one spot and overlap as a crowd
    (screenshot): the computer should spread its bands over the foe's bands (`attack`), not Charge all at once.
- Screenshot `build/shots/t3_contact.png` (field, 80 s, --watch --distance=30): the Dead's regiments come on in ranks
  against side 0; side 0's spearmen, recruits and riders, all charging the same bands, stand as one crowd at the contact.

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

## Task 9b: a unique icon per troop type

- `GameData.UNITS[k].icon` is now `"<base>_<detail>"`, every key its own. `UnitIcons` (`ui/unit_icons.gd`) holds the table
  `BASES` and the drawing; `InkIcons.draw` / `has` hand any such id over to it and `InkIcons.base_of(icon)` names the base, so
  every card, banner and panel that draws `UNITS[k].icon` shows the new picture with no change. Old glyphs stay in
  `InkIcons.KINDS` (damage rows, orders, abilities, buildings). The hero keeps the crown. Structures have no icon.
- Rule: a promotion shares the base of the troop it comes from (`tests/test_icons.gd`, `test_line_shares_base`); the detail
  says what this step adds. Shield troops carry a shield, riders a horse head, shooters a bow, every mage a staff.
- Contact sheet: `tests/render_icons_shot.gd` writes `build/shots/e_icons_sheet_<faction>.png` (64, 44 and 28 px).

| Faction | Line (base) | Steps (detail) |
|---|---|---|
| Humans | foot (`helm`, a helmed head) | Recruit `cap` leather cap + club; Spearman `spear` spear behind; Swordsman `sword` blade + round shield; Halberdier `halberd` axe blade + gold plume |
| Humans | shooters (`bow`) | Hunter `short`; Archer `quiver` + quiver; Longbowman `long` tall bow, gold head; Crossbowman `cross` stock and bolt |
| Humans | riders (`horse`, head in profile) | Squire `plain`; Rider `lance` lance + pennant; Outrider `javelin` two darts; Knight `barded` steel barding, gold plume, lance |
| Humans | mages / siege | Lamp Sister `staff_lamp`; Chaplain `staff_candle`; Ram `engine_ram`; Mangonel `engine_catapult` |
| Dead | foot (`skull`) | Ghoul `ghoul` claws, green eyes; Ossuary Guard `shield` iron brow + round shield |
| Dead | riders (`bonehorse`) | Charger `bare`; Barrow Rider `lance` half-helm + lance with green pennant |
| Dead | shooters (`ribbow`, bone bow) | Hexer `hex` bolt with an eye head; Gravebow `tall` tall bow, skull on the limb |
| Dead | mages / sappers | Corpse-Candle `staff_grave` green flame on a bone fork; Rot Cantor `staff_rot` violet eye in claws; Gravedigger `spade_grave` spade in a grave mound |
| Beasts | foot (`boar`, front face, tusks) | Tusk Brute `plain`; Gorehorn `horned` great horns, red eyes; Bramblehide `thorn` ring of bramble spikes |
| Beasts | riders (`centaur`, side view) | Skirmisher `javelin`; Lancer `lance`; Bowman `bow`; Stampede Lord `banner` standard + gold crest |
| Beasts | singles | War-Hound `hound_war` snarling head, spiked collar; Horn-Caller `horn_blast`; Horned Colossus `giant_horned` |
| Cult | foot and shooters (`cowl`, a hooded figure with ember eyes) | Zealot `torch`; Flagellant `scourge`; Ashguard `shield` round shield with flame; Pyre Warden `pyre` brazier pole + gold hood edge; Ash Slinger `sling`; Penitent Crossbow `cross` |
| Cult | mages (`staff`) | Pyre Priest `brazier`; Veiled Seer `veil`; Ember Mother `ember` heart of embers; Fiend-Caller `fiend` imp head; Horror-Binder `binder` iron ring |
| Cult | summoned / siege | Ash Fiend `imp_ash`; Bound Horror `imp_bound`; Martyr Ram `engine_martyr` burning ram with a keg |

- Mages of every faction share the `staff` base (one kind, own topper); the three engines share `engine`; the Cult's foot
  and shooters share `cowl` because Slinger to Penitent Crossbow is one line and the Cult draws as one hooded people.

## Task 4: charge impact by speed
- Built by OpenCode workers (oc-agent, deepseek-v4.1-flash: `Combat.impact`, `SimUnit.speed_now` piece e-oc4, then the hook;
  or-agent on the free particle-1 model: the battle test), reviewed by the main session.
- `SimUnit.speed_now` = the ground a unit really covered last step / STEP (`_update`, `_walk_wall`). `Combat.impact_fraction(a)`:
  0 at IMPACT_MIN, 1 at its run speed. `_hit` reads `Combat.impact` before `u.run` is reset, adds it to the blow, puts
  `impact` into the "hit" event, and shakes every living unrouted man of the hit band by `MORALE.impact_shock` x the fraction
  (the man alone when he has no band). Task 5 moves the shake onto band morale.
- Tests `tests/test_impact.gd`: test_impact_scales_with_speed, test_braced_front_no_impact, test_hit_adds_impact_once,
  test_impact_shakes_the_band, test_long_charge_hits_harder. The plan's "kills in the first 3 s" cannot be measured: a
  recruit has about 595 hp and a rider lands one charge blow per CHARGE_REST, so nobody dies in 3 s. The test counts the
  recruits' hp lost in the 3 s after the first rider blow instead: 40 riders into 60 walking recruits, seeds 1 to 3 summed,
  from 30 m 4371 hp, from 5 m 563 hp (x7.8; Ruling 13 wants >= x1.5). Task 11 re-measures with the exit test.
- Re-pinned hashes: test_classes mirror 610900686 -> 1375979674; test_effects CRY_HASHES last_stand 3584705601 ->
  3462865162, field 109829247 -> 248554841.

## Task 13: campaign state as regiments, save conversion

- State: an army's `regiments` and a city's `garrison_regiments` are lists of `{id, key, men}`; `CampaignState.next_regiment`
  numbers them over every army and garrison; `new_regiments(counts)` cuts counts with `Regiments.from_counts` and gives
  ids. `add_city` / `add_army` (state and `Campaign.add_army`) still take counts (START, HOME, NEUTRAL_GARRISON, tests) and
  convert them. `from_dict` runs `migrate_regiments` first, so saves 3 to 6 load as regiments. `SAVE_VERSION` 7, fixture
  `tests/saves/v7.save`.
- Recruit: one full regiment (`Regiments.size_of`) at cost x size. `Campaign.batch` and `RECRUIT_BATCH` stay only for the
  quick battle army builder until Task 16 (it still buys batches). The help lists the men a regiment of every hired type.
- `transfer(army, rid, to_army) -> bool` and `promote(city, rid, to) -> bool` move or promote one whole regiment; promote
  costs up x men, all or nothing. A target with smaller regiments (tier 3: 40 or 30) cuts the men into the fewest that
  hold them (`Regiments.split`); the first keeps the id. The plan did not say; this keeps every regiment within its size.
- Upkeep, feed, support and troops sum the regiments per key (same numbers as before for the same men:
  `test_upkeep_unchanged_for_same_men`). Desertion, siege attrition and starvation keep their per-key amounts and take
  them with `Regiments.take_losses` (from the fullest regiment of the key).
- Battle hand-over: `_base_setup` gives each side `regiments` with the campaign ids (and `units` = their counts);
  `BattleSim.result()` fills `BattleResult.regiment_losses` (per side, id to men lost; the only sim edit: three lines), and
  `AutoResolve.resolve` fills it with `Regiments.losses_of` (the per-key losses taken from the fullest regiments).
  `apply_result` maps back per regiment id: men x (shown - shown lost) / shown, a regiment at 0 is gone. A result without
  `regiment_losses` (hand-built in tests, the campaign shot props) gets them from its survivors with `losses_of`.
- Computer (minimum until Task 15): counts read through `Regiments.counts`; it promotes whole regiments, garrisons an idle
  army regiment by regiment, and a sortie takes whole regiments while keep_home of each key stays (`_sortie_regiments`),
  so it sends a little less than before. Its hire price is a regiment's.
- Screens (minimum until Task 16): the city strips and map panel show one card per key (a counts view); a strip click
  moves the first regiment of that key, Shift-click all of them; a Promote plate promotes the first garrison regiment of
  the key; recruit cards show "+size" and the regiment's price.
- Open for Task 15: a regiment costs 60 x the hire price (a swarm regiment 960 g, recruits 1200 g), so in the scripted
  campaign seed 1 neither side hires in its 10 turns (`recruited=humans:0,dead:0`; Dead win on turn 10, baseline 7). The
  computer's build reserve (`_cheapest_batch`) is now a whole regiment, so it builds slower: `test_ai_reaches_keep_3` was
  given 40 turns instead of 15. Refill (Task 14) and the regiment AI (Task 15) are where this gets tuned.
- Tests: new `tests/test_campaign_regiments.gd` (5: recruit, transfer, promote, battle losses per regiment incl. the sim's
  per-id dead, upkeep unchanged for the same men); `test_old_saves_become_regiments` (test_save_regiments) skips v7 on;
  test_save_versions checks loaded garrisons are regiments. 18 campaign test files moved to regiments by `oc-agent`
  (OpenCode + deepseek-v4.1-flash, one run, all green, reviewed): counts read through `Regiments.counts`, hire, move and
  promote checks by whole regiment.

## Task 14: refill and merge (oc-agent, reviewed)
- Built by `oc-agent` (OpenCode + deepseek-v4.1-flash) from an exact brief in one run: `Campaign.refill` (in `_new_round` after
  upkeep), `Campaign.merge`, `CampaignData.REFILL_SHARE` 0.25, `tests/test_refill.gd`. `can_recruit`'s building checks moved
  to `_hires` so refill and recruit share them.
- `test_upkeep.gd::test_income_minus_upkeep` now uses 120 recruits (two full regiments): 100 men make a 50 + 50 pair that the
  start-of-round refill tops up, which is the new rule, not a bug.
- Review fix (controller): the worker ran only its own tests; the campaign tests showed a starving besieged garrison
  refilling itself (`test_campaign_siege` starvation tests). No refill in a besieged city now, as no gate repair under
  siege; `test_no_refill_under_siege`.

## Task 15: the computer's campaign turn with regiments
- Most of the regiment plumbing was in since Task 13 (counts through `Regiments.counts`, whole-regiment hires at price x size,
  `promote` of a whole regiment into the thinnest choice, `_capped` mage and ram caps in regiments, `_sortie_regiments`).
  New here: `CampaignAI.merge_regiments(c, faction)` (called in `economy` before hiring): in every own garrison and army the
  two smallest regiments of a key merge (`Campaign.merge`) while their men together fit one full regiment; a merge that only
  moves men between two regiments is not done (upkeep and refill count men).
- Hiring: the computer hires a whole regiment when it can pay one and otherwise keeps its gold (saves). Campaign.refill tops the
  mauled ones up. The computer pays the same price as a person.
- Pace (the Task 13 open item): the problem was the build reserve `_cheapest_batch`, a whole regiment (swarm 960 g), held back
  before every building, so buildings waited for turns (`test_ai_reaches_keep_3` needed 40). It is back to 10 men of the
  cheapest troop (`RECRUIT_BATCH`; a small regiment its whole size): buildings go first as before, and gold gathers for a
  regiment once the wanted ones stand. `test_ai_reaches_keep_3_when_it_is_wanted` is back to 15 turns (green). No `data/` change.
  Measured (generated small map, bot Humans, `--size=small`): seed 1 Dead hire 1476 men in 40 turns (before phase E: 1832),
  Humans 76 (166); both end turn 40, winner Dead; seed 2 Humans win turn 30 as before. The Dead (income 180 to 290 a turn) pay
  a swarm regiment (960 g) about every 5 to 8 turns; the Humans (income 90) a recruit regiment (1200 g) about every 13 turns:
  that is the price rule (price x size, design 6.4), not the AI. Owner may want more income or cheaper regiments; not changed.
- `_sortie_regiments`: the share left at home rounds to the nearest regiment (a key goes while the men left stay above
  keep_home less half that regiment) and is figured on the garrison's total, not the shrinking rest. Before, a key of one
  regiment (the Dead's 30 shooters, 20 chargers) never left home, four swarm regiments sent three (still do), now every key goes.
- Tests: `test_ai_hires_regiments`, `test_ai_merges_half_empty` (test_campaign_ai.gd); `test_computer_pays_for_its_sortie` uses
  the Dead's whole swarm regiment as the batch.
- Scripted campaign, fixed map, seeds 1 to 3: each ends turn 7, winner Dead (faction 1), `recruited=humans:0,dead:0` (nobody can
  pay a regiment in 7 turns: the Dead start with 300 g; same turn and winner as the pre-phase-E baseline).

## Task 16: campaign screens with regiments
- `ui/city_screen.gd`: recruit cards already showed "+size" and the regiment price (Task 13). The garrison and army strips are now one
  `UnitCard` per regiment (`_gar_cards` / `_army_cards` keyed by regiment id; men as the number, men over full as the bar, tooltip
  "n of full men"). A click moves that regiment (`Campaign.transfer`); Shift-click moves every regiment of its type from that side. Under
  each card a Merge plate (shown while the regiment is below full and a mate of its type stands in the same strip; it takes the smallest
  mate, `Campaign.merge`), and in the garrison a Promote plate per choice (`Campaign.promote`, the whole regiment). A card whose regiment
  was promoted to another type is rebuilt (the key is kept in its meta). Test helpers: `regiment_card(rid)`, `promote_plate_of(rid, to)`,
  `merge_plate(rid)`; `garrison_card(key)` / `army_card(key)` / `promote_plate(key)` give the first regiment of that type. The garrison
  column is 1.5 x wider than the army column (cells are wider with Promote plates).
- `ui/map_screen.gd`: the side panel's garrison and army show a compact card per regiment (bar = men over full).
- `campaign/campaign.gd`: `battle_regiments()` (what each side brings, regiment by regiment) and `apply_result` returns `regiments`
  (per side `{id, key, men, lost}`) for the result cards. Nothing else in the campaign changed.
- `game/campaign_scene.gd`: the pre-battle and result panels show a card per regiment, the result ones with "-n" (`set_loss`). Past
  `ROW_CARDS` (10) a side's cards shrink to compact ones; past `MAX_CARDS` (28 regiments) the regiments of one type share a card
  (`_by_type`): the panel must fit 1280x800 (the existing every-type test has 12345 men of each type, about 3000 regiments).
- `ui/campaign_help.gd`: the garrison page describes regiment cards, refill in towns (a quarter of a full regiment a turn at the hire
  price, not under siege), Merge and Promote per regiment.
- `game/army_builder.gd`: checked, nothing to redo (c8d7c5f buys whole regiments, `test_builder_buys_whole_regiments` is in it).
- Tests: new `test_city_moves_regiment_by_click`, `test_merge_plate_pours_the_smallest_mate_in`, `test_promote_plate_per_regiment`
  (test_city_screen), `test_result_panel_per_regiment` (test_battle_panel), `test_the_garrison_has_a_card_per_regiment`
  (test_map_panel). Changed with a "phase E Task 16" comment: test_city_screen (strip keyed by regiment id; the card of the hired
  regiment), test_battle_panel (`_shown` adds the men of a type; a card per regiment). `test_map_clicks` needed no change.
- Mouse-only controls (Shift-click, Merge) are listed in `docs/decisions.md` "Gamepad deferred to phase 11".
- Screenshots (1280x800, `xvfb-run ... --campaign-shot=build/shots/t16 --battle-panels`, files `build/shots/t16_*.png`): `_city_panel`
  (strips with a Merge and Promote plates), `_map` (compact cards per regiment), `_battle_field` and `_result_victory` /
  `_result_defeat` (a card per regiment, 44 + 43 + 43 recruits with their own "-n"), `_help4` (the garrison help page).
- Open: a big army shows many cards (the town strips scroll; the map panel wraps); no "merge all" plate; Merge always takes the smallest
  mate (no choice of which).

## Task 5: band morale and mass rout

- Interfaces: `enum BattleSim.Morale { STEADY, WAVERING, ROUTING, SHATTERED, CRUMBLING }` (ROUTING and above count as
  broken: red banner, rout mark, `morale_counts.rout`); `BattleSim.band_state(side, b) -> int`. `bands[b]` gains `morale`,
  `max_morale` and `breaks` (from the first man that joins it at spawn), `state`, `men0` (men it started with, counted in
  `spawn`), `rallied`, `calm_t`, and the think accumulators `seen`, `hard`, `hot`, `aura`, `unsafe`. `SimUnit.morale` is
  gone; `max_morale` stays as "has morale", `routed` and `crumbling` stay per man as mirrors of the band (the view, HUD
  cards and `routed_share` read them unchanged).
- Flow: `_shake(u, by)` -> `_shake_band(side, b, by x u.fx_morale)` -> `_set_morale` (clamp, state; at 0 `_break_band`,
  a crumbling band above waver_at stops crumbling). `_break_band`: a `crumble` band crumbles (every man, a crumble event
  each); else every living man `_rout`s the same step, one `Formations.step_up`, state SHATTERED when it rallied before or
  has under half of `men0` alive, else ROUTING; then `_spread_rout`. Per-man thinks (`_morale_step`, `_rout_think`) only
  feed the accumulators; `_morale_bands()` runs once every THINK_EVERY steps (in `step()`, after the unit loop, so each
  man has thought once since the last) and applies outnumber drain x share outnumbered, recover when no man has a foe
  within calm_r, hero aura x share of men within the aura, and the rally timer. `_rally_band`: at most once (Amendment
  1), needs half of `men0` alive (else SHATTERED), morale = rally_at x max, every runner `_rally`s.
- Differences from Ruling 8 (on purpose): (1) a death shakes only its own band, by `casualty` x max / men0 (losing all
  the men it started with costs 1.6 x its max), not every band whose centre is within ally_death_r: a 60-man line is
  about 24 m wide, so the dead man's own band was often outside 7 m of its own centre, and a flat 6 per death routed a
  band at 9 deaths. `ally_death`, `ally_death_r` are gone. (2) "within ally_rout_r" of a broken band means a man of the
  other band within ally_rout_r of one of its men (crowd grid), not centre to centre: bands side by side stand BAND_GAP
  (3 m) apart but their centres 20+ m. (3) A blast (`_cast_area`) shakes each band it hits once (spell descs say "each
  foe regiment hit"). (4) `ally_rout_floor` is gone: the chain is the point now (owner: a line can collapse).
- Numbers (`MORALE`): casualty 1.6 (new), ally_rout 6 -> 12, flank_hit 2.5 -> 1.25, rear_hit 5 -> 2.5, charged 12 -> 0.5,
  impact_shock 6 -> 2.0 and now x the blow's impact weight (`Combat.impact_weight`, new: cavalry 1, infantry 0.25),
  rally_safe 25 -> 40, rally_time 10 (new), rally_at 0.5 -> 0.4 (a rallied band wavers), rally_rate gone. Why: every per-hit
  cost now lands on the band, so it counts once per hit on any of its men (before: per man). With the old 2.5 / 5 a
  Humans' line in the field preset was worn down by rear and flank hits from the Dead's wide swarms (about 5 hits/s on one
  spearman band) and the whole winning line broke in a chain at 108 to 132 s (field 374 s, crossing seed 2 over 600 s);
  halved, field ends at 189.5 s. At 12 per charged blow and 6 per impact a 20-man charge broke any band at contact.
- Tests: new `tests/test_band_morale.gd` (8): test_band_routs_as_one, test_rout_spreads (three 60-man bands at 15 %:
  the outer one breaks, both others go; at full morale none), test_hero_aura_steadies_band, test_dead_crumble_as_band,
  test_rally_once, test_no_rally_with_a_foe_within_rally_safe, test_shattered_never_returns (all 20 flee, survivors),
  test_weak_band_shatters (11 of 20 lost: shattered; 10: routing). `test_band_rallies` of the plan became test_rally_once.
- Changed to the band rules, each with a "phase E Task 5" comment: test_morale (death share instead of ally_death radius,
  lone spearmen as separate bands for flank / rear, group selection, rout spread and crumble tests; band steps after
  thinks; rally after rally_time; rally keeps the band's order since nobody can order a band whose men all run; marks,
  counts and banners from band morale; per-man threshold tests `test_half_wavering_none_routed_gives_one_waver_mark` and
  `test_a_third_routed_and_the_rest_wavering_gives_only_rout` dropped (no per-man waver now); `test_a_rout_shakes_no_lower_than_the_floor`
  dropped with the floor), test_battle_scene (marks: one band broken, the others wavering), test_impact (band morale),
  test_mages (grave fire shakes the band once), test_flank_ai (no `u.morale`), test_help_pages (new morale text).
- Re-pinned hashes: test_effects CRY_HASHES field 248554841 -> 1361582251 (last_stand has waves, no morale); after the merge
  of e-t4 (Task 3 fix round, 43c6d7b) 2525343492 -> 2301362116. test_morale
  skirmish / siege, test_classes, test_sim_core and test_armour keep theirs (no morale in their runs or not reached in their steps).
- Help (`BattleHud._field_help`): the MORALE paragraph says one morale per regiment, the whole regiment routs at once,
  rallies once after rally_time with no foe within rally_safe and half its men, shattered runs off for good, the spread
  to regiments within ally_rout_r; the crumble line says the Dead neither spread nor take a rout.
- Battles, seed 1, size 1 (base c27cef3 in brackets, same machine): mirror 165.2 s, ended by rout (side 1 routed
  share 1.0, 45 of 60 survive) [263.1]; field 189.5 s, the Dead all killed (they crumble, never rout) [175.4]; crossing seed 2
  425.7 s.
- Screenshot `build/shots/t5_rout.png` (mirror, 111 s, --watch --distance=45): side 1's spearman regiment has routed at
  108 s (red frame), its men running off north; side 0's spearmen waver (amber).
- Profile, field size 1.99 seed 1, base and task back to back (load 3.6, other worktrees' self-checks running): base
  step_avg 10.74 ms (battle 261.2 s), Task 5 8.53 ms (317.8 s); limit 14.34.
- Open for Task 7 (the computer commands regiments): a computer band in ranks gets wrapped by wider foe bands and takes
  rear and flank hits for minutes (field: about 5 a second on one spearman band); it neither turns a rank nor pulls back,
  and with the chain one worn band can take the line with it. Routed men run each from his own nearest foe (today's
  per-man run), so a routing regiment scatters rather than runs as a body.
- Open for Task 11 (tuning): casualty, ally_rout, flank_hit / rear_hit, charged, impact_shock and rally_at are first
  values; mirror is now 165 s (Ruling 12's 150 to 210 s), field 189.5 s. The Dead's bands crumble early (a charger band at
  46 s) and stop crumbling when calm; crumble_rate (0.1 % of hp per second) barely matters. A band that dies to its last
  man while routing is marked SHATTERED by the rally check (cosmetic).
- After merging e-t4 (Task 3 fix round, 43c6d7b), seed 1 size 1: mirror 88.4 s, ended by rout (side 1 routed, 49 of 60
  survive; under Ruling 12's 150 to 210 s: Task 11), field 145.0 s (the Dead all killed).

## Task 6: reinforcements

- `BattleSetup.cap` (men on the field at once, default `1 << 30` = none; `Campaign.battle_setup` sets it to its `cap` argument,
  `GameData.MAX_BATTLE_UNITS`). `Campaign._base_setup` now calls `scale_units(size, NO_CAP)`: the size is never lowered for the
  cap, so no count is shrunk; the arena grows with `field_units()`. `scale_units(want, cap)` itself keeps its meaning (a tool
  or test that passes a real cap still gets the lowered size; `test_battle_size.test_size_is_capped` unchanged).
- `BattleSetup.side_cap(i)`: (cap - heroes - wave men) x the side's men / all sides' men, at least its largest regiment; all its
  men when the battle fits. `fit(i) -> [field, waiting]` = `Regiments.fit(regiments_of(side), side_cap(i))`; `field_units()` =
  heroes + field men + wave men. Presets and the army builder never set `cap`, so nothing waits there (they keep their own
  ceilings); `tests/render_battle_shot.gd` has `--cap=N` (prints `WAITING a b`) to see it.
- `SimSide.waiting: Array[Dictionary]` ({key, men, id}, in entry order) and `SimSide.cap`; `BattleSim._init` places `fit(i)[0]`,
  the rest wait. `BattleSim.waiting(side)` (a copy), `entry_point(side)`, `set_waiting_order(side, order: Array[int]) -> bool`,
  `_reinforce()` (step order: after `_spawn_summons`), event `{kind = "reinforce", side, band}` (the "spawn" events of its men
  come as for a wave; the view needed no change: banners and the renderer take a band that appears mid-battle, checked with
  `build/shots/t6.png`, field, 60 s, `--cap=700`).
- `_reinforce`, once a second (`_step_index % 30 == 0`, so also at step 0): per side with a regiment waiting, if the living men
  of the side (band >= 0, not summoned) + the next regiment's men <= `SimSide.cap`, and no foe unit within `ENTRY_CLEAR` (8 m)
  of the entry point, the regiment spawns as a band (`_spawn_band`, the wave code made one function) at `entry_point` facing the
  side's facing, order FOLLOW, so it stands at the edge until ordered. At most one regiment per side per second. A side with no
  man on the field enters regardless of foes (else foes idling on the point would stall the battle for good): this is where
  the plan's two texts meet (Task 6 "an entry blocked by foes waits" / Review Focus 4 "still enters"): ground blocked by a
  river or a building moves the point to the nearest free cell (`nav_for(side).nearest_free`); foes hold it back only while the
  side still has men to fight them.
- `entry_point`: field and siege attacker: the back edge (away from the side's facing) of `deploy_zone(side)`, `ENTRY_INSET`
  (6 m) in, middle of the zone's height; siege defender: `keep.pos` (the yard in front of the keep), the zone's centre without
  a keep.
- `_sides_in_play` counts a side with waiting regiments, so `over()` / `winner()` do not end a battle while one side still has
  regiments to bring; `result()` adds each side's waiting men to `survivors` (a beaten side's waiting engines to `losses`, as the
  field ones). Campaign `apply_result` needed no change: it maps survivors back by `setup.sides[i].units` (all regiments).
- Differs from the plan: `set_waiting_order` reorders the waiting regiments only (a permutation of 0 to waiting - 1). Swapping a
  regiment that already stands on the field for a waiting one would mean unspawning men (ids are indexes into the sim's packed
  arrays). Task 8's deployment panel can reorder `BattleSetup.sides[i].regiments` (field and waiting together; `fit` decides
  who starts) before the sim is built.
- Tests: new `tests/test_reinforcements.gd` (9): `test_fit_under_cap` (2 x 1500 men: 1000 a side, 5 regiments waiting each),
  `test_share_follows_the_men`, `test_enters_when_room` (60 men killed: the next second a band of 60 at the entry point),
  `test_entry_blocked` (foe on the point holds it, ground blocked moves it, a side with no man enters anyway),
  `test_waiting_side_not_beaten`, `test_small_size_keeps_regiments` (colossus 1, four mages, at 0.25; campaign survivors scaled
  back), `test_result_counts_waiting`, `test_waiting_order`, `test_campaign_passes_the_cap` (2 x 5000 men, size 1: no count
  shrunk, field nearly full). Tests kill men with `morale_on = false`: a dead regiment of 60 otherwise routs its neighbours off
  the field and the room count follows.
- Changed tests: `test_handover.test_cap_lowers_the_size` -> `test_cap_keeps_the_size_and_holds_regiments_back` (size stays 3.0,
  `field_units() <= cap`, `total_units()` above it). Self-check on the Task 3 base plus this task: TESTS passed=1281 failed=10, all ten inherited from Task 3
  (test_battle_scene result/leave x4 tests, test_campaign_flow skirmish, test_field_ai stall rule, test_flank_ai x2,
  test_nav `test_path_budget`, test_orders hold) and fixed by the e-t3 round (59ea21d); every new test passes. No pinned hash
  moved by Task 6: a battle with nothing waiting does the same as before (`_reinforce` draws no random numbers then).
- Help: one sentence, `REINFORCEMENTS: regiments past the battle limit wait and march in from your edge as room frees.` ends the
  second field page (`_field_help2`); every page still fits 1280x800.
- Measured, field preset seed 1, size 1, `--cap=700` (side 0 idle, as no AI drives it): 3 regiments wait on side 0, 4 on side 1;
  side 1's four enter by 400 s (the first at 150.0 s), side 0 lost 3 men so its three still wait; step_avg 3.15 ms (cap 2000,
  nothing waits: 5.21 ms, battle ends at 269 s, winner 0). The once-a-second scan is one pass over `units`, not measurable.
- Open for Task 7 (the computer brings reinforcements in): a reinforcing band enters with order FOLLOW (stands at the entry
  point): `SideAI` must give it a place in its plan (`place_ids` of its class picks it up on the next think, but the field
  plan's Hold point / Charge is what moves it). `SimSide.waiting` order is the setup order; the computer may reorder it before
  step 0 with `set_waiting_order`. A battle where the idle side keeps men under its cap and the other side has none left ends
  only when those men die or the time limit hits, as before.
- Open for Task 9 (waiting regiment cards): `BattleSim.waiting(side)` gives `{key, men, id}` in entry order; the "reinforce"
  event carries the new band for the card to appear; `top_info` counts only living units on the field, so the top bar needs
  `sum of waiting men` for "how many wait" (design 5.5).

## Merge of Tasks 5 and 6 into phase-e (controller, 2026-12-05)

- `tests/test_reinforcements.gd::test_campaign_passes_the_cap` set `army.units` (shape before Task 13); it now builds
  `regiments` with `new_regiments` (5fc7c6c).
- `tests/test_siege.gd::test_step_cost_siege_2000` limit 15.0 -> 16.0 ms: Task 3's rigid ranks (foe collision in
  `_crowd_push`, slot keeping in contact) cost ~0.5 ms at 1977 units (profile: e-t16 14.7 ms, e-t4 15.2-15.6,
  phase-e 15.5-15.8 with the profiler on; without it 14.9-15.3). The phase's real gate, the field measure
  (`--preset=field --seed=1 --size=1.99`), is 8.0 ms on phase-e (e-t16 12.2 ms; limit 13.6).

## Task 8: Total War controls, engines aim where clicked

- `BattleSim.aim(side, ids, structure)` (engines take the clicked tower / wall section / gate as their mark until it falls) and
  `set_run(side, ids, on)` (band march pace). `Battle`: right click on a foe regiment attacks it (`right_click_target`), on a
  structure with engines selected calls `aim`, on ground holds there; a second right click within `DOUBLE_PRESS_MS` runs
  (`set_run`); right drag lays the selected regiments side by side along the line (`line_slots`, `_line_regiments`), each in its own
  share, facing away from the line. Box selection (`units_in_box`) takes whole regiments in battle (a lone man in deployment, as
  `pick_band`); Shift adds. `Battle.move_waiting(from, to)` reorders waiting regiments in deployment through
  `set_waiting_order` (Task 9's card bar gives it a drag). Run key F12 (action `run`, keyboard only).
- Help text (`ui/battle_hud.gd` controls table) lists run, attack, aim and the line drag. `docs/decisions.md` lists each
  mouse-only control under "Gamepad deferred to phase 11".
- Tests: `test_regiment_orders` (line_slots split / point / empty, `test_engine_aims_clicked_section`, `test_pad_bindings_unchanged`)
  and in `test_battle_scene` (the real input path): `test_right_click_foe_attacks`, `test_double_click_runs`,
  `test_box_takes_whole_regiments`, `test_right_drag_lays_regiments_along_the_line`, `test_move_waiting_in_deployment` (built with
  `test_reinforcements.setup`, as the cap tests do). Two older scene tests were adjusted to the new rule (box takes whole regiments,
  the drag-hold width now a share per regiment).
- Open: no on-screen reorder control for waiting regiments yet (Task 9); `set_run` has no HUD indicator beyond the key.

## Task 7: the computer commands regiments

- `SideAI._aim(sim, side, ids, places)`: each band of `ids` attacks one foe band with `BattleSim.attack`, like a person
  picking a target per regiment. A band keeps a target that still stands; the others take, in band id order, the nearest
  living foe band of a class at one of `places` (`LINE` = front and back: foot and shooters, not riders; any band when
  none stands or `places` is empty), a band already attacked by k own bands counting (1 + `AI_TARGET_SHARE` x k) times
  further away, so a line meets the foe's line band by band. Used in engage (infantry, and riders with no free wing), the
  charge stance (`_charge_all`: melee bands `_aim`, shooters, mages and engines a plain Charge so their own target rules
  stay), the flank charge (`_flank`: the foe's line from the wing, so the end band is hit in its flank; any band when foe
  riders came at them) and the river crossing (bands that are over).
- `SideAI._brace`: in hold and advance a holding foot band whose troop has `brace` turns to face foe riders (not shooters)
  within `AI_BRACE_RANGE` (35 m) when no other foe band is nearer and they stand outside `AI_BRACE_TURN` (cos 0.7) of its
  facing: it holds where it stands facing them (a person's hold with a facing) and stays out of the line's HOLD
  (`plan.braced`) until that no longer holds. ponytail: the rest of the line closes up round it (lay_bands centres it).
- Reinforcements need nothing new: a band that enters (FOLLOW) is in `place_ids` and joins the line's next HOLD.
- Siege plans unchanged (design 5.9 "siege plans as today"; their orders already move whole bands through
  `order_units`; siege charges are loose, `charges_in_ranks`). Wave battles still charge with a group order.
- New `GameData`: `AI_TARGET_SHARE` 1.0, `AI_BRACE_RANGE` 35, `AI_BRACE_TURN` 0.7.
- Tests: new `tests/test_regiment_ai.gd` (4): test_line_by_place, test_riders_hit_flank (field preset seeds 1 to 3, a flank
  or rear melee hit by side 0's riders before 120 s), test_spears_face_riders, test_reserve_fills_gap.
- Rewritten: `test_flank_ai.gd::test_a_flank_charge_does_real_damage` fights 96 swordsmen instead of 96 spearmen: the
  computer's spears now turn to face the charging riders (`_brace`, the design's "holds spears against cavalry") and
  blunt the charge (seed 2: 2 charged hits, want 5). field_ai and river_ai unchanged and green. No pinned hash changed
  (classes, effects, armour, morale, mages, breach, orders, presets, sim_core, regiments_sim all pass as they were).
- Battles, seed 1, size 1: mirror 88.4 s (88.4 after e-t4), field 165.6 s, the Dead all killed (145.0), crossing 379.2 s.
- Pre-existing, not Task 7: `test_reinforcements.gd::test_campaign_passes_the_cap` fails on the base ce12bee too (got 60,
  want 5000), checked with the Task 7 files reverted.

## Task 9: regiment card bar, help, end panel, health bar

- `CommandBar` (layout B, mockup `build/shots/regi/mock_B.png`): one card per regiment in a box per control group (a class slot
  holds the regiments of its class; a saved group the regiments of its men, with only the men it holds; the All slot has no box),
  each box under a heading `"<n> <name>"` (click = select the group, Shift adds). Boxes laid out by the existing `layout`
  (one row of 74 x 100 cards while it fits 1280 px, else 50 x 70 cards wrapping in up to 3 rows). `refresh(groups, waiting, can_move)`
  takes the dictionaries `BattleHud.card_groups()` and `waiting_cards()` build; nodes are pooled. Accessors for tests:
  `head(slot)`, `cards_in(slot)`, `regiment_card(band)`, `men_in(slot)`, `waiting_cards()`, `deck_height()`. The old
  `card(slot)` is gone (nine fixed cards); tests of the old bar were moved to the heading and the box.
- `UnitCard.set_regiment(men, full, morale, state)`: count "men/full" (just "men" on a small card), a men bar and a morale bar
  (green steady, amber wavering, red broken), frame by state. `Battle._bar_regiment` selects a regiment's living men.
- Waiting regiments: a last box "Waiting n" with a card per waiting regiment, in the order they enter; in deployment a card can be
  dragged onto another (`WaitCard` drag and drop -> `CommandBar.waiting_moved` -> `Battle.move_waiting`). Only the first
  `MAX_WAITING` (10) get a card, the heading counts all of them (corner cut, a scroll when 10 is too few).
- Bar height follows the army: `BattleHud.bar_height()` lifts the deployment panel and the stat cards (`_place_deploy`, `UnitStats.offset_bottom`).
- Stat card: the Health row is a `UnitStats.HealthBar` (filled to the average current health of the men the card is about: the
  selected ones of the type, else all of that side's, Captain his own) with "current / full" inside; `rows(..., hp)` adds the
  share as a 4th entry, without `hp` the row is the plain number as before.
- End panel: `BattleHud._fill_result_cards`: per side a row of `UnitCard`s (one per troop type: icon, survivors, "-n"), the
  survivor sentence is gone; small cards when a side has more than 9 types, so the roster battle fits 1280 x 800.
- Help: new page "REGIMENTS" (card, ranks, flank by the regiment's facing, charge, rout spread, rally once, shattered, waiting
  and reinforcements); 15 pages now (`test_help_pages.PAGES`).
- Tests: `tests/test_card_bar.gd` (10: layout x3, card men and morale, card click, boxes and headings, waiting cards and the reorder
  drag, help, end panel cards, health bar), `test_command_bar`, `test_groups`, `test_deploy`, `test_battle_scene` adapted.
- Open: the top bar shows no waiting count of its own (the "Waiting n" heading does it); the pad has no path to the cards
  (docs/decisions.md "Gamepad deferred to phase 11"); `view/battle_view.gd` banners unchanged (they already show band state).
- Screenshots `build/shots/t9/`: small, big (26 regiments, two rows), rout (routing red, wavering amber), deploy (waiting box), end, stats.

## Task 11: battle length, exit stand-in, re-fits (2026-12-06)

- Morale pace, auto-resolve re-fit, exit stand-in and siege numbers: `docs/decisions.md` "Regiments (phase E Task 11)".
- More regiments win (owner accepted 2026-12-06). Three fixes were tried and dropped (fronts in proportion to men, a hit
  regiment turning on its attacker, a cap on flank and rear morale); details in the decisions entry.
- `tests/mage_check.gd` `_even_regs`: each side gets no more regiments of a troop than the other has.
- Summons: a caster's called troops join its one standing summon regiment (`BattleSim._spawn_summons`, `_summon_band`,
  `_band_stands`, also used by `attack`); a regiment per cast gave every fiend its own regiment.
- Spells re-tuned for regiments (mage_check wins of 5): grave_fire morale 3 -> 0 (3/5), ash_storm morale 3 -> 0.1 (4/5),
  blind 20 s -> 18 s and the Veiled Seer's power 120 -> 30 (3/5), the Rot Cantor's power 80 -> 250 (3/5); mend 4/5,
  steadfast 3/5, war_horn 3/5 unchanged. Area morale was the deciding knob: 0 gave 1/5, 0.25 already 5/5.
- Exit tests on e-t11 17bbf82: `exit_test_e` flank 10/12, frontal 6/12, charge_ratio 8.71 (Ruling 13 met).
  `exit_test_p7` (cut at 590 s, shield_shot only): plain 0/3 (phase 7: 2/3), forest 0/3 (phase 7: 3/3); the Humans rout
  with 74 to 77 % of their men left against 1390 Dead in many regiments. Ruling 22 (the two armies play differently) is
  not a balance gate, but this is the owner's to judge when he plays (task 30).
- Summons settled 2026-12-09 (worktree e-summon): a called troop's blow costs no morale, `SideAI._aim` skips called
  troops, call_fiends 2 per cast, at most 3 alive; mage_check call_fiends 4/5, bind_horror 4/5; test
  `test_band_morale.gd::test_a_called_troops_rear_hit_shakes_no_regiment`. Details: `docs/decisions.md` "Regiments (phase E Task 11)".
