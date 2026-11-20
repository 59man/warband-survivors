# Phase 4 notes: what differs from the plan, per task

## Task 0: baseline

Numbers in the ledger (`.superpowers/sdd/phase-4-notes-and-city/`): field `step_avg` 10.25 ms at size 1.99; siege with
ladders 0 and 2 the same as phase C; scripted campaign seeds 1 to 3 end at turn 81 with no winner.

## Task 1: map clicks and the build confirm

- Left click on a place or pin never marches: `MapScreen._node_input` swallows the button's own press (so `pressed`
  and `_activate` only come from A / Enter) and selects the army on that place or clears the selection. A left click
  on empty map (`MapScreen._gui_input`) clears it. Right click marches (it did before); new guards: no march while a
  pin still glides (`_glide`), and the pointer over a place moves the cursor there while an army is selected, so the
  path shows.
- `ui/confirm_dialog.gd` (`ConfirmDialog`) is the one dialog; `MapScreen.ask` delegates to it (`confirm_open`,
  `_yes`, `_no` are kept for the scene and tests). The town asks "Build <name> level <n>?" with "<cost> gold,
  <turns>." and Build / Cancel (Cancel focused, Esc closes the dialog before the town).
- A building that cannot be started still says why under the effect text and opens no dialog.

## Task 2: raise an army

