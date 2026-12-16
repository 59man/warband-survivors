# Phase 6: owner's playtest notes (task 25) and Map depth

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development (owner's choice since 2026-11-13:
> a subagent per task at the tier in "Task order and routing", a fresh reviewer per task, the main session checks the
> evidence). Steps use checkbox (`- [ ]`) syntax.

**Goal:** fix what the owner found playing the longer battles (task 25), then make every campaign a new generated map
whose computer factions expand, defend and attack where the owner can see it coming (`docs/plan.md` phase 6).

**Architecture:** same layers as before (`game/` drives `campaign/`, `sim/`, `view/`; `ui/` and `view/` read only).
Part 1 is the owner's notes (battle input and HUD, battle pace and morale, ladders on Charge). Part 2 moves the map from a
constant into the campaign state, adds a generator, teaches the computer factions to use the map and shows their armies'
strength and target. Balance numbers live in `data/` only.

**Tech stack:** Godot 4.7, GDScript, no addons.

**Spec:** the owner's comments under task 25 in `docs/owner/user_task_finished.md` (moved there with this plan; task 24 says
"comments under 25"), `docs/plan.md` phase 6, `docs/design.md` 6.1, 6.2, 8 and 9.

The owner's notes (2026-11-22, his words):
1. "campaign left click to click army left click to move right click to unclick"
2. "when we click on unit there should be list which shows his stat like when you click in unit in total war it should
   happen when you press space"
3. "don't see the range of archers when pressing space"
4. "make the battle shorter by 20-40 percent and increase the effectiveness of routing/morale mechanics"
5. "shortcut for formation should be usable in prebattle phase"
6. "AI infantry when telling to charge should properly utilize the ladders not just blatantly attack the gate, and they
   should wait next to the ladder not just ram to the wall"

## Global Constraints

- Layers as in `CLAUDE.md`; the sim stays on a flat 2D plane, deterministic from the seed, fixed 30 Hz step.
- Balance only in `data/` (`GameData`, `CampaignData`, `CityLayouts`). No unit, faction, building or map key in rule code
  where a field of a data block works.
- No "player"/"enemy" kinds: every map rule applies to every faction; the generator places factions, not "the player".
  The computer plays every faction (scripted campaign) on every generated map.
- Help pages (`BattleHud.help_pages()`, `ui/campaign_help.gd`) change in the same commit as their rule.
- New controls are mouse and keyboard only, each listed under "Gamepad deferred to phase 11" in `docs/decisions.md`;
  existing pad bindings keep working. No key labels in visible text (`tests/test_no_key_hints.gd`); tooltips may.
- Text 18 px or more at 1280x800; style guide `docs/plans/ui-design-pass.md`.
- Campaign state shape changes bump `CampaignData.SAVE_VERSION`; from Task 14 on every older version loads (migration
  chain, a test per version).
- Before Task 1 record in `docs/plans/phase-6-notes.md`: `tests/scripted_battle.gd -- --preset=field --seed=1 --size=1.99
  --profile` step_avg, mirror / field / siege / defence durations (size 1, seed 1), `tests/auto_resolve_check.gd`,
  `tests/siege_balance.gd`, `tests/scripted_campaign.gd -- --seed=1`. No task adds more than 10 % to step_avg.
- `tests/auto_resolve_check.gd` stays at AUTO >= 20/24 and HOLDOUT >= 28/32 (AUTO_SIEGE missed since battle pace, a task
  that improves it says so); `tests/siege_balance.gd` walls_hold 5/5 and no_walls 0/5. A task that changes fought results
  runs both and re-fits `CampaignData.AUTO_*` when a target fails.
- `tools/selfcheck.sh` exit 0 at the end of every task; anything visible gets a 1280x800 screenshot, looked at by the
  main session.
- Branch `phase-6`, worktree `.claude/worktrees/phase-6`; never touch the main checkout. Plan and amendments also on
  `main`. `docs/plans/phase-6-notes.md` records per task what differs from this plan.

## Rulings (planner; the owner may change any of them under task 26)

1. **Map clicks** (note 1, replaces phase 4 ruling 1): left click on an army pin selects it; with an army selected, a
   left click on another node marches it there (the path shows while the pointer is over a node, as now); a left click
   on another army pin or a city selects that instead; **right click deselects** (anywhere on the map), Esc too. A left
   click on the selected army's own node does nothing. The pad keeps A = march / select and B = deselect.
