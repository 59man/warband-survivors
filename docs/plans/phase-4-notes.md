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
