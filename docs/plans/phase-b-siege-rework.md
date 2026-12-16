# Phase B: siege rework — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a siege is a decision over several turns on the campaign map (besiege, build ladders, starve, assault,
sally), fought on a siege map with one straight wall across the whole field, and every faction, person or computer,
can play all of it.

**Architecture:** siege state lives on the city in `CampaignState.cities` (saved, `SAVE_VERSION` 3) and is advanced in
`Campaign._new_round`; the person acts through new map-panel actions, the computer through `CampaignAI`. The battle
gets a new layout family in `data/city_layouts.gd` (straight wall, gate, towers, ladder spots), built by
`BattleSetup.add_city`, and the sim lets attacker infantry climb ladders to the wall-top and fight there. Numbers only
in `data/`.

**Tech Stack:** Godot 4.7 GDScript (read `docs/engine-reference/godot/` before new engine API), Blender 4 only if a
kit piece is missing (`tools/blender/city.py`).

**Spec:** `docs/superpowers/specs/2026-11-16-gameplay-phases-design.md` (Phase B, items 1-10). Owner answers of
2026-11-16 (this conversation, recorded in `docs/owner/user_task.md` task 17 and below): the **Charger** carries the
wall-breaking trait; **infantry may stand on the walls** too. Owner batches playtests: he plays after Phase B.

## Global Constraints

- Layers: `game/` drives `campaign/`, `sim/`, `view/`; `campaign/` uses `sim/` only for the hand-over (`BattleSetup`
  in, `BattleResult` out); `view/` and `ui/` never write the sim or the campaign state; balance numbers only in
  `data/`. No "player"/"enemy" kinds: a faction is person- or computer-controlled, and the computer must be able to
  play every faction and every siege action. Never assume exactly one person.
- New controls are mouse and keyboard only; each gets a line under "Gamepad deferred to phase 11" in
  `docs/decisions.md`. Existing pad bindings keep working.
- No key or pad hints next to buttons or in hint lines; controls go in help pages (`BattleHud.help_pages()`, the
  campaign help `ui/campaign_help.gd`).
- Help text and the `WALL_TOP` / terrain `desc` strings change in the same commit as their rule.
- Text readable at 1280x800 (18 px or more); iron-and-parchment look (`ui/ui_theme.gd`, `ui/ink.gd`).
- `SAVE_VERSION` goes from 2 to 3 (`data/campaign_data.gd`); a version-2 save is refused cleanly, never crashed on.
- 2000 units stay the cap; `tools/selfcheck.sh` exit 0 at the end of every task; anything visible gets a screenshot
  the main session looks at.
- Work on branch `phase-b` in worktree `.claude/worktrees/phase-b`. Never touch the main checkout: the owner plays
  there. Commits end with the session's attribution lines.

## Review Focus

1. A besieging army that marches away, is destroyed in a field battle, or is merged into another army: the siege
   ends at once, its ladders are lost, the city's food refills over the next turns. Pinned in Task 3.
2. A second army reaching a besieged city: an army of the besieger's faction joins the siege (its men count for
   ladders and fight in the assault); an army of a third faction or of the defender meets the besieger in a field
   battle on that node before anything else. Pinned in Task 3.
3. A garrison starved to zero with no defending army inside: the city falls to the besieger at the start of the next
   round without a battle; a garrison of zero with a defending army inside does not fall. Pinned in Task 3.
4. Save and load in the middle of a siege (person and computer besiegers, after a sally): everything round-trips;
   a version-2 save shows the old-save message. Pinned in Task 3.
5. A siege battle with few units (a 20-man garrison) and with 2000: the wall still runs edge to edge, nobody spawns
   in blocked ground, the battle ends (win, keep taken, or the time limit). Pinned in Task 1 and Task 2.

## Task order and routing