2. **Ranges you can see** (note 3): measured first. The likely cause: at the play distance (camera 40 m) an archer
   band's 75 m ring lies outside the screen, so Space shows nothing. While Space is held each own ranged band's reach is
   a translucent disc (side colour light, alpha about 0.12) with its ring, foes' a darker disc, and the rings follow the
   bands (rebuilt every 0.25 s while held). Screenshot at the play distance must show the zone.
3. **Unit stats on Space** (note 2, Total War's unit card): while Space is held, a stat panel stands above the command
   bar for the selection (one column per troop type selected, at most 4, else the 4 largest), built only from data:
   name and icon, men alive / at start, health, damage per hit (melee and ranged), time between attacks, reach (with
   minimum reach), speed, armour (with the smithy), morale (not for units that crumble: "crumbles"), charge bonus,
   class with "strong against" / "weak against" from `GameData.BEATS`, and the band's current formation. Nothing
   selected: the troop type under the pointer, else no panel. Values in battle units (the TROOP scales applied).
3b. **Stat panel, owner's look at it** (2026-11-22, his words: "it should show stat of only selected unit not all units;
   also there should be stat for the commander / hero; make symbols for damage melee and ranged and damage types; strong
   against / weak against remove, instead show the bonuses like +5 damage against cavalry"): the panel shows **one troop
   card** (the type under the pointer; else the selected type with the most men), plus **a Captain card** beside it
   whenever the side's hero lives (the hovered side's hero when hovering a foe). Each row has an ink **symbol** instead of
   (or before) its label: melee damage (sword), ranged damage (bow), damage type / armour piercing, health, armour, speed,
   reach, attack time, morale, charge. The "Strong against" / "Weak against" rows go; instead **bonus rows** computed from
   `GameData.ADV` / `DISADV` and the unit's damage: "+1.3 damage vs Cavalry" (and the penalty "-0.9 damage vs Ranged" in
   red), so a new class or multiplier shows without code.
4. **Formation keys before the battle** (note 5): reproduced first through the real input path (`push_input` of F5..F10)
   in the quick battle and in a campaign battle's deployment, with a band selected and with nothing selected. Phase 4
   said they work; find where they are eaten (a focused deploy button, an empty selection, the campaign scene) and fix
   that cause. With nothing selected, a shape key in deployment shapes the whole army (every band), so a key press always
   does something visible.
5. **Shorter battles, stronger morale** (note 4): even armies (mirror, size 1) from about 187-199 s to **130-150 s**
   (25-30 % shorter) by lowering the pace (`TROOP_HP_SCALE` down, `TROOP_DMG_SCALE` kept; measured, not guessed), and
   morale that decides more battles: (a) **rout spreads**: a unit loses `MORALE.ally_rout` when an ally within
   `ally_rout_r` routs (new, not pace-scaled), (b) `loss_scale` 0.65 -> 0.8. Target: in mirror and field (size 1, seeds
   1-3) the losing side ends with at least 40 % of its losses as routed men (fled or routing), not killed, and the battle
   ends by rout before the last 20 % of the loser's men are killed. The gate scale is lowered with the pace so a 2.5 x
   storm still takes about 4-5 min (was 5-7) and walls_hold stays 5/5. Then auto-resolve re-fit (field rout keep is the
   number most likely to move).
6. **Ladders on Charge** (note 6): a Charge order (the person's, and the computer's charge) for infantry of the besieger
   while the gate stands and ladders stand uses the ladders like the computer's ladder plan: the charging infantry is
   split into a column per ladder (up to `AI_LADDER_COLUMN` a ladder) and the rest batters the gate. A column **waits in
   a file straight out from the ladder's foot** (`GameData.LADDER_QUEUE_GAP` 1.2 m between men, the first at
   `LADDER_FOOT`), steps up as the ladder frees and never presses against the wall face. One sim function builds the
   columns for both the computer plan (`SideAI._columns`) and the Charge order. When the gate falls, the columns that
   have not started climbing go through the gate. Help page says how ladders work on Charge.
7. **The map moves into the campaign state** (Part 2): `state.map = { seed, size, nodes, roads, rivers }`.
   `CampaignData.MAP` stays as the fixed map (tests and old saves load with it). Every reader goes through
   `Campaign.map()` (the 48 `CampaignData.MAP` uses).
