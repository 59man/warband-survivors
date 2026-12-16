# Phase E: Regiments

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development (owner's choice since 2026-11-13:
> a subagent per task at the tier in "Task order and routing", a fresh reviewer per task, the main session checks the
> evidence). Steps use checkbox (`- [ ]`) syntax.

**Goal:** battles of regiments in rigid ranks with one facing, target and morale each, so that a planned flank or a fast
charge wins and a broken regiment can collapse a line; Total War controls and a card bar grouped by class; then the
campaign counts, recruits, refills and promotes whole regiments (`docs/plan.md` phase E, exit test).

**Architecture:** a regiment IS today's band: `SimSide.bands` / `SimUnit.band` keep their names, but a band is made once
per regiment at spawn and never merged or split by an order. Men hold rank-and-file slots that move with the band's
anchor; flank and rear are judged against the band's facing; morale lives on the band. Loose men (today's code) remain
for wall-tops, ladders, stairs, the town behind a gate or breach, and routs. Part 1 changes only the battle: the campaign
still hands over `{key: count}` and `Regiments.from_counts` cuts it into regiments, so Part 1 merges and plays on its
own. Part 2 changes the campaign state to lists of regiments.

**Tech stack:** Godot 4.7, GDScript, no addons; Blender for the model variants.

**Spec:** `docs/plans/phase-e-regiments-design.md` (approved by the owner 2026-11-29), with the owner's words in
`docs/plans/regiments-brainstorm.md`. Read both before any task.

## Global Constraints

- Layers as in `CLAUDE.md`. `data/regiments.gd` (`Regiments`) is a pure helper over `GameData` that `sim/`, `campaign/`
  and `game/` may all use.
- Sim on a flat 2D plane, deterministic from the seed, fixed 30 Hz; bands and units processed in id order; no Dictionary
  iteration decides an outcome.
- Balance only in `data/`. Regiment size, impact, wheel rate, refill share are fields, never troop keys in rule code.
- Every rule applies to every side; the computer commands regiments with the same calls a person's input makes.
- New controls mouse and keyboard only, each listed under "Gamepad deferred to phase 11" in `docs/decisions.md`;
  existing pad bindings keep working. No key labels in visible text (`tests/test_no_key_hints.gd`).
- Text 18 px or more at 1280x800 (`docs/plans/ui-design-pass.md`). Help pages (`BattleHud.help_pages()`,
  `ui/campaign_help.gd`) change in the same commit as their rule.
- Saves: Task 13 raises `CampaignData.SAVE_VERSION`, converts older saves and adds a fixture
  (`tests/make_save_fixture.gd`); `tests/test_save_versions.gd` stays green. No other task changes the state's shape.
- **Frame time:** no task adds more than 10 % to step_avg of `tests/scripted_battle.gd -- --preset=field --seed=1
  --size=1.99 --profile` or of the same with `--preset=roster`; the phase ends at or under the phase 7 field measure
  limit (13.6 ms, `docs/plans/phase-7-notes.md` Task 16).
- Pinned state hashes (`tests/test_classes.gd`, `tests/test_morale.gd` and others) change from Task 2 on; each new value
  carries a comment naming the task and why.
- `tools/selfcheck.sh` exit 0 at the end of every task (`tools/selfcheck_logged.sh` + `tools/wait_log.sh`, CLAUDE.md
  "Agents"); anything visible gets 1280x800 screenshots, looked at by the main session (and sent to the owner's phone
  with SendUserFile when he must judge a look).
- Branch `phase-e`, worktree `.claude/worktrees/phase-e`; a task running beside another gets its own worktree from
  `phase-e`, merged by the main session. Never touch the main checkout. The plan and its amendments also on `main`.
  `docs/plans/phase-e-notes.md` records per task what differs from this plan.
- **or-agent (CachyOS only):** every piece marked "Delegation" below is written by `or-agent` first (model-router skill;
  the brief says so in those words: "write X and its tests with or-agent, then review its diff"); the task's agent owns
  the task, reviews the piece and runs the tests. Since 2026-11-29 (owner) also `oc-agent` (OpenCode on the same models, a full loop that
  runs the tests and the import itself) for multi-file pieces such as Task 1 or Task 14; see the model-router skill. The main session follows the same rule in close-outs and fix rounds.

## Rulings (planner; starting values, tuned by measure, final numbers in notes and `docs/decisions.md`)

1. **Regiment size:** `GameData.CLASSES[cls].regiment`: infantry 60, ranged 60, cavalry 40, mage 4, siege 1. A unit block's
   own `regiment` overrides it: tier-3 foot and shooters 40, tier-3 riders 30, the Dead's `swarm` 120, every single-figure
   monster (the Horned Colossus, the Cult's summoned demons and Horror; check `docs/plans/phase-7-roster.md` Ruling 1b for
   the keys) 1. `Regiments.size_of(key)`. The hero is no regiment (a band of its own as today, band -1 stays).