- `Campaign.raise_army(city)` / `can_raise_army(city)` / `army_limit(faction)` as planned. The limit counts every
  army of the faction (the Captain's army too, also armies standing in their own cities), so the Humans start with room
  for one raised army; reasons: "Not available here", "Needs barracks level 1", "At most N armies (1 + cities held)",
  "Not enough gold". A besieged city with barracks may raise; the empty army goes at its turn end like any other.
- The leader is the first name of `CampaignData.CAPTAIN_NAMES[faction key]` no living army of that faction carries
  (all taken: by army id). `Campaign.army_name(id)`: leader, else the hero's name, else "<faction> army"; the map's
  Army section and the town's army picker use it.
- End-of-turn disband is in `Campaign.end_turn` (the current faction's armies with no troops, no hero and no hero
  coming back), so the computer's turn (advance calls end_turn after `CampaignAI.take_turn`) gets it too.
- Saves: `SAVE_VERSION` 4 and new `SAVE_OLDEST` 3. `SaveGame` now loads any version from `SAVE_OLDEST` to
  `SAVE_VERSION` (before, only the current one); `CampaignState.from_dict` gives armies `leader = ""`. Version 2 and
  older are still refused. `test_city_damage.gd` writes `SAVE_OLDEST - 1` for its refused file now.
- The computer: `CampaignAI._sortie` raises its sortie with `raise_army` in the biggest garrison that may raise (same
  schedule, odds and keep_home share as before) and moves the troops in with `transfer`. On a turn a sortie is due
  (`_sortie_due`: schedule, no army in the field, under the limit) `build` and `recruit` keep `CAPTAIN_COST` back. The
  idle heroless army at home still empties into the garrison (`_garrison_if_home`), so the next sortie pays again.
  Raising a second army at once is Task 14.
- The scripted bot raises an army on its march turns in a city with at least 2 x `HOME_GUARD` (200) men, fills it with
  the garrison above 200 men after hiring, and marches every army. A first try (all but keep_home of the garrison into
  it) lost Harrowgate on turn 18 in all three seeds.
- Pins: one army as before; two side by side above the place (fix wave); 3 to `MapScreen.RING_MAX` (6) on a ring (`RING` half-axes 112 x 94 px) round the castle or
  stop, shifted together onto the map at its edge; more share the one-army spot with a count badge, and a click on that
  pin steps through the own armies under it (`_select`). `pin_rect(id)` and `stack_count(id)` for tests.
- Town panel: "Raise an army 200 g" plate and an OptionButton picker (two or more own armies here) in the Army heading
  row; the picked army is what the strip shows and what cards move troops to and from.

Scripted campaign (`tests/scripted_campaign.gd`, new `CAMPAIGN_ARMIES` line: all armies a faction had / most at once):

| seed | before | after |
|------|--------|-------|
| 1 | turn 81, no winner; Dead 5 armies, 1 at once; Humans 1/1 | turn 64, Humans win; Dead 3 armies, 1 at once; Humans 2/2 |
| 2 | turn 81, no winner; Dead 5/1; Humans 3/1 | turn 64, Humans win; Dead 3/1; Humans 2/2 |
| 3 | turn 81, no winner; Dead 4/1; Humans 3/1 | turn 64, Humans win; Dead 3/1; Humans 2/2 |
- Review fixes: `Campaign.can_march(id)`: an army with no troops and no hero does not move (`move_army` returns
  without moving, the map says why), so a raised army cannot take an empty city before troops move in. On a crowded
  place (more than `RING_MAX` armies) each faction's armies share their own pin, laid out like single pins, the badge
  counts that faction's; a shared pin shows the selected army under it, else its first. The computer keeps the
  captain's price back only when a city of it could raise (`_sortie_due`: barracks, limit; gold aside). The picker's
  popup list has the 20 px font too.

## Task 3: bows 50-90 m

- Numbers as Ruling 5: hunter 50 m (`attack_time` 1.1 -> 2.2), Hexer 60 m (1.5 -> 3.0), archer 75 m (1.0 -> 2.0), tower
  45 -> 80 m. `min_reach` stays 4 m. The field deployment strips were already far enough apart: new test
  `test_field_starts_out_of_bow_range` checks every battle size, so `GameData` deployment zones did not move.
- `GameData.AI_CLASS_DPS.rng` 10 -> 20: a bow fires half as fast, so its damage per second halves; doubling the
  weight keeps the computer's field odds as Tasks 7 to 9 of phase 3 tuned them.
- Auto-resolve re-fit on the 12 shards fought with the new bows (`build/auto_fought_*.json`): sieges
  `AUTO_CLASS_DPS.rng` 6 -> 48, `AUTO_WALL_WEIGHT` 1.5 -> 0.15, `AUTO_TOWER_WEIGHT` 25 -> 17, `AUTO_GATE_WEIGHT`
  0.25 -> 0.1; field `AUTO_FIELD_CLASS_DPS.rng` 6 -> 12, `AUTO_FIELD_LOSS` 1.0 -> 0.8, `AUTO_ROUT_KEEP` 0.25 -> 0.15
  (`tests/auto_resolve_fit.gd` for the field, a 4 x 4 x 3 x 4 grid for the siege knobs). Archers on the ground now
  outshoot the defenders on a level 1 wall in the fought sieges (135 Humans take a Dead town of 600), so the walls
  count far less than before.

  | | baseline (Task 0) | new bows, old weights | re-fit |
  |---|---|---|---|
  | AUTO | 22/24, 0.177 | 20/24, 0.242 | 24/24, 0.143 |
  | AUTO_HOLDOUT | 29/32, 0.186 | 27/32, 0.133 | 27/32, 0.092 |
  | AUTO_SIEGE | 21/24, 0.160 | 20/24, 0.340 | 23/24, 0.179 |
  | AUTO_LOSER | | 0.136 | 0.112 |

  Target missed: AUTO_SIEGE loss_err 0.179 against 0.15. The fought defenders who hold now lose 15 to 65 % of
  their men to the long bows, while the calculated holder loses almost none; the siege knobs cannot both keep the
  winner right and give the holder those losses (best of 192 combinations).
- Tests changed on purpose: state hashes (`test_morale`, `test_sim_core`), the flank-charge duel (foe 104 -> 96:
  the archers lost more in the scrum), the river holder's line may thin after 20 s (the Hexers shoot across the river),
  the siege march test measures from 0.8 x the archer's reach, the siege stalemate test uses a spearman (an archer's
  arc now clears the wall), and the computer besieger waits against a garrison half as big again (the start army now
  beats the start garrison of Duskhallow: odds 2.0).
- `siege_balance.gd` (ladders 0 and 2): walls_hold 5/5, no_walls 0/5, assault 0/5 with the gate down at 28.6 s;
  gate_time still missed (as since phase 3). walls_hold now runs to the time limit (144 s, was 80 s): the
  attackers stand and shoot instead of battering.
