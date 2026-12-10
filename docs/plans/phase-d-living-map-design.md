# Phase D Part 1: the living map (design, 2026-12-10)

Status: **draft for the owner's approval** (builder check done 2026-12-10, its gaps settled below). Owner's decisions are marked "owner"; everything else is Claude's call and
says so, for the owner to correct. Brainstorm notes with his own words: `docs/plans/living-map-brainstorm.md`.

## Why (owner)

The campaign map is "lifeless": moving 2 road steps a turn is dull and there is nothing between the towns. He wants a
map "like Heroes of Might and Magic 3 ... or like a Total War campaign map": armies walk across the land, the land is
coloured and varied and different each campaign, towns about 2 turns apart, fewer neutral towns.

## Split (Claude's call, owner did not object 2026-12-10)

- **Part 1 (this document):** the new map, its look, free movement, fog of war, the computer factions on it.
- **Part 2 (own design later):** neutral armies guarding places, loot, the hero levelling up and wearing equipment
  (Heroes 3 artifacts), maybe things to pick up on the map. Part 1 leaves room for them (map objects on cells) and
  builds none of them.

## Goals

1. **A 3D landscape (owner: look A, Total War style).** The map is seen from above at a tilt with the battle camera's
   controls. Hills (real height), plain, forest (trees), marsh, rivers with bridges and fords, roads. Towns stand on it
   as models from the city kit; armies stand on it as one unit model of their leader's faction with a banner in the
   faction's colour. The UI around it (iron top bar, side panel with headings and unit cards, Assault / Sally out,
   Marching on you panel, End turn) stays as it is today.
2. **Free movement on a cost grid (owner: approach 1).** The land is a grid of square cells; each cell has a ground kind
   with a move cost. An army has movement points per turn; a path costs the sum of its cells. Click a place: the army
   marches there along the cheapest path; the part it reaches this turn is drawn green, the rest red, with a mark where
   each turn ends. An order longer than one turn goes on by itself in the next turns (today's `target` does this on the
   road net). Rivers are crossed only at bridges and fords.
3. **Full fog of war (owner: "full fog like Total War").** Three states per cell for each faction: never seen (dark),
   seen before (land drawn greyed; towns as last seen), in sight now (full colour, armies visible). Armies and towns see
   a radius around them. Foe armies outside sight are not drawn, not clickable and not in the panels. The computer
   factions play under the same rule for armies (see "Computer factions").
4. **Different each campaign.** Generated from the campaign seed and the map size (small, medium, large as today), on
   the new campaign screen as today (its ink preview shows the new map's towns, rivers and roads).
5. **Towns about 2 turns apart; fewer neutral towns (owner).** Neighbouring towns are about 2 turns' march apart on road
   or plain; maps carry fewer neutral towns than today. Exact numbers: tuned by the builder against these targets.
6. **The battle is fought where the armies meet.** A field battle's ground comes from the cells around the spot (forest
   there: a battle in forest; a river between the armies: a river battle with the crossing that is there).

## How it works (Claude's calls)

- **Grid.** Cells of a fixed size in map units (about 10, the builder picks), so a small or medium map (1000 x 600) is
  about 100 x 60 cells and a large one (1400 x 840) about 140 x 84. Each cell: ground kind, height, river / bridge /
  ford / road flags, town. The grid is built by `campaign/map_gen.gd` from the seed and is never saved (same seed, same
  grid); saves keep the seed, size and what changes.
- **Generation.** Height and ground from noise (Godot's `FastNoiseLite`, seeded; no addon), rivers as today, towns by
  today's spacing sampling with the new gaps, roads as cheapest paths on the grid between linked towns (they bend round
  hills and marsh), a bridge where a road meets a river, a few fords elsewhere. Home towns far apart as today.
- **Move costs.** Data in `CampaignData` (a block per ground kind: move cost, sight modifier if any, the battle
  `GameData.TERRAIN` kind it gives). Starting guess, for the builder to tune: road 0.6, plain 1, hills 1.6, forest 1.8,
  marsh 2.5, ford 3, river not passable except at bridges and fords. Movement points per turn set so neighbouring towns
  are about 2 turns apart.
- **Armies.** An army stands on a cell instead of a map node (`cell` replaces `node`); towns keep a cell. Several armies
  of one faction may share a cell or stand next to each other. Moving into a cell next to a foe army that was ordered as
  the target starts a battle; moving onto a foe or neutral town starts a siege or assault as today
  (`Campaign._approach_city`). A march stops when a foe army comes into sight that was not seen when it started, so the
  person can react (Total War does the same).