2. **Split:** a count becomes the fewest regiments that hold it, men spread evenly, larger first: 75 at 60 -> 38, 37;
   120 -> 60, 60; 7 -> 7. A summon cast makes a new band of the troops it calls (a regiment of the summoned).
3. **Ranks:** spacing from today's `Formations` per class; depth = ceil(men / width); width defaults to
   `Formations.rank_width(men)`. Rank 1 faces the band's facing. When a man of rank r dies, the living man of the same file
   in the nearest rank behind takes his slot (`Formations.step_up`); a regiment loses depth before width.
4. **March and wheel:** the band's `anchor` walks towards its `goal` at its slowest living member's speed (run x
   `GameData.RUN_MULT` when `run`); its `facing` turns towards `goal_facing` at `GameData.WHEEL_RATE` (starting 1.2 rad/s)
   x `GameData.WHEEL_WIDTH` / max(width, `WHEEL_WIDTH`) (starting width 12: a 60-man line of 20 turns 90 degrees in about
   2.2 s). Men walk to their moving slots; a man more than `GameData.RANK_SLACK_MAX` (starting 4 m) behind slows the anchor.
5. **Contact and strikes:** men keep today's separation (`_crowd_push`), so blocks stop each other. A man in ranks strikes
   the nearest foe within his reach + `GameData.SLOT_SLACK` (starting 0.6 m) of his slot; rank 2 strikes only with
   reach >= `GameData.SECOND_RANK_REACH` (starting 2.2 m: spears, pikes, halberds). Other ranks hold. An attacking band's
   goal stops `GameData.CONTACT_GAP` (starting 1.2 m) short of the foe band's front.
6. **Flank by the band:** `SimUnit.rank_face` is the band's facing while the man stands in ranks (Mode.FORMATION, not
   routed, not loose), else `Vector2.ZERO`; `Combat.arrival_side` uses `rank_face` when it is not zero. Men of an outer
   file may turn (`facing`) to hit a foe on their side; the side of hits they take still comes from `rank_face`.
7. **Charge impact:** `GameData.CLASSES[cls].impact` (cavalry 1.0, infantry 0.25, others 0; a block's `impact`
   overrides). On a melee man's first blow after a run (today's `CHARGE_RUN` / `CHARGE_REST` decide "fresh"), extra damage
   `dmg x GameData.IMPACT_DMG (starting 2.0) x impact x clamp((speed_now - IMPACT_MIN) / (top - IMPACT_MIN), 0, 1)`, top =
   its run speed, `IMPACT_MIN` 1.5 m/s; plus `MORALE.impact_shock` (starting 6) per impacting man to the band hit. None
   into a braced front (`Combat.charge_applies` false).