8. **The generator** (`campaign/map_gen.gd`, `MapGen.make(seed: int, size: String, factions: int) -> Dictionary`):
   sizes from `CampaignData.MAP_SIZES`: small 8 cities, medium 12, large 20 (design 6.1), map 1000 x 600 for small and
   medium, 1400 x 840 for large (the map screen already pans). Cities by Poisson-disc sampling with a minimum gap; roads
   from a Delaunay triangulation (`Geometry2D.triangulate_delaunay`) kept as a relative neighbourhood graph plus a few
   shortest Delaunay edges back so every city has 2-4 roads; one road stop on each road longer than
   `CampaignData.MAP_STOP_LEN`. One river (small) or two (medium, large) as wobbly polylines across the map; a road that
   crosses a river gets a stop on the crossing, ground "river" (bridge or ford, by seed); armies cross only there, which
   roads already ensure. Ground of every stop from drawn features: mountains -> hills, forest -> forest, marsh, else
   plain (as the fixed map). **Guarantees** (tested on 200 seeds per size): connected; faction homes at least
   `MAP_HOME_GAP` road steps apart (4 small, 5 medium, 6 large) and as far apart as the map allows; every home has at
   least one neutral city within 2 steps and no other faction's city within 3 steps (room to start); no two nodes closer
   than the gap; no roads crossing; same seed and size, same map.
9. **Factions on a generated map** (owner 2026-11-22: "option to choose the size of the map and how many factions"):
   the number of factions is a setting, `CampaignData.MAP_SIZES[size].factions` = [min, max, default]: small 2-3
   (default 2), medium 2-4 (default 3), large 2-6 (default 4), limited so the home gap guarantee still holds. The first
   factions are the person's pick and every other faction of `GameData.FACTIONS` with a full roster (today: the Humans
   and the Dead); more factions are **rivals**, taken in turn from each kind (the other kinds first, then the person's
   own), each with its own name and colour from a new `FACTIONS[k].rivals` list (invented, grimdark; at least 2 per
   kind). Every faction is a foe of every other, so the computer factions fight each other. Each faction starts with
   its home city (town, the START buildings and garrison of its kind) and one army with its hero (or captain); every
   other city is neutral (owner -1, size by distance from homes: village near, town mid, city far; garrison grows with
   distance, `CampaignData.NEUTRAL_GARRISON`).