- **Contact and targets (Claude's call).** A path never enters a cell next to a foe army in sight unless that army is
  the order's target (armies hold the ground round them, as in Total War); a foe army that comes into sight mid-march
  stops the march. Clicking a foe army orders an attack on that army: the order follows it (re-pathed each step and each
  turn) until it is reached, lost from sight (the march goes on to the last cell it was seen on and stops) or gone. The
  computer's orders work the same way (target a town or an army id). Several own armies on one cell: a click picks the
  top one, the next click on the same cell picks the next; the side panel lists them.
- **Who fights.** The two armies that meet, plus own armies within a short reach of the spot (about one cell beyond
  adjacent; the builder picks) on both sides, as today's armies on one node all join. A town's garrison joins when the
  battle is at the town.
- **Sight.** Data: an army's and a town's sight radius in cells; hills see farther (builder's call whether to add it).
  Recomputed after every move step and at the start of a turn. What each faction has seen is saved per faction.
- **Armies walk (owner, 2026-12-10: A).** The person's own army walks its path on the map in a second or two. During
  computer turns, computer armies inside the viewer's sight walk too, quickly, one faction after another; a click skips
  the rest. So `Campaign.move_army` returns the cells walked, and each computer turn leaves a move log (army, cells,
  what it ended in) that the scene plays back for what the viewer can see; the rules never wait for the playback
  (headless runs ignore the log).
- **Whose view (Claude's call).** The screen shows the fog of the faction whose turn it is when a person plays it; with
  two or more people (hot-seat, later), a plain "pass to <faction>" screen comes between their turns. During computer
  turns the person's view stays. Headless runs (tests, the scripted bot) have no view. Panels that show foes
  (`Campaign.attack_marks`, the Marching on you panel, `turn_report`) list only armies the viewer sees.
- **Seen-before towns** show the owner and size from when they were last in sight; their garrison is not shown.
- **Computer factions (owner, 2026-12-10: "it should also explore like a player").** A computer faction knows only
  what it has seen, exactly as a person: at the start its home and the land round it, then what its armies and towns
  see. It explores: an army with nothing better to do (no known town worth taking, no threat to answer) marches to the
  nearest edge of unexplored land, preferring large dark areas and the way towards where foes are likely (the builder
  picks the rule; it must not read the hidden map). Its choices (target town, defend, besiege, sally, muster, build,
  hire) stay, made among the towns it has seen, with their owner and size as last seen; its distances become path
  costs in turns over land it knows (unknown land counts as plain); its threat checks use foe armies in sight, and the
  last seen ones for a short while (the builder's call). Its own garrisons and towns it always knows.
- **Controls.** Today's clicks stay (left click selects an army or marches the selected one, Shift + click marches into
  an own town, double click opens a town, right click clears), with the wheel zoom and drag pan of the battle camera.
  Mouse and keyboard only; the map's pad controls stop working and are listed under "Gamepad deferred to phase 11"
  in `docs/decisions.md`.
- **The old ink map goes (Claude's call).** The 3D view replaces the drawn map in `ui/map_screen.gd`; its panels stay
  and sit round the 3D view; click tests (`test_map_clicks`, `test_attack_marks`) move to picking on the new view. The
  new campaign screen's small ink preview stays.
- **Battle ground (Claude's call).** Sampling the cells round the spot yields the same ground description battles use
  today (`BattleSetup.ground_terrain`'s ground kind, features, `river`), so `sim/` does not change.
- **Pace (Claude's call).** Economy, upkeep, food, desertion and siege numbers stay per turn; only if the scripted
  campaign shows sieges or wars stalling are they re-tuned, and that is recorded in `docs/decisions.md`.
- **Help.** `ui/campaign_help.gd` describes movement, costs, fog and where battles are fought, in the same change.

## Look (Claude's calls)

- Terrain: one mesh from the grid heights (smooth, not stepped; cells must not read as tiles), coloured by ground kind
  with soft blends (reuse `view/ground.gdshader` where it fits), trees in forests as instanced meshes, rivers with
  `view/water.gdshader`, roads as a drawn track on the ground, bridges and fords as small models.
- Towns: the city kit (`assets/models/city/`) at map scale, bigger for town and city sizes; the owner's colour on a
  banner. Armies: a unit model plus banner pin; the army count on a cell shows as a small number.
- Fog: one texture with a texel per cell, read by the terrain shader (dark / greyed / clear), so it costs nothing per
  object; objects in fog are hidden by code.
- Path: a line on the ground, green then red, with a mark at each turn's end. The selected army's reach this turn is a
  faint shaded area.
- The landscape mood follows the setting (grimdark: muted greens and browns, grey rock), not bright cartoon colours.

## Non-goals (Part 1)

Neutral armies, loot, hero levels and equipment, pick-ups or resources on the map (Part 2 or later); seas and ships;
seasons and weather; diplomacy; more than one leader type; the old fixed hand-made map (`CampaignData.MAP`; tests move
to small generated maps); gamepad on the map (phase 11).

## Anti-goals (it fails even if it works when)

- the land looks like tiles or a board game grid;
- the map runs badly on the owner's integrated GPU (target: 60 fps on a large map at 1280 x 800, as battles are
  measured; the computer's whole turn under about 1 s per faction);
- the computer visibly cheats: it walks straight at an army or a town it has not seen;
- a computer faction sits idle at home because it has found nothing (it must explore until it finds foes);
- a turn takes more clicks than today for the same moves.

## Constraints

- Godot 4.7, GDScript, no addons; read `docs/engine-reference/godot/` before engine API code.
- Layers: `campaign/` (rules, no drawing, deterministic from the seed; the grid and paths live here), `view/` (the 3D
  map), `ui/` (panels), `game/` (the scene). The campaign stays testable headless; the scripted campaign
  (`tests/scripted_campaign.gd`) runs on the new map on every size.
- Saves: `CampaignData.SAVE_VERSION` + 1. Saves from before the new map cannot be converted (their map is a road net):
  loading one says so plainly and does not crash; `tests/test_save_versions.gd` keeps checking that refusal, the kept
  fixtures for old versions are retired, and a new fixture is written for the new version.
- Battles do not change: `BattleSetup` in, `BattleResult` out, as today.
- Every faction can be played by a person or the computer; never "player" and "enemy" as kinds of thing.

## Exit test (Part 1)

The owner starts a new campaign on each map size: armies walk across varied land, the reach and path show, fog hides
what his armies cannot see, a battle in a forest is fought in a forest, a river battle has the river, and the computer
factions take towns. `tools/selfcheck.sh` passes with the scripted campaign on the new map.

## Left to the builder

Cell size, numbers (costs, points per turn, sight, town counts per size) against the targets above; the noise settings;
the exact models and colours; how reach is drawn; how the computer weighs armies last seen; task split and order.