8. **Band morale:** `bands[b].morale` (0 to `MORALE.default`) replaces per-man morale for men in a band; the hero keeps
   his own. Every shock that today hits a man near an event hits each band whose centre is within the radius, once per
   event. A band under `rout_at` (today's thresholds) routs as a whole; a routing band within `ally_rout_r` of a band of
   its side lowers that band's morale by `ally_rout` once (the chain). Rally as a band when safe. The Dead crumble (data).
9. **Reinforcements:** each side's share of the cap = cap x its men / all men (at least its largest regiment); the
   setup order decides who starts, the person may reorder at deployment. Each second, while the next waiting regiment's men
   fit under cap minus the living men on the field, it enters at the side's entry point (field: the middle of its own
   deploy zone's back edge; siege attacker: its edge; defender: the inner side of the keep, else the town centre); a
   blocked point moves to the nearest free nav cell. A side with regiments waiting is still in the battle.
10. **Battle size setting:** scales the men of each regiment (at least 1), never the number of regiments; losses scaled
    back as today (`BattleSetup.scale_units` keeps its meaning).
11. **Refill:** a campaign regiment below full in an own city whose standing building hires its key gains
    ceil(full x `CampaignData.REFILL_SHARE` (0.25)) men at the start of its faction's round, paying the hire price per man,
    while gold lasts, in regiment id order.
12. **Battle length target:** two even armies (mirror preset, size 1) end in 150 to 210 s, seeds 1 to 3.
13. **Exit stand-in thresholds:** over 12 seeds, the same army wins at least 9 with a flank-or-rear cavalry plan and at
    most 6 with a frontal plan; a cavalry charge started at 30 m kills at least 1.5 x what one started at 5 m kills (first
    3 s after contact).

## Review Focus

1. **Regiments of one and of a few** (Captain-like monsters, 4 mages, 1 engine, a 1-man remainder): no division by zero
   in width or depth, no step-up, cards and banners drawn; Task 2 test `test_tiny_regiments`.
2. **A regiment cut in two by a siege** (half on a ladder or wall, half below): orders reach every man, the banner sits
   over the larger part, the men below keep ranks and the men above stay loose; Task 2 test `test_split_by_wall`.
3. **Battle size 0.25** on regiments of 4 and of 1: at least 1 man each, losses scaled back never exceed the regiment;
   Task 6 test `test_small_size_keeps_regiments`.
4. **Reinforcement entry blocked** (a river, a foe standing on it, a village with no keep): the regiment still enters at
   the nearest free cell; a side with only waiting regiments left is not beaten; Task 6 tests `test_entry_blocked`,
   `test_waiting_side_not_beaten`.
5. **Old saves of every kept version** convert to regiments with no 0-man regiment and the same men per key; Task 13 test
   `test_old_saves_become_regiments`.

## Task order and routing

| Task | What | Tier |
|---|---|---|
| 0 | Worktree, baselines (main session) | main |
| 1 | Regiment sizes and the `Regiments` helper | tier-standard |
| 2 | Regiments in the sim: bands per regiment, ranks, step-up, march and wheel, loose exceptions | tier-deep |
| 3 | Rigid melee: attack a regiment, contact, who strikes, flank by the band, shooting regiments | tier-deep |
| 4 | Charge impact by speed | tier-careful |
| 5 | Band morale, mass rout, rally | tier-deep |
| 6 | Reinforcements | tier-careful |
| 7 | The computer commands regiments | tier-deep |
| 8 | Total War controls, engines aim where clicked | tier-careful |
| 9 | Battle UI: card bar B, banners, waiting regiments, stat card, help | tier-careful |
| 10 | Variety inside a regiment | tier-careful |
| 11 | Battle length, exit stand-in, re-fits | tier-deep |
| 12 | Part 1 close: review, docs, merge to `main` (main session) | main |
| 13 | Campaign state as regiments, save conversion | tier-deep |
| 14 | Refill and merge | tier-careful |
| 15 | The computer's campaign turn with regiments | tier-careful |
| 16 | Campaign screens and the army builder with regiments | tier-careful |
| 17 | Close: exit stand-in, review, docs, merge, owner play task (main session) | main |

Order: 1, then 2, 3, 4, 5 in order (each builds on the last). Then 6 and 10 side by side (10 touches only
`tools/blender/`, `assets/`, `view/unit_renderer.gd`), then 7, then 8 and 9 side by side, then 9b, then 11, 12 (Amendment 1). Part 2: 13, then 14
and 15 side by side, then 16, 17.

Each task: tests first (red, then green), selfcheck exit 0, screenshots for anything visible, a notes section, one commit
(plus review fix commits).

## Amendment 1 (owner 2026-11-29, task 29 comments)

Owner's words in `docs/owner/user_task.md` task 29. Where each went:
- a) "they should have better stats the elites": Task 11 raises the tier-3 stats (not their price). Target:
  `tests/exit_test_p7.gd` Horse and bow wins at least 2 of 6, Shield and shot stays at 4 of 6 or more; every faction's
  tier-3 blocks get the same pass (a tier-3 regiment beats the same gold of its own tier-1 line in 2 of 3 seeds).
- b) "mangonel ... yes": Task 11, data only: the Mangonel gets `breaks_walls = true` (an army with one may assault at once);
  `Campaign.can_assault` already reads it. Re-fit `AUTO_SIEGE` in the same task (`campaign/auto_resolve.gd` counts
  engines with `breaks_walls`).
- Rout "more final ... when units break they will definitely rout and not return, maybe in some cases yes, like routing
  in Total War" (owner, in the session): Task 5 changes `test_band_rallies` into this rule (Claude's numbers, data in
  `MORALE`): a routing band rallies **at most once per battle**, and only while it still has at least half the men it
  started the battle with and no foe within 40 m for 10 s; a band that breaks a second time, or with under half its men,
  is **shattered**: it runs to the field's edge and leaves (counted as fled), never rallies. Tests `test_rally_once`,
  `test_shattered_never_returns`, `test_weak_band_shatters`. The help page says it.
- c) "yes": as planned, Task 8 (engines aim where clicked).
- Horned Colossus "also a siege unit ... big bonus against gate destroying": Task 11, data only: `breaks_walls = true` and
  a `gate_mult` so one Colossus breaks a level 1 gate in 90 to 130 s (a ram takes 150 to 210 s); test in
  `tests/test_siege_class.gd`. It keeps its infantry class and fights men as now.
- Victory panel "icon table like format instead of texts": Task 9 adds it: the battle end panel shows per side one row of
  `UnitCard`s (one per troop type: icon, survivors, `set_loss(n)` "-n"), no survivor sentence; title, sides and time stay.
  Test `test_end_panel_cards`; screenshot sent to the owner.