10. **New campaign screen**: map size (small, medium, large; medium default), number of factions (from the size's
    range, default as above), a seed shown as a number with a "New map"
    plate that rerolls it, and a small preview of the generated map (the map screen's drawing scaled down). Quick
    tests and old saves keep the fixed map.
11. **The computer on the map** (`CampaignAI`, every faction the same): each turn it scores targets: neutral cities
    (expand: value by size, cost by garrison and distance), foe cities (by odds `Campaign.odds` and distance) and foe
    armies within 2 steps of its cities (defend). Every other faction is a foe, so the computer factions fight each
    other too. It attacks the best target at `AI.attack_odds` or better, keeps a garrison home when a foe army with
    odds against that city of `AI.threat_odds` stands within `threat_steps` steps, and brings a field army home to
    defend when its home is threatened and it can arrive first. **Pressure**: from turn `AI.pressure_turn` (15) a
    computer faction's income grows by `AI.pressure_rate` (3 %) a turn (capped at x2), so waiting is not safe (design 8).
12. **Seeing an attack coming** (exit test): every army on the map shows a strength mark (1-5 pips from its Lanchester
    strength against the median army) and, for a foe army whose computer plan targets a node within 3 steps of one of
    your cities, a red ink arrow along its planned path to the target. The turn report lists "<faction> (<pips>) marches
    on <city>, about N turns". The plan is the computer's real next target (stored on the army as `target`), not a guess.
13. **Saves across versions** (design 6.1, `docs/plan.md` phase 6): `SaveGame.migrate(data, from_version)` runs one step
    per version from the oldest kept one (`CampaignData.SAVE_OLDEST`); a test loads a saved Dictionary of each version
    since phase 4. A save too old says so in the load menu, it does not crash.

Later, not this phase (owner 2026-11-22): **neutral camps** on some map stops, like the jungle camps in Dota or League of
Legends: a neutral army guards the stop and beating it gives better gear for heroes. Goes to phase 9 (Hero armies),
when heroes and gear exist; noted in `docs/plan.md` phase 9. The generator of this phase needs nothing for it now
(phase 9 picks camp stops from the generated map).

## Review Focus

1. **A left click while a march is gliding**, a left click on the army's own node and a click with 0 moves left: no
   double move, no move (`test_left_click_march_guards`).
2. **Space panel with a mixed selection, a hero, a wall cell group and with nothing selected**; rings while units move
   and when Space is released during pause (`test_space_panel`, `test_rings_follow`).
3. **Columns at a ladder whose foot sits under the wall's archers**, a ladder that is taken away by a gate fall, a
   column man who routs: no man waits forever at a foot (`test_ladder_queue`).
4. **Generator edge cases**: the 200-seed guarantee test per size; a map where the river would cut a faction's home
   off (the crossing stop exists); stops on a road between two crossings.
5. **Old saves** of every version since phase 4 load with the fixed map; a save of this phase keeps its generated map.

## Task order and routing

| Task | What | Tier |
|---|---|---|
| 0 | Worktree, baseline numbers (main session) | main |
| 1 | Map clicks (Ruling 1) | tier-standard |
| 2 | Ranges you can see (Ruling 2) | tier-careful |
| 3 | Unit stats on Space (Ruling 3) | tier-careful |
| 4 | Formation keys before the battle (Ruling 4) | tier-careful |
| 5 | Shorter battles, stronger morale, re-fit (Ruling 5) | tier-deep |
| 6 | Ladders on Charge (Ruling 6) | tier-deep |
| 7 | Part 1 close: review, docs, merge to `main`, owner playtest task (main session) | main |
| 8 | The map in the campaign state (Ruling 7) | tier-careful |
| 9 | The generator and its guarantees (Ruling 8) | tier-deep |
| 10 | Drawing a generated map: rivers, crossings, larger maps (Ruling 8) | tier-careful |
| 11 | Factions and neutral cities on a generated map; new campaign screen (Rulings 9, 10) | tier-careful |
| 12 | The computer on the map: expand, defend, targets, each other, pressure (Ruling 11) | tier-deep |
| 13 | Strength marks, attack arrows, turn report (Ruling 12) | tier-careful |
| 14 | Saves across versions (Ruling 13) | tier-careful |
| 15 | Close: scripted campaigns on generated maps, review, docs, merge, owner task (main session) | main |

Each task: tests first (red, then green), `tools/selfcheck.sh` exit 0, screenshots for anything visible, notes
section, one commit (plus review fix commits).

---

## Part 1: the owner's notes

### Task 1: Map clicks

**Files:** `ui/map_screen.gd` (pin and node input, `_march`), `ui/campaign_help.gd`, `docs/decisions.md` (mouse list).
Tests: `tests/test_map_clicks.gd` rewritten for Ruling 1: left click on a node with an army selected marches; right click
deselects and moves nothing; left click on another army selects it; left click on a city with no army selected selects
the city; `test_left_click_march_guards`.

- [ ] Tests red, implement, green; screenshots: selected army with the path, after a right click (nothing selected).
- [ ] Selfcheck, notes, commit `feat: left click marches, right click deselects on the map`.

### Task 2: Ranges you can see

**Files:** `game/battle.gd` (`range_rings`, `_refresh_rings`, a 0.25 s refresh while held), `view/battle_view.gd`
(`show_rings` draws a filled disc under each ring), help.
Tests: `tests/test_battle_scene.gd`: rings follow a moving band while Space is held (`test_rings_follow`); the ring mesh
has fill triangles. Screenshot at camera distance 40 with an archer band selected and Space held: the zone is visible.

- [ ] Root cause recorded in the notes (screenshot before, at distance 40). Tests red, implement, green; screenshot after.
- [ ] Selfcheck, notes, commit `fix: ranges show as zones at the play distance`.

### Task 3: Unit stats on Space

**Files:** new `ui/unit_stats.gd` (`UnitStats`, a panel built from `GameData.UNITS` and the sim's units),
`ui/battle_hud.gd` (shows it while Space is held), `game/battle.gd` (tells the HUD the selection or the hovered type),
help.
Interfaces: `UnitStats.rows(key: String, side: int, sim: BattleSim) -> Array[Array]` ([label, value] pairs, testable
without drawing); `BattleHud.show_stats(keys: Array[String])`, `hide_stats()`.
Tests: `tests/test_unit_stats.gd`: rows for every unit key (no missing field, no "null"), the smithy's armour shows, a
crumbling unit says so, a hero row set; `test_space_panel` (Review Focus 2). Screenshots: archers selected, a mixed
selection of 5 types, nothing selected with the pointer on a foe band.

- [ ] Tests red, implement, green; screenshots looked at (text 18 px, nothing over the command bar).
- [ ] Selfcheck, notes, commit `feat: hold Space for unit stats`.

### Task 4: Formation keys before the battle

**Files:** found by reproducing (`game/battle.gd`, `ui/battle_hud.gd` deploy panel, `game/campaign_scene.gd`).
Tests: `tests/test_battle_scene.gd`: F5..F10 pushed through `Viewport.push_input` in deployment, quick battle and a
campaign battle, with a band selected (that band changes shape) and with nothing selected (every band does), with the
Start button focused.

- [ ] Reproduce red with the real input path; root cause in the notes; fix; green.
- [ ] Selfcheck, notes, commit `fix: formation keys work while placing the army`.

### Task 5: Shorter battles, stronger morale

**Files:** `data/game_data.gd` (`TROOP_HP_SCALE`, `GATE_HP_SCALE`, `MORALE.ally_rout`, `ally_rout_r`, `loss_scale`),
`sim/battle_sim.gd` (rout spread where a unit starts to rout), `data/campaign_data.gd` (`AUTO_*` re-fit), help, tests
re-timed, `docs/decisions.md` "Battle pace 2 (phase 6)" with the table before / after.
Tests: `tests/test_morale.gd`: a rout costs allies within `ally_rout_r` `ally_rout`, not farther; a crumbling unit neither
spreads nor takes it (the Dead); the measurement lines (mirror, field: duration, loser's routed share) in the notes.

- [ ] Measure pace candidates (scripted battles, all sides computer, seeds 1-3) until mirror is 130-150 s; morale numbers
  until the routed-share target holds; gate scale until a 2.5 x storm is 4-5 min with walls_hold 5/5.
- [ ] Auto-resolve re-fight and re-fit to the targets; siege_balance; scripted campaign.
- [ ] Selfcheck, notes, commit `feat: shorter battles, routs spread`.

### Task 6: Ladders on Charge

**Files:** `sim/battle_sim.gd` (column building and the queue file at the foot, used by the Charge order),
`sim/side_ai.gd` (`_columns` calls the shared function), `data/game_data.gd` (`LADDER_QUEUE_GAP`), help.
Tests: `tests/test_ladder_queue.gd`: a person's Charge with 2 ladders sends columns of at most `AI_LADDER_COLUMN` to each
ladder and the rest to the gate; column men stand in a file out from the foot (each more than `LADDER_QUEUE_GAP` x 0.8 from
the next, none within 1 m of the wall face) until their turn; when the gate falls, unclimbed column men go through it;
Review Focus 3. `tests/siege_balance.gd -- --ladders=2` before / after in the notes.

- [ ] Tests red, implement, green; screenshot of columns waiting at two ladders (siege, `--ladders=2`, focus on a foot).
- [ ] Selfcheck, notes, commit `feat: Charge uses the ladders, columns wait in file`.

### Task 7: Part 1 close (main session)

- [ ] Whole-Part-1 review (fresh reviewer, tier-deep); one fix round with every finding.
- [ ] `CLAUDE.md`, help pages, `docs/decisions.md`, `docs/design.md` 16; merge `phase-6` into `main`, `--import`, selfcheck
  on `main`.
- [ ] Owner task 27 in `docs/owner/user_task.md`: what to play (the six notes, the new numbers).

## Part 2: Map depth

### Task 8: The map in the campaign state

**Files:** `campaign/campaign_state.gd` (`map` field, to and from Dictionary), `campaign/campaign.gd` (`map()`, the road
graph from the state), every `CampaignData.MAP` reader (`ui/map_screen.gd`, `ui/city_screen.gd`, `campaign/*`),
`data/campaign_data.gd` (`SAVE_VERSION`).
Tests: a campaign made from START has `state.map` equal to `CampaignData.MAP`; a save round trip keeps a changed map; an
old-version save loads with the fixed map; no `CampaignData.MAP` read outside `campaign_state.gd` and tests (grep test).

- [ ] Tests red, implement, green; scripted campaign line unchanged (same seed, same result).
- [ ] Selfcheck, notes, commit `refactor: the map lives in the campaign state`.

### Task 9: The generator

**Files:** new `campaign/map_gen.gd` (`MapGen`), `data/campaign_data.gd` (`MAP_SIZES`, `MAP_STOP_LEN`, `MAP_HOME_GAP`,
`MAP_MIN_GAP`, `NEUTRAL_GARRISON`).
Interfaces: `MapGen.make(seed: int, size: String, factions: int) -> Dictionary` returns `{ seed, size, rect, nodes, roads,
rivers, homes }` (`homes`: one node index per faction, farthest apart first; `factions` up to the size's maximum).
Tests: `tests/test_map_gen.gd`: Ruling 8's guarantees on 200 seeds per size (connected, home gap, room to start, no road
crossings, node gap, every river crossing has a river stop), deterministic, cities count per size. A timing line:
make() under 200 ms for large.

- [ ] Tests red, implement, green; timing in the notes.
- [ ] Selfcheck, notes, commit `feat: map generator with its guarantees`.

### Task 10: Drawing a generated map

**Files:** `ui/map_screen.gd` (rivers as ink lines, bridge / ford marks at crossing stops, features from the map's grounds
and seed, a larger map pans and zooms within the frame), `ui/ink.gd` if a new glyph is needed.
Tests: the map screen builds for each size without error and every node sits inside the map rect; labels do not overlap
(rect test). Screenshots: small, medium, large, 3 seeds each, looked at.

- [ ] Tests red, implement, green; screenshots in the notes.
- [ ] Selfcheck, notes, commit `feat: draw generated maps`.

### Task 11: Factions and neutral cities; new campaign screen

**Files:** `campaign/campaign.gd` (`Campaign.generated(seed, size, faction_key) -> CampaignState` builds the start from
the map), `data/game_data.gd` (`FACTIONS[k].rivals`), `data/campaign_data.gd` (`NEUTRAL_GARRISON`, start per faction
kind), the new campaign menu (`game/main_menu.tscn` scripts), `game/campaign_scene.gd`.
Tests: `tests/test_generated_start.gd`: each faction has one home and one army; every faction count of every size's range
gives that many factions (2 to 6 on large) with distinct names and colours and the home gap held; rivals are taken from
the other kinds first; neutral garrisons grow with distance, the person's faction is any of the playable ones.
Screenshots: the new campaign screen with the preview, the first turn on a medium map.

- [ ] Tests red, implement, green; screenshots looked at.
- [ ] Selfcheck, notes, commit `feat: new campaigns on a generated map`.

### Task 12: The computer on the map

**Files:** `campaign/campaign_ai.gd` (targets, defend, each other, `target` on the army), `campaign/campaign.gd` (income
pressure), `data/campaign_data.gd` (`AI.threat_odds`, `pressure_turn`, `pressure_rate`), `tests/scripted_campaign.gd`
(`--size`, `--map-seed`).
Tests: `tests/test_campaign_ai_map.gd`: a computer faction takes a weak neutral city near it before a far strong one; it
keeps its garrison when a strong foe army stands 2 steps away; it brings its army home when its home is threatened; two
computer factions attack each other with no person in reach; pressure starts at turn 15 and caps at x2. Scripted
campaign on 3 sizes x 3 seeds: lines in the notes (winner, turn, cities per faction at turn 30).

- [ ] Tests red, implement, green; scripted campaign lines.
- [ ] Selfcheck, notes, commit `feat: computer factions expand, defend and fight each other`.

### Task 13: Strength marks, attack arrows, turn report

**Files:** `ui/map_screen.gd` (pips on pins, red arrow along a foe army's planned path), `campaign/campaign.gd`
(`strength_pips(army) -> int`, the report lines), `ui/campaign_help.gd`.
Tests: pips for a weak, a median and a strong army; an arrow only for a foe army whose `target` is within 3 steps of one
of the faction's cities and only along its real path; the report line text. Screenshot: a foe army marching on a city
with its arrow and pips.

- [ ] Tests red, implement, green; screenshot looked at.
- [ ] Selfcheck, notes, commit `feat: see an attack coming`.

### Task 14: Saves across versions

**Files:** `campaign/save_game.gd` (`migrate`), `data/campaign_data.gd` (`SAVE_OLDEST`), `tests/saves/` (one saved
Dictionary per version since phase 4, as JSON), the load menu message.
Tests: every file in `tests/saves/` loads and plays one turn; a version below `SAVE_OLDEST` gives the message, no crash.

- [ ] Tests red, implement, green.
- [ ] Selfcheck, notes, commit `feat: saves keep working across versions`.

### Task 15: Close (main session)

- [ ] Whole-Part-2 review (fresh reviewer, tier-deep); one fix round with every finding.
- [ ] Scripted campaigns on 3 sizes x 3 seeds without errors; `CLAUDE.md`, `docs/plan.md` status, `docs/design.md` 8 and
  16, `docs/decisions.md`.
- [ ] Merge into `main`, `--import`, selfcheck on `main`. Owner task: the exit test (three generated maps in a row
  playable and different; lose a city to an attack you saw coming).