| Task | Depends on | Tier |
|---|---|---|
| 1. Siege map: one straight wall across the field | – | tier-deep |
| 2. Ladders in battle, infantry on the walls | 1 | tier-deep |
| 3. The siege on the campaign map: besiege, ladders, food, attrition, assault | – | tier-deep |
| 4. Sally | 3 | tier-careful |
| 5. Auto-resolve knows walls, ladders and hunger | 2, 3 | tier-careful |
| 6. Map and battle-panel UI for sieges | 3, 4 | tier-careful |
| 7. The computer plays sieges | 3, 4, 5 | tier-careful |
| 8. Battlefield variety from the map node | – | tier-careful |
| 9. Small leftovers from Phase A, wall 8 m | 2 | tier-careful |
| 11. Own control groups | – | tier-careful |
| 12. Hold Space to see ranges | 2 | tier-careful |
| 10. Close (main session) | all | main session |

Order: 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 10 (tasks run one after another in the worktree; 11 and 12 added by the
owner's notes of 2026-11-16, task 17 comments).
Progress notes per task (what changed against this plan, measured numbers): `docs/plans/phase-b-notes.md`.

---

### Task 1: Siege map: one straight wall across the field

Spec item 9. Today a city is a walled ring (`data/city_layouts.gd` VILLAGE/TOWN/CITY, `walls` = 5 rects round
`inner`, gate on the west). It becomes: one wall running north-south across the **whole arena height**, edge to edge,
so nobody walks round it; the attacker deploys on the open west side; the town lies east of the wall, deeper than
today, with the keep at the back (east). Sizes differ in town depth, tower count and ladder spots. **Ruling
(controller): one gate for every size in Phase B** (several gates touch the gate unit, both nav grids, the view and
the AI in many places; deferred, listed in the notes).

**Files:** `data/city_layouts.gd` (new layout shape for the three sizes), `sim/battle_setup.gd` (`add_city`: the wall
rects span `arena.position.y .. arena.end.y` minus the gate gap; `min_arena`), `sim/battle_sim.gd` (`_wall_spots`,
`_take_posts`, deploy zones for a siege, `_city_rect` users), `sim/side_ai.gd` (attack/defend points that assumed the
ring), `view/city_view.gd` (only if the long wall needs it), `ui/city_screen.gd` (the town plan is drawn from the
layout: keep it readable), `tests/test_city_layouts.gd`, `tests/test_siege.gd`, `tests/test_deploy.gd`,
`tests/test_wall_tops.gd`, `tests/test_towers.gd`, `tests/siege_balance.gd`.

**Interfaces:**
- Produces: layout keys `wall_x: float` (centre line of the wall, relative to the city centre, west of the town),
  `gate_y: float`, `towers: Array[float]` (y offsets along the wall), `ladders: Array[float]` (y offsets of ladder
  spots, at least one gate-width away from the gate and the towers: village 2, town 4, city 6), `depth: float` (town
  depth east of the wall: village 50, town 80, city 120 m), plus the existing `keep`, `buildings`, `defend_at`,
  `attack_at`, `min_arena`. `BattleSetup.blocks` keeps pieces `"wall"`, `"gate"`, `"tower"`; `BattleSetup` gains
  `ladder_spots: PackedVector2Array` (world positions on the wall's outer face, filled by `add_city`).
  `WALL_T` stays 4.0.

- [ ] **Step 1: Failing tests** in `tests/test_city_layouts.gd` (rewrite the ring tests): for each size, after
  `add_city` the wall blocks plus the gate cover every y of the arena at the wall's x (walk y in 1 m steps: each point
  is inside a wall, gate or tower block); the only ground path from the west half to the keep goes through the gate
  cell (nav check, gate blocked -> no path); the keep lies east of the wall and is the easternmost block; depth grows
  village < town < city; tower and ladder counts are 2/4/6 (towers by `tower_count`, ladders by size); every ladder
  spot is on the wall's west face and at least 6 m from the gate and from every tower. The
  "nobody spawns in blocked ground" and "battle ends" tests stay and pass for all three sizes at 20 and at 2000 units.
- [ ] **Step 2: Implement** layouts and `add_city`; fix the users of the old ring in the sim, the AI and the tests
  until `godot --headless --path . -s tests/run.gd` passes.
- [ ] **Step 3: Measure** `tests/siege_balance.gd` (all cases) and the six scripted battles; numbers before and
  after in `docs/plans/phase-b-notes.md`. The siege must still end in every case.
- [ ] **Step 4: Look:** `xvfb-run -a -s "-screen 0 1280x800x24" godot --path . -s tests/render_battle_shot.gd --
  --out=build/shots/b1_siege.png --preset=siege --watch --focus=<wall centre> --distance=140` for town and city
  sizes (`--size=`), and the town screen `--campaign-shot=build/shots/b1_c`: wall edge to edge, town behind it, keep
  at the back, the town plan readable.
- [ ] **Step 5:** selfcheck exit 0; commit `feat: siege map with one wall across the field`.

### Task 2: Ladders in battle, infantry on the walls

Spec item 2 (battle side) and owner answer "infantry may stand on the walls". A siege setup carries how many ladders
the besieger built (`BattleSetup.ladders`, 0 when none); the first `min(ladders, ladder_spots.size())` spots get a
ladder. Attacker **infantry** (cls `inf`, and the hero) can climb a ladder: walking into the ladder spot takes them
onto the wall-top after `GameData.CLIMB_TIME` seconds; on the wall-top they fight the defenders there and then go
down into the town (a stair cell east of the ladder). Cavalry and ranged never climb. Defender **infantry** may now
stand on wall-tops (`GameData.WALL_GROUPS = ["rng", "inf"]`); wall-top units of both sides can melee each other;
ground units still cannot melee wall-top units, and wall-top units cannot melee the ground except climbers at the
top of their ladder. The attacker AI sends infantry at the ladders when it has any, else at the gate, as today.

**Files:** `data/game_data.gd` (`CLIMB_TIME`, `WALL_GROUPS`, `WALL_TOP.desc` no longer says "nobody can climb up"),
`sim/battle_setup.gd` (`ladders: int`), `sim/battle_sim.gd` (ladder cells, climbing, wall-top melee and movement
along the wall-top, going down), `sim/side_ai.gd` (`_attack` uses ladders), `view/battle_view.gd` / `view/city_view.gd`
(draw a ladder at each used spot: a simple kit piece or a box mesh; wall-top climbers drawn at wall height through
the existing on-wall height), `ui/battle_hud.gd` (help text: ladders, who climbs), `game/battle.gd` (the post panel
now offers walls to infantry), `tests/test_ladders.gd` (new), `tests/test_wall_tops.gd`, `tests/test_siege_ai.gd`.

**Interfaces:**
- Consumes: `BattleSetup.ladder_spots` (Task 1).
- Produces: `BattleSetup.ladders: int`; sim `ladder_spots: PackedVector2Array` (only those with a ladder);
  `SimUnit.on_wall` set for climbers once they are up; `GameData.CLIMB_TIME := 4.0`.

- [ ] **Step 1: Failing tests** in `tests/test_ladders.gd`: with `ladders = 2`, the sim has 2 ladder spots; an
  attacker spearman ordered to a ladder spot is `on_wall` after `CLIMB_TIME` + a few steps and later stands inside
  the town; a rider and an archer ordered there never get `on_wall`; with `ladders = 0` no attacker is ever
  `on_wall` (gate only, as before); a defender spearman on the wall-top and an attacker on the wall-top hit each
  other; a ground attacker never hits a wall-top defender; `ladders = 99` gives `ladder_spots.size()` equal to the
  layout's spot count; an AI attacker with ladders gets infantry up the wall within 60 s (preset siege, seed 1). In
  `tests/test_wall_tops.gd`: a defender infantry group with post "walls" stands on the wall.
- [ ] **Step 2: Implement; tests pass.** Keep the sim deterministic (state-hash tests).
- [ ] **Step 3: Help and desc:** `WALL_TOP.desc` and the battle help page name ladders, who climbs, and infantry on
  the walls.
- [ ] **Step 4: Measure** the six scripted battles and `tests/siege_balance.gd` with `ladders` 0 and 4; step cost of
  a 2000-unit siege with ladders (`step_avg`, `step_max`) in the notes.
- [ ] **Step 5: Look:** a siege screenshot (as Task 1) at 30 s with ladders 4: ladders drawn, climbers on the
  wall-top, defenders' infantry on the wall.
- [ ] **Step 6:** selfcheck exit 0; commit `feat: ladders in siege battles, infantry on the walls`.

### Task 3: The siege on the campaign map

Spec items 1-5 and the Charger answer. An army that marches onto an enemy-owned city (or right-clicks it) **stops
on the city's node and besieges it**; no battle starts. Each round the siege advances; the besieger can **assault**
when it has `CampaignData.LADDERS_TO_ASSAULT` ladders or any unit with `breaks_walls` (then also on the turn it
arrives). Food: a city has `FOOD[size]` turns of food; during a siege it drops by 1 per round; at 0 the garrison
loses `STARVE_SHARE` of each unit type per round (at least 1 man while any are left). The besieger loses
`SIEGE_ATTRITION` per round. Without a siege food refills by 1 per round up to `FOOD[size]`. A city whose garrison
is 0 and that has no defending army on its node falls to the besieger at the start of the next round. An unwalled
city (wall 0) is not besieged: the march attacks it at once, as today. **Owner 2026-11-16: an enemy city with no
garrison and no defending army on its node is taken at once when an army marches onto it, walled or not: no battle,
no siege** (today a battle with zero defenders starts). Test: marching onto an empty walled city and an empty
unwalled city changes the owner on arrival, with no pending battle.

**Files:** `data/campaign_data.gd` (`SAVE_VERSION := 3`, `FOOD = {village = 4, town = 6, city = 8}`,
`STARVE_SHARE := 0.15`, `SIEGE_ATTRITION := 0.03`, `LADDER_POINTS := 0.02` per soldier per round, `LADDER_COST :=
10.0` points per ladder, `LADDERS_TO_ASSAULT := 2`), `data/game_data.gd` (`breaks_walls = true` on `charger`, read
the way `arc` is), `campaign/campaign_state.gd` (`city.food`, `city.siege`), `campaign/campaign.gd` (`move_army`,
`_new_round`, `assault`, siege queries, `battle_setup` passes `ladders` and `hungry`), `campaign/save_game.gd` (only
if the version check needs it), `tests/test_campaign_siege.gd` (new), `tests/test_campaign_turns.gd` (the "enemy city
starts a siege" test now expects a besieging army, not a pending battle), `tests/test_campaign_state.gd`,
`tests/test_city_damage.gd` (old-version refusal now for 2), `tests/scripted_campaign.gd` (its bot must assault:
after arriving, assault when `can_assault`, else wait).

**Interfaces:**
- Produces: `city.food: int`; `city.siege: Dictionary` = `{}` or `{faction: int, armies: Array[int], turns: int,
  ladder_points: float}`; `Campaign.siege_of(city: int) -> Dictionary`; `Campaign.besieged_city(army_id: int) -> int`
  (-1 if none); `Campaign.ladders(city: int) -> int` (= `floor(ladder_points / LADDER_COST)`, capped at the layout's
  ladder spots); `Campaign.can_assault(city: int) -> bool`; `Campaign.assault(city: int) -> Dictionary` (writes a
  pending battle of kind `"siege"` with the besieging armies as attackers; returns the pending battle or `{}`);
  `BattleSetup.ladders` filled from `Campaign.ladders`; side dict key `hungry: bool` (defender side when the city's
  food is 0). `Campaign.move_army` returns `{kind = "siege_started", city}` when a siege begins.

- [ ] **Step 1: Failing tests** in `tests/test_campaign_siege.gd`: marching onto a walled enemy city leaves the
  army on the city node with `siege_of(city).armies == [id]` and no pending battle; after one round `food` is
  `FOOD[size] - 1`, ladder points grew by `men * LADDER_POINTS`; `can_assault` is false at 0 ladders and true once
  `ladders >= LADDERS_TO_ASSAULT`; an army with one charger can assault on the arrival turn; at food 0 the garrison
  loses `STARVE_SHARE` per type per round (rounded, at least 1); the besieger loses `SIEGE_ATTRITION`; a garrison of
  0 with no defending army falls at the next round (owner changes, siege cleared); with a defending army on the node
  it does not; marching the besieger away ends the siege and ladder points are gone; a second army of the besieger's
  faction arriving joins `armies`; a third-faction army arriving fights the besieger in a field battle first;
  `assault` creates a pending `"siege"` battle and `battle_setup` carries `ladders` and the defender's `hungry`; a
  walled city's food refills by 1 per round after the siege ends; save -> load mid-siege gives an equal state; a
  version-2 save is refused as `"old_version"`. Existing tests updated as listed.
- [ ] **Step 2: Implement; tests pass.**
- [ ] **Step 3:** the scripted campaign bot assaults when it can (else waits); run seeds 1-5, CAMPAIGN lines before
  and after in the notes. The run must still end.
- [ ] **Step 4:** selfcheck exit 0; commit `feat: sieges last several turns: ladders, food, attrition, assault`.

### Task 4: Sally

Spec item 6. On its own turn the defender of a besieged city may **sally**: a field battle on open ground (not the
siege map) between the city's garrison plus any defending armies on the node and the besieging armies. If the
besiegers lose (all their armies destroyed), the siege ends. If the sally loses, its losses stand and the siege goes
on; the city is not taken by a lost sally, unless the garrison and the armies inside are wiped out (then it falls as
in Task 3, next round). A sally is a pending battle of kind `"field"` with `sally = true`; the defender of the city is
side 0 (the sallying side) and the besiegers side 1.

**Files:** `campaign/campaign.gd` (`sally`, `_battle_sides` and `apply_result` for a sally), `tests/test_campaign_siege.gd`.

**Interfaces:**
- Consumes: Task 3's siege state.
- Produces: `Campaign.can_sally(city: int) -> bool` (the current faction owns the besieged city and it has men);
  `Campaign.sally(city: int) -> Dictionary` (pending battle `{kind = "field", sally = true, city, node, attacker =
  -1, ...}`; garrison pools are the sallying side).

- [ ] **Step 1: Failing tests:** `can_sally` is true only for the besieged city's owner on its turn; `sally` makes a
  pending field battle whose side 0 is the garrison (and armies on the node) and side 1 the besiegers;
  `battle_setup` for it has no city (`kind == "field"`, no walls) and the doubled field arena; a won sally (besiegers
  wiped) clears the siege; a lost sally keeps the siege and takes the losses from the garrison; a sally that wipes
  out the garrison leaves the city to fall next round; auto-resolving a sally works.
- [ ] **Step 2: Implement; tests pass.**
- [ ] **Step 3:** selfcheck exit 0; commit `feat: a besieged city can sally out`.

### Task 5: Auto-resolve knows walls, ladders and hunger

Spec item 8, and the Phase A leftover "a near-even auto-resolve can leave the winner with no troops and take an
empty city". Walls: the defender's gate/tower terms stay; a new wall term `AUTO_WALL_WEIGHT` scales the defender's
hp, reduced by ladders: `wall_factor = 1 - LADDER_WALL_SHARE * ladders / ladder_spots`. Hunger: a `hungry` side's dps
is multiplied by `GameData.HUNGRY_DMG` (0.75) in auto-resolve **and** in the fought battle (sim: `SimUnit.dmg` of
that side's units at setup), so both agree. A siege is only taken when the attacker keeps at least one man; with
none left both sides' losses stand and the city stays with its owner.

**Files:** `data/campaign_data.gd` (`AUTO_WALL_WEIGHT`, `LADDER_WALL_SHARE`), `data/game_data.gd` (`HUNGRY_DMG`),
`campaign/auto_resolve.gd`, `sim/battle_sim.gd` (hungry side at setup), `campaign/campaign.gd` (`apply_result`: no
capture without survivors), `campaign/campaign_ai.gd` (`sortie_odds` passes ladders/walls the same way),
`tests/test_auto_resolve.gd`, `tests/test_handover.gd`, `tests/auto_resolve_check.gd` (siege matchups with ladders 0
and 4 and a hungry defender), `docs/decisions.md` ("Auto-resolve (phase B)").

- [ ] **Step 1: Failing tests:** more ladders lower the defender's strength (0 < 2 < 4 ladders, monotonic); a hungry
  side is weaker by `HUNGRY_DMG` in dps; a fought battle with a hungry side has its units' `dmg` scaled; an attacker
  win with zero survivors does not take the city; `sortie_odds` and `odds()` agree for the same siege.
- [ ] **Step 2: Implement; tests pass.**
- [ ] **Step 3: Measure** with `tests/auto_resolve_check.gd` (the new siege matchups fought on the Task 1-2 map);
  tune `AUTO_WALL_WEIGHT`, `LADDER_WALL_SHARE` in data. Targets as phase A: `AUTO` agree >= 20/24, `AUTO_HOLDOUT`
  >= 28/32, loss_err <= 0.15 where reachable; numbers before/after in `docs/decisions.md`.
- [ ] **Step 4:** selfcheck exit 0; commit `feat: auto-resolve counts walls, ladders and hunger`.

### Task 6: Map and battle-panel UI for sieges

The person must see and act on a siege. Map: a besieged city shows a siege mark (ink: crossed ladders or a ring of
tents round the city drawing, `ui/ink.gd`); the side panel for a besieged city or a besieging army shows turns of
siege, food left ("Food: 3 turns" / "Starving"), ladders built and needed ("Ladders 1 / 2"), and the action buttons:
**Assault** (besieger, when `can_assault`; starts the battle panel), **Sally out** (defender, when `can_sally`), and
the existing End turn (= keep waiting). The "next step" box explains what to do ("Besieging Vellmoor: build ladders or
starve it out. Assault when ready."). Battle panel: kind texts "City assault", "City defence", "Sally from X" /
"Sally against you". Campaign help page gets a "Sieges" section.
**Owner 2026-11-16 (`docs/screenshots/owner/2026-11-16_map_panel_text.png`): the side panel shows icons instead of
text**: buildings as their small pictures (`assets/ui/buildings/`) with the level as pips, garrison and army troops as
unit icons with counts (the town screen's list style), food and ladders as symbols with numbers. Words stay only in
the tooltip. Test: the panel's building and troop rows are icon nodes, not one text label.

**Files:** `ui/map_screen.gd`, `ui/ink.gd` (siege mark), `game/campaign_scene.gd` (`_battle_info` kinds, wiring of
the new actions), `ui/campaign_help.gd`, `tests/test_map_screen.gd`, `tests/test_campaign_flow.gd`,
`tests/test_no_key_hints.gd` (new buttons covered), `docs/decisions.md` ("Gamepad deferred to phase 11": Assault and
Sally buttons).

- [ ] **Step 1: Failing tests:** with a person's army besieging, the panel shows food, ladders and an Assault button
  that is disabled below `LADDERS_TO_ASSAULT` and enabled at it; pressing it shows the battle panel with kind "City
  assault"; a person's besieged city shows Sally out, which shows "Sally from <city>"; the siege mark is drawn on a
  besieged city (a node child or draw flag a test can read); no button text contains a key name.
- [ ] **Step 2: Implement; tests pass.**
- [ ] **Step 3: Look:** `--campaign-shot` with a siege running (add a dev-shot state if needed): map with the siege
  mark and the panel at 1280x800, nothing overflows, text 18 px or more.
- [ ] **Step 4:** selfcheck exit 0; commit `feat: siege status and actions on the campaign map`.

### Task 7: The computer plays sieges

Spec item 7. `CampaignAI`: a sortie now marches at the chosen city and besieges it; each turn a besieging computer
faction assaults when `can_assault` and the assault odds (`odds` of the would-be battle, squared as since Phase A) are
at least `AI.assault_odds`, else waits (it waits longer while the city starves); it lifts the siege (marches home)
when its army has shrunk below `AI.give_up_share` of what it started with. A computer defender sallies when the field
odds of a sally are at least `AI.sally_odds`; otherwise it waits. Its other cities' garrisons stay home while one of
its cities is besieged nearby (the threat rule already covers 2 road steps).

**Files:** `campaign/campaign_ai.gd`, `data/campaign_data.gd` (`AI.assault_odds`, `AI.sally_odds`,
`AI.give_up_share`), `tests/test_campaign_ai.gd`, `tests/scripted_campaign.gd` (prints sieges started, assaults,
sallies, cities starved out), `docs/decisions.md` ("Campaign sieges (phase B)").

- [ ] **Step 1: Failing tests:** a computer army reaching a walled city besieges it (no instant battle); with
  ladders ready and odds above `assault_odds` it assaults, below it waits; a shrunken besieger lifts the siege; a
  computer defender with strong odds sallies, with weak odds it does not; the computer playing the Humans does the
  same (faction 0 as computer).
- [ ] **Step 2: Implement; tests pass.**
- [ ] **Step 3: Measure** seeds 1-5 of `tests/scripted_campaign.gd`: per seed winner, turns, battles fought, sieges,
  assaults, sallies, cities starved out. The run ends in every seed; numbers in `docs/decisions.md`.
- [ ] **Step 4:** selfcheck exit 0; commit `feat: the computer besieges, assaults and sallies`.

### Task 8: Battlefield variety from the map node

Spec item 10. Each map node gets a ground type in `CampaignData.MAP.nodes` (`ground = "plain" | "hills" | "forest" |
"marsh"`; cities take the ground of their country, Claude picks by the map drawing); `CampaignData.GROUND` gives,
per type, the share of the field covered (plain about 8 %, hills 20 %, forest 25 %, marsh 20 %) and the weights of
hill / forest / marsh features. A field battle's terrain comes from the node's ground and the battle seed, so two
battles on the same node differ and plains leave wide open ground for battle lines. A sally uses the city node's
ground. Quick-battle field preset keeps its own fixed mix.

**Files:** `data/campaign_data.gd` (`ground` per node, `GROUND`), `sim/battle_setup.gd` (`random_terrain` takes the
kind weights and a coverage share instead of only a count; `field_terrain_count` replaced by the coverage share),
`campaign/campaign.gd` (`battle_setup` passes the node's ground), `ui/map_screen.gd` (the panel names the ground of the
focused node: "Plain", "Hills" ...), `tests/test_battle_size.gd`, `tests/test_handover.gd`.

- [ ] **Step 1: Failing tests:** every map node has a known ground; a plain field's features cover less than 12 % of
  the arena and a forest field's more than 18 %; a forest field has more forest than marsh features; two seeds on the
  same node give different terrain; the same seed gives the same terrain.
- [ ] **Step 2: Implement; tests pass.**
- [ ] **Step 3: Look:** field battle screenshots at max zoom-out on a plain and on a forest node.
- [ ] **Step 4:** selfcheck exit 0; commit `feat: battlefield ground from the map node`.

### Task 9: Small leftovers from Phase A

- Ranged units held in the standing gate's cells cannot be hit by melee or flat fire (Phase A final review): no
  unit holds in the gate cells; a hold point inside the gate rect is moved to the nearest free cell inside the town
  (test in `tests/test_siege.gd`: a defender archer band ordered into the gate ends outside its cells).
- The battle bed jumps from -26 to -60 dB on pause and at the end (may click): `BattleAudio.tick` moves toward the
  target volume over `LOOP_FADE` 0.4 s instead of jumping (test in `tests/test_battle_audio.gd`: one 0.1 s tick
  after `running = false` leaves the volume between the two).
- `tests/test_handover.gd`: a campaign field battle's arena is twice a siege's for the same units (Phase A review
  minor).

- **Owner 2026-11-16: the wall 8 m thick** (`CityLayouts.WALL_T` 4 -> 8), so troops are easy to place on it.
  Towers, the gate, ladder spots, wall-top spots and the city screen follow from `WALL_T`; check `TOWER_SIZE` still
  juts out past the wall (grow it if not). Tests in `tests/test_city_layouts.gd` / `tests/test_wall_tops.gd`: the
  wall-top holds at least two ranks; measure `tests/siege_balance.gd` and the six scripted battles before and after
  (notes); screenshot of the siege wall.
- Camera stuck in deployment (owner 2026-11-16): FIXED before this task on branch `phase-b-camfix` (deployment runs
  in command mode; captain mode starts with the battle), merged into `phase-b` after Task 2.

**Files:** `sim/battle_sim.gd`, `view/battle_audio.gd`, `data/city_layouts.gd`, `tests/test_siege.gd`,
`tests/test_battle_audio.gd`, `tests/test_handover.gd`, `tests/test_city_layouts.gd`, `tests/test_wall_tops.gd`.

- [ ] **Step 1: Failing tests** as listed. **Step 2: Implement; tests pass.** **Step 3:** selfcheck exit 0; commit
  `fix: phase A leftovers: gate cells, battle bed fade, arena test`.

### Task 11: Own control groups (owner 2026-11-16)

Total War convention: **Ctrl + 1..9** saves the current selection as control group N; **1..9** selects group N
(double-press: the camera jumps to it). At battle start groups 1..4 hold today's fixed groups (all, infantry,
ranged, cavalry; `GameData.GROUP_NAMES` order), so nothing is lost; Ctrl+N overwrites them. Groups are lists of unit
ids per battle; dead units drop out; an empty group selects nothing. The HUD shows the filled groups as small
numbered slots (no key text beside buttons; the help page explains the keys). Works in deployment too. Removes the
`Controls.SELECT` four-key limit (CLAUDE.md known hard-coded spot). Existing pad bindings for select 1..4 keep
working (pad saving is phase 11: line in "Gamepad deferred to phase 11").

**Files:** `game/controls.gd` (select_1..9, group_set_1..9), `game/battle.gd`, `ui/battle_hud.gd` (slots, help page),
`tests/test_battle_scene.gd`, `docs/decisions.md`, `CLAUDE.md` (drop the SELECT note).

- [ ] **Step 1: Failing tests:** Ctrl+5 with three units selected, then select nothing, then 5: the selection is
  those three; a dead one drops out; 1 at start equals today's "all"; 2..4 equal infantry/ranged/cavalry; works while
  deploying. **Step 2:** implement. **Step 3:** screenshot of the slots. **Step 4:** selfcheck exit 0; commit
  `feat: own control groups (Ctrl+number saves, number selects)`.

### Task 12: Hold Space to see ranges (owner 2026-11-16)

While **Space** is held (in deployment and in battle), the view draws on the ground, for the person's units (the
selection if any, else all): each ranged band's reach (`GameData.UNITS[key].range`, a thin ring or arc in faction
colour from the band's centre), each tower's reach in a siege, and the enemy's ranged reach in a darker tone; units
with an aura or ability radius (the hero's war cry) show it too. Data-driven: any unit block with `range` or a
radius key shows it, no per-unit code. Space today: check `game/controls.gd` for a binding and move it if taken.

**Files:** `game/controls.gd`, `game/battle.gd`, `view/battle_view.gd` (ground rings, one MultiMesh or ImmediateMesh,
hidden by default), `ui/battle_hud.gd` (help page), `tests/test_battle_scene.gd`, `docs/decisions.md`.

- [ ] **Step 1: Failing tests:** holding Space shows the overlay with one ring per ranged band of the person's side
  and per tower; releasing hides it; a band with no `range` gets none. **Step 2:** implement. **Step 3:**
  screenshot with Space held (field and siege), looked at. **Step 4:** selfcheck exit 0; frame cost with the overlay
  on at 2000 units in the notes; commit `feat: hold Space to see ranges`.

### Task 10: Close (main session)

- [ ] Whole-branch review by a fresh reviewer on the most capable model; one fix wave; scoped re-review.
- [ ] `tools/selfcheck.sh` exit 0; `BATTLE`/`CAMPAIGN` lines old vs new in the notes.
- [ ] Screenshots of every changed screen looked at (siege map, ladders, campaign siege panel, field grounds).
- [ ] `CLAUDE.md` (files, commands), `docs/design.md` siege section, `docs/plan.md` status, `tasks/todo.md` handoff.
- [ ] Merge `phase-b` into `main` (`git merge --no-ff`), `godot --headless --path . --import` in the main checkout,
  check its output for ERROR, selfcheck on `main`.
- [ ] Owner task 17 in `docs/owner/user_task.md` grows by the Phase B items (besiege, ladders, starve, assault, sally, the
  new siege map, field grounds).