- Stat card "health bar with current health as number inside": Task 9: the Health row of `ui/unit_stats.gd` becomes a bar
  filled to the selected men's average current health over full health, "current / full" written inside it (per man,
  as the 765 shown now). Test `test_health_bar_current`.
- "every unit must have a distinct unique icon ... similar for the units which are then upgraded ... tell what this unit is
  and what it does": new Task 9b.

### Task 9b: A unique icon per troop type (tier-careful, after 9, beside 10)

**Files:** `ui/ink_icons.gd` (a glyph per `GameData.UNITS` key), `data/game_data.gd` (each block's `icon` names its own
glyph), `tests/test_icons.gd`.
**Rules (Claude's calls):** a promotion line (a key and every key reachable through `next`) shares one base silhouette
that says what it is and does: the weapon or tool it fights with (spear, sword, axe, bow, crossbow, sling, javelin, staff
or lamp for a mage, engine shape), a horse or beast head added for riders, a shield added for shield troops. Each
promotion step adds detail on that base (a crest, a second blade, a banner tip, gold edge for tier 3), so the family is
recognisable and each step distinct. The Dead, Beasts and Cult draw in their own manner (bone, horn, flame) on the same
rule. Single-figure monsters get their own silhouette.
**Tests:** `test_icons_unique` (no two keys share an `icon`), `test_every_icon_draws` (each glyph draws without error),
`test_line_shares_base` (each key's glyph names the same base as its `next` keys).
**Owner look:** a contact sheet of every icon at card size, by faction and promotion line, sent to the owner's phone
before wiring them in; build on, adjust to his answer when it comes.
Delegation: no (drawing judgement).

---

## Part 1: regiments in battle

### Task 0: Worktree and baselines (main session)

- [ ] `git worktree add .claude/worktrees/phase-e -b phase-e main`, `godot --headless --path .claude/worktrees/phase-e --import`.
- [ ] Record in `docs/plans/phase-e-notes.md`: field and roster profile step_avg (size 1.99, seed 1); mirror, field, siege,
  defence durations (size 1, seeds 1 to 3); `tests/auto_resolve_check.gd` report; `tests/siege_balance.gd`;
  `tests/exit_test_p7.gd`; `tests/scripted_campaign.gd -- --seed=1`.

### Task 1: Regiment sizes and the `Regiments` helper

**Files:** `data/game_data.gd` (`CLASSES[].regiment`, `CLASSES[].impact`, unit `regiment` overrides of Ruling 1, the
Ruling 4 to 7 constants), create `data/regiments.gd`, test `tests/test_regiments.gd`.
**Interfaces (produces):**
- `Regiments.size_of(key: String) -> int`
- `Regiments.split(key: String, count: int) -> Array[Dictionary]`: `[{key, men}]`, Ruling 2; count <= 0 -> `[]`.
- `Regiments.from_counts(units: Dictionary) -> Array[Dictionary]`: split per key in the Dictionary's order.
- `Regiments.counts(regs: Array) -> Dictionary`: key to total men. `Regiments.men(regs: Array) -> int`.
- `Regiments.take_losses(regs: Array, key: String, n: int) -> void`: removes n men of `key`, from the fullest regiment
  first, one at a time; drops regiments at 0.
- `Regiments.fit(regs: Array, cap: int) -> Array`: `[field, waiting]`, regiments in order onto the field while they fit,
  the first always (Ruling 9).
**Tests:** `test_split_even` (75 -> [38, 37]; 120 -> [60, 60]; 7 -> [7]; 0 -> []), `test_size_of_overrides` (spearman 60,
a tier-3 rider 30, swarm 120, a monster 1), `test_counts_round_trip` (counts(from_counts(d)) == d for every preset's
sides), `test_take_losses_spreads` ([60, 30] minus 40 -> [25, 25]; minus all -> []), `test_fit_first_always`.
Delegation: the whole task suits `or-agent` (data and pure functions from the Rulings); the agent reviews the diff and
the override list against the roster.

- [ ] Tests red, implement, green. Selfcheck (state hashes unchanged: nothing uses it yet), notes, commit
  `feat: regiment sizes and Regiments helper`.

### Task 2: Regiments in the sim

**Files:** `sim/battle_setup.gd` (side `regiments`, `scale_units` per regiment), `sim/sim_side.gd`, `sim/sim_unit.gd`
(`rank`, `file`, `rank_face`), `sim/battle_sim.gd` (spawn by regiment, orders on whole bands, `_march`, loose exceptions),
`sim/formations.gd` (ranks, `step_up`), `game/presets.gd` if a preset needs it, tests.
**Interfaces:**
- BattleSetup side: optional `regiments: Array[Dictionary]` (`{key, men, id}`; `id` is the campaign regiment id or -1);
  without it `Regiments.from_counts(units)`. Waves keep `units` and are cut the same way when they spawn.
- `bands[b]` gains `key`, `rid` (campaign id), `goal: Vector2`, `goal_facing: Vector2`, `run: bool`, `width: int`;
  the hero keeps band -1. `BattleSim.band_of_regiment(side: int, rid: int) -> int`.
- `order_units`, `set_shape`, `halt_units`, `deploy_line`, `deploy_shape` act on the whole bands of the ids given (no
  split, no merge); `_new_band` is called only at spawn and for a summon cast. HOLD sets `goal` / `goal_facing`; the
  anchor marches (Ruling 4) in `BattleSim._march(side: int, b: int)`, once per step per band in id order.
- `Formations.step_up(sim: BattleSim, side: int, b: int) -> void`, called from `_die`.
- Loose (today's code untouched): a man on a wall-top, a ladder, stairs, `went_down`, routed, or of a band under CHARGE
  until Task 3.
**Tests (`tests/test_regiments_sim.gd`):** `test_spawn_by_regiment` ({spearman: 75} -> two bands of 38 and 37),
`test_order_moves_whole_regiment` (an order naming one man moves his band, not the other), `test_step_up` (kill a rank-1
man; within 1 s the rank-2 man of that file stands within SLOT_TOLERANCE of the dead man's slot),
`test_march_keeps_ranks` (a 60-man band ordered 40 m away: every step every man within RANK_SLACK_MAX of his slot),
`test_wheel_takes_time` (a 20-wide band turned 90 degrees: facing reached after >= 1.8 s and <= 3 s),
`test_tiny_regiments` (bands of 1, 4 and a 1-man remainder march, wheel and step up without errors),
`test_split_by_wall` (Review Focus 2), `test_same_seed_same_hash`. Siege presets keep running (selfcheck battles).
Pinned hashes re-pinned with reasons.
Delegation: no (bug-magnet core).

- [ ] Tests red, implement, green; selfcheck; screenshot of a field battle at 10 s (`tests/render_battle_shot.gd --preset=field
  --watch`) showing blocks in ranks; notes; commit `feat: regiments in the sim, ranks and march`.

### Task 3: Rigid melee and flanks

**Files:** `sim/battle_sim.gd` (`attack`, CHARGE as attack-nearest, strikes from slots, shooting regiments),
`sim/combat.gd` (`arrival_side` with `rank_face`), tests `tests/test_rigid_melee.gd`, `tests/test_morale.gd` updates.
**Interfaces:**
- `BattleSim.attack(side: int, ids: Array[int], foe_band_key: int) -> bool`: the bands of `ids` take `target` = that band
  (`band_key` value), march to it (Ruling 5 gap) and face it, following it as it moves; false if the foe band is gone.
- CHARGE: each band of the order attacks the nearest foe band (by centre), re-chosen when its target routs or dies.
- `bands[b].target: int` (a `band_key`, -1 none). A shooting band shoots men of its target band in reach, else the
  nearest foe in reach.
- `SimUnit.rank_face` set each think (Ruling 6); `Combat.arrival_side` reads it.
**Tests:** `test_flank_by_band` (a man in ranks facing his attacker still takes FLANK damage = front x FLANK_DMG),
`test_only_front_ranks_strike` (over 10 s of contact only ranks 1, and rank 2 with long reach, record hits),
`test_attack_stops_at_contact` (no foe centre behind the attacker's rank 2; front-to-front gap <= 2 m),
`test_charge_picks_regiments` (CHARGE gives every band a target band), `test_shooters_take_target_band`.
Delegation: no.

- [ ] Tests red, implement, green; selfcheck; screenshot of two lines in contact; notes; commit `feat: rigid melee, flanks by regiment`.

### Task 4: Charge impact by speed

**Files:** `sim/combat.gd` (`impact`), `sim/sim_unit.gd` (`speed_now`: metres moved last step x 30), `sim/battle_sim.gd`
(`_hit` adds the impact once per fresh charge, band shock), tests `tests/test_impact.gd`.
**Interfaces:** `Combat.impact(a: SimUnit, t: SimUnit, side: int) -> float` (Ruling 7; 0 when `charge_applies` is false).
**Tests:** `test_impact_scales_with_speed` (speed_now IMPACT_MIN -> 0, top -> dmg x IMPACT_DMG x impact),
`test_braced_front_no_impact`, `test_long_charge_kills_more` (40 riders into 60 recruits from 30 m vs from 5 m: kills in the
first 3 s after contact >= 1.5 x, seeds 1 to 3 summed; Ruling 13).
Delegation: `Combat.impact` and `test_impact_scales_with_speed` / `test_braced_front_no_impact` suit `or-agent`; the hook in
`_hit` and the battle test do not.

- [ ] Tests red, implement, green; selfcheck; notes; commit `feat: charge impact grows with speed`.

### Task 5: Band morale and mass rout

**Files:** `sim/battle_sim.gd` (`_morale_step` per band, `_shake_near` per band, `_rout` / `_rally` / `_crumble` per band,
`wavers`, `morale_marks`, `band_banners`, `morale_counts` from bands), `data/game_data.gd` (`MORALE.impact_shock`, tuned
values), tests `tests/test_band_morale.gd`, `tests/test_morale.gd` updated.
**Interfaces:** `bands[b].morale: float`, `bands[b].state: int` (0 steady, 1 wavering, 2 routing); `BattleSim.band_state(side:
int, b: int) -> int`. Men of a routing band are `routed` as today, so the view and rout running stay.
**Tests:** `test_band_routs_as_one` (morale 0 -> every man routed the same step), `test_rout_spreads` (three weak bands side by
side, rout the left one: at least two rout within 20 s; three steady bands: none), `test_hero_aura_steadies_band`,
`test_dead_crumble_as_band`, `test_band_rallies`.
Delegation: no.

- [ ] Tests red, implement, green; selfcheck; screenshot of a routing band; notes; commit `feat: regiment morale and mass rout`.

### Task 6: Reinforcements

**Files:** `sim/battle_setup.gd` (cap per side with `Regiments.fit`, `waiting` per side), `sim/battle_sim.gd`
(`waiting`, `_reinforce`, `entry_point`, `over` / `winner` count waiting, `result` counts waiting as survivors),
`campaign/campaign.gd` (`battle_setup` no longer shrinks counts past the cap; it passes the cap), tests
`tests/test_reinforcements.gd`.
**Interfaces:** `BattleSetup.waiting: Array` (per side, regiment dicts); `BattleSim.waiting(side: int) -> Array`;
`BattleSim.entry_point(side: int) -> Vector2`; event `{kind = "reinforce", side, band}`; `BattleSim.set_waiting_order(side:
int, order: Array[int])` (deployment only; indexes into the side's regiments, field and waiting together).
**Tests:** `test_fit_under_cap` (two armies of 1500 men each: 1000 per side on the field), `test_enters_when_room`
(kill 60 men; next second a waiting band of 60 spawns at the entry point), `test_entry_blocked`, `test_waiting_side_not_beaten`,
`test_small_size_keeps_regiments` (Review Focus 3), `test_result_counts_waiting`.
Delegation: none beyond Task 1's `fit`.

- [ ] Tests red, implement, green; selfcheck; notes; commit `feat: reinforcements past the battle cap`.

### Task 7: The computer commands regiments

**Files:** `sim/side_ai.gd` (`_field`, `_flank`, `_wings`, `_skirmish`, river plans, siege plans give orders per band;
targets with `BattleSim.attack`), tests `tests/test_field_ai.gd`, `tests/test_flank_ai.gd`, `tests/test_river_ai.gd` updated,
new `tests/test_regiment_ai.gd`.
**Interfaces:** consumes `attack`, `order_units`, band `target` / `state`, `waiting`.
**Tests:** `test_line_by_place` (bands formed left-to-right by class `place`), `test_riders_hit_flank` (field preset, seeds 1
to 3: at least one flank or rear melee hit by the computer's cavalry before 120 s, counted from a `hit` side tally the
test reads), `test_spears_face_riders`, `test_reserve_fills_gap` (reinforcements march to the line). The existing AI
tests pass, rewritten where they assumed loose men (say which in the notes).
Delegation: no.

- [ ] Tests red, implement, green; selfcheck; notes; commit `feat: computer commands regiments`.

### Task 8: Total War controls, engines aim where clicked

**Files:** `game/battle.gd` (picking a regiment, Shift add, box; right click move, right drag line over the selection,
right click on a foe attack, double right click run; deployment reorder of waiting regiments), `game/controls.gd`,
`sim/battle_sim.gd` (`aim`), `docs/decisions.md` (gamepad deferred list), tests `tests/test_regiment_orders.gd`.
**Interfaces:** `Battle.line_slots(men: Array[int], a: Vector2, b: Vector2) -> Array[Dictionary]` (`{anchor, facing,
width}` per regiment, side by side along a to b, widths in proportion to men, facing to the left of a->b as today's
`line_facing`); `BattleSim.aim(side: int, ids: Array[int], structure: SimUnit) -> bool` (engines of `ids` take that tower,
section or gate as their mark until it falls; `_engine_mark` honours it first); `BattleSim.set_run(side: int, ids: Array[int], on: bool)`.
**Tests:** `test_line_slots_split` (men [60, 30] over 45 m -> widths 2:1, anchors in order), `test_right_click_foe_attacks`,
`test_double_click_runs`, `test_engine_aims_clicked_section`, `test_pad_bindings_unchanged`.
Delegation: `Battle.line_slots` and `test_line_slots_split` suit `or-agent`; the input code does not.

- [ ] Tests red, implement, green; selfcheck; screenshots `--shot` (drag, attack); notes; commit `feat: Total War controls for regiments`.

### Task 9: Battle UI: card bar B, banners, waiting regiments, stat card, help

**Files:** `ui/command_bar.gd` (boxes by class with group number, one card per band, wrap rule), `ui/unit_card.gd`
(`set_regiment(men, full, morale, state)`), `ui/top_bar.gd` (waiting count), `ui/unit_stats.gd` (regiment card: men, full,
morale, impact, hill line), `ui/battle_hud.gd` (help pages: regiments, ranks, flank by the front, charge speed, rout spread,
reinforcements, controls), `view/battle_view.gd` (one banner per band, unchanged code path), tests `tests/test_card_bar.gd`.
**Interfaces:** `CommandBar.layout(cards: Array[Dictionary], width: float) -> Array[Dictionary]` (`{box, x, y, w, h}`; Claude's
wrap rule: one row while every box fits at 74 px cards, else cards shrink to 50 px and wrap inside their box).
**Tests:** `test_layout_one_row`, `test_layout_wraps_big_army` (24 regiments fit 1280 px), `test_card_shows_men_and_morale`,
`test_help_mentions_flank_front` (help text names the rule). Mockup reference: `build/shots/regi/mock_B.png` (owner's pick;
regenerate with `python3 tools/mockups/regiment_cards.py` if missing).
Delegation: `CommandBar.layout` and its two layout tests suit `or-agent`; the drawing does not.

- [ ] Tests red, implement, green; selfcheck; screenshots at 1280x800 (small army, 24 regiments, a routing card, deployment
  with waiting cards), sent to the owner; notes; commit `feat: regiment card bar and help`.

### Task 10: Variety inside a regiment

**Files:** `tools/blender/units.py` (`--variants N`: head, helmet or weapon variants per troop, `<key>_v<i>_ss.glb`),
`assets/models/`, `view/unit_renderer.gd` (variant by `id % n`, colour and size jitter from the id), test
`tests/test_unit_models.gd` (variants load, every troop has >= 1).
Delegation: no (Blender judgement). Frame-time check (Global Constraints).

- [ ] Build, test, selfcheck; close-up screenshot of a regiment; notes; commit `feat: variety inside a regiment`.

### Task 11: Battle length, exit stand-in, re-fits

**Files:** `data/game_data.gd` (pace and morale numbers), create `tests/exit_test_e.gd` (Ruling 13: `EXIT_E flank=a/12
frontal=b/12` and `EXIT_E charge_ratio=x` lines; plans scripted with `attack` / `order_units` on the same armies),
`data/campaign_data.gd` (`AUTO_*` re-fit), `docs/decisions.md` ("Regiments (phase E)": final numbers).
**Targets:** Ruling 12 battle length; Ruling 13 thresholds; `tests/auto_resolve_check.gd` AUTO >= 20/24 and AUTO_HOLDOUT >=
28/32; `tests/siege_balance.gd` walls_hold 5/5, no_walls 0/5; `tests/mage_check.gd` 3 or 4 per spell; frame time.
Delegation: no (tuning).

- [ ] Measure, tune, record; selfcheck; notes; commit `balance: regiment battles`.

### Task 12: Part 1 close (main session)

- [ ] Whole-branch review (fresh reviewer), one fix round, selfcheck on `phase-e`.
- [ ] Docs: `CLAUDE.md` (bands are regiments, new functions, tests), `docs/design.md` 10.2 / 10.5 / 16, `docs/plan.md` row E.
- [ ] Merge `phase-e` to `main`, `--import` on `main`, selfcheck on `main`, handoff in `tasks/todo.md`.

---

## Part 2: regiments in the campaign

### Task 13: Campaign state as regiments, save conversion

**Files:** `campaign/campaign_state.gd` (army `units` -> `regiments: Array[{id, key, men}]`, city `garrison` ->
`garrison_regiments`, `next_regiment`), `campaign/campaign.gd` (recruit a whole regiment at price x size, `transfer` by
regiment, `promote` a regiment, `men` / `troops` / `upkeep` / `feed` / `support` from regiments, desertion via
`take_losses`, `battle_setup` passes regiments with ids, `apply_result` per regiment id), `sim/battle_result.gd`
(`regiment_losses: Array[Dictionary]` per side, id to men lost), `campaign/auto_resolve.gd` (losses via `take_losses`),
`campaign/save_game.gd`, `data/campaign_data.gd` (`SAVE_VERSION` + 1), `tests/make_save_fixture.gd`, `tests/saves/`, tests.
**Interfaces:** `Campaign.recruit(city: int, key: String) -> bool` (one full regiment); `Campaign.transfer(army: int, rid: int,
to_army: bool) -> bool`; `Campaign.promote(city: int, rid: int, to: String) -> bool`; `CampaignState.migrate_regiments(d:
Dictionary) -> void` (older save dictionaries: every `units` / `garrison` through `Regiments.from_counts`, ids from 1).
**Tests:** `test_recruit_whole_regiment`, `test_transfer_by_regiment`, `test_promote_regiment`, `test_battle_losses_per_regiment`
(a fought battle shrinks the right regiments; a regiment at 0 is gone), `test_old_saves_become_regiments` (Review Focus 5,
every fixture), `test_upkeep_unchanged_for_same_men`. Scripted campaign runs.
Delegation: `migrate_regiments` and `test_old_saves_become_regiments` suit `or-agent`; the rest does not.

- [ ] Tests red, implement, green; new fixture; selfcheck; notes; commit `feat: campaign armies as regiments`.

### Task 14: Refill and merge

**Files:** `campaign/campaign.gd` (`refill(faction: int) -> void` in `_new_round`, Ruling 11; `merge(rid_a: int, rid_b: int) ->
bool`: same key, same place, b's men into a up to full, rest stays in b, b gone at 0), `data/campaign_data.gd`
(`REFILL_SHARE`), tests `tests/test_refill.gd`.
**Tests:** `test_refill_in_own_city` (a 30/60 regiment in a city with the hiring building -> 45 next round, gold down 15 x
price), `test_no_refill_without_building`, `test_no_refill_without_gold`, `test_merge_tops_up`, `test_merge_needs_same_key_and_place`.
Delegation: the whole task suits `or-agent`; the agent reviews and runs the scripted campaign.

- [ ] Tests red, implement, green; selfcheck; notes; commit `feat: regiments refill in towns, merge`.

### Task 15: The computer's campaign turn with regiments

**Files:** `campaign/campaign_ai.gd` (hire regiments by `_wanted` / `_needed`, merge half-empty regiments in one place,
promote a whole regiment into the thinnest choice, raise and fill armies by regiment, mage and ram caps in regiments),
tests `tests/test_campaign_ai*.gd` updated.
**Tests:** `test_ai_hires_regiments`, `test_ai_merges_half_empty`, existing AI tests green; scripted campaign seeds 1 to 3
run to their end (record turns and winner in the notes).
Delegation: no.

- [ ] Tests red, implement, green; selfcheck; notes; commit `feat: computer campaign turn with regiments`.

### Task 16: Campaign screens and the army builder with regiments

**Files:** `ui/city_screen.gd` (recruit cards show size and regiment price; garrison and army strips one card per regiment,
click moves it across; promote and merge plates per regiment), `ui/map_screen.gd` (side panel cards per regiment),
`game/campaign_scene.gd` (pre-battle and result panels per regiment with "-n"), `game/army_builder.gd` (buys regiments;
`price` over regiments), `ui/campaign_help.gd`, tests `tests/test_army_builder.gd`, `tests/test_map_clicks.gd` updated.
**Tests:** `test_city_moves_regiment_by_click`, `test_builder_buys_whole_regiments`, `test_result_panel_per_regiment`.
Delegation: `ArmyBuilder.price` over regiments with its test suits `or-agent`; the screens do not.

- [ ] Tests red, implement, green; selfcheck; campaign screenshots (`--campaign-shot`) sent to the owner; notes; commit
  `feat: campaign screens with regiments`.

### Task 17: Close (main session)

- [ ] `tests/exit_test_e.gd` and `tests/exit_test_p7.gd` on the final branch; scripted campaign seeds 1 to 3; auto-resolve.
- [ ] Whole-branch review, one fix round (mechanical fixes through `or-agent`), selfcheck.
- [ ] Docs: `CLAUDE.md`, `docs/design.md` 6.4 / 16, `docs/decisions.md`, `docs/plan.md` row E, `tasks/todo.md`.
- [ ] Merge to `main`, `--import`, selfcheck on `main`; owner task 30 (below) into `docs/owner/user_task.md`.

## Owner task text (task 30, for `docs/owner/user_task.md` at Task 17)

**30. Play regiments (phase E).** Run `tools/play.sh`. Field a battle and try: select regiments by their cards or on the
field, right-drag a line, right-click a foe regiment to attack, send riders round a flank and into a rear, charge from a
distance and from close, and watch a line break. In a campaign: recruit whole regiments, let a mauled one refill in a
town, merge two, move regiments between garrison and army by clicking their cards. Write what feels wrong, too strong,
too weak or confusing.