- Profile, field at size 1.99 seed 1, base and Task 3 run in turn on an idle machine: `step_avg` 10.39 / 10.41 -> 11.45 / 11.28 ms
  (+9.3 %, under the 10 % cap; longer reach, more foes in each search; `think`
  7.6 ms), `step_max` 63.6 -> 66.1. Scripted campaign seed 1 as after Task 2 (turn 64, Humans win).
- Shot: `build/shots/p4t3/field_ranges.png` (Space held: the archers' ring, the foe's ring at the top).

## Task 4: the Captain on the stairs

- `GameData.STAIR_GROUPS = ["rng", "inf", "hero"]` and `STAIR_ENTER = 0.5`; wall orders (`BattleSim.wall_order`) read
  `STAIR_GROUPS`, `WALL_GROUPS` stays the deployment posts'. The Captain is in no band, so `order_units` still leaves
  him out; `wall_order` handles him by hand: he is taken up when his id is in `ids`, he is on the ground, and a place
  is free (he takes the place after the troops'), he gets `up_to` and the existing `_think` walks him to the nearest
  clear door and up. One already on the wall is left alone (the person walks him).
- Differs from the plan: the plan says "a wall order with the Captain selected", but the Captain is never in the
  selection (box, click and groups all skip him). `Battle._wall_ids()` adds him to the wall order in captain mode, so
  the same right click takes up the troops and the Captain; in command mode he stays below.
- Captain mode: `BattleSim._enter_door`, every step for a person's Captain not on a ladder or on the stairs: within
  `STAIR_R` of a door's spot (ground) or its top (wall-top) with no foe on the door (`_door_free`), `door_wait` counts
  up; at `STAIR_ENTER` the stairs start (`STAIR_TIME`). A foe on the door resets the count. After a ride the count is
  -1 until he leaves the spot, else he would ride back at once (he comes out standing in the spot).
- On the wall-top the person walks him with `hero_move` (`_walk_wall`, mode HERO) and he hits what is in reach; the
  Captain's reach (6.5 m) counts as ranged, so `_update_up` sends him to `_walk_wall` by his mode, not by `ranged`.
  He keeps `band == -1` up there, so `_wants_wall` is false for him and `_stair_end` lands him on the ground at the
  door's spot after a ride down. The wall-top strip is 8 m (x 172.65 to 179.35), the top spot in the middle, so a
  Captain who hugs the wall's edge is 3.35 m off it and passes the door.
- A computer side's Captain never takes the stairs: only a person's one is steered, and the computer gives no wall
  orders to the hero.
- No new control: the wall order is the existing right click (and the pad's Hold, same path), the doors use the
  existing walk. Nothing new for the "Gamepad deferred to phase 11" list.
- Help: the siege stairs page (`_siege_help2`) has a line for it.
- Tests (`tests/test_stairs.gd`): `test_stair_groups`, `test_captain_wall_order` (up in `STAIR_TIME`, at the door's
  top, in no band), `test_captain_wall_order_does_not_move_him_on_the_wall`, `test_captain_mode_climbs_and_descends`
  (enter, `STAIR_ENTER`, `STAIR_TIME`, up and down, no ride back at the top), `test_foe_at_the_door_stops_the_captain`.
  Red first: all but the two trivial ones failed before the sim change.
- Profile, field at size 1.99 seed 1: `step_avg` 11.66 ms (Task 3: 11.37, +2.6 %), `think` 7.59 ms. Selfcheck exit 0, `TESTS
  passed=840 failed=0`, scripted campaign seed 1 unchanged (turn 64, Humans win).
- Shot: `build/shots/p4t4/captain_wall.png` (`render_battle_shot.gd --preset=siege --captain-wall --seconds=4.5
  --distance=20 --yaw=0.4`, new flag: a person's Captain on the defender's side takes a wall order up the nearest
  door). He stands on the wall-top at the door's top, 3 s after the order. Left up there he dies in a few seconds: the
  attackers' bows reach the wall, as for any wall unit.
