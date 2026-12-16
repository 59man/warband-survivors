# Phase 7: Roster

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development (owner's choice since 2026-11-13:
> a subagent per task at the tier in "Task order and routing", a fresh reviewer per task, the main session checks the
> evidence). Steps use checkbox (`- [ ]`) syntax.

**Goal:** every faction's army becomes a tree of choices: classes, subclasses with traits, tiers, two new classes (mages
and siege), promotion with a choice, groups up to eight, hero abilities as data; then a quick battle builder where two
armies of the same gold play differently because of what is in them (`docs/plan.md` phase 7, exit test).

**Architecture:** same layers as before (`game/` drives `campaign/`, `sim/`, `view/`; `ui/` and `view/` read only). The
sim learns three generic things, each driven by data: a class table (`GameData.CLASSES`), timed effects
(`GameData.EFFECTS`, used by hero abilities and by spells), and spells (`GameData.SPELLS`, cast by mages). Every troop
type is a block in `GameData.UNITS` plus a model from `tools/blender/units.py`. No troop, class or faction key in rule code
where a field of a data block works.

**Tech stack:** Godot 4.7, GDScript, no addons; Blender for models.

**Spec:** `docs/plan.md` phase 7 (with the owner's 2026-11-19 and 2026-11-22 additions), `docs/design.md` 9, 10.4, 10.5,
the owner's words under tasks 21, 25 and 26 in `docs/owner/user_task_finished.md` / `docs/owner/user_task.md`.

The owner's words (2026-11-22): "the next phase we will create roster for all factions and there should be other classes
which will be siege and mages; mages could have subclasses like healer which would heal units and then support which would
boost stats of units, then the normal damage mage which could be different in that some are creating aoe attacks or
individual attacks with debuffs, also dependable on factions". 2026-11-19: a quick battle builder by gold budget, "siege
equipment and towers included"; bows 50 to 90 m by tier.

**Approval:** the owner asked (task 27, 2026-11-24) to give feedback on phases 6 and 7 together, so this phase is built
**without an approval stop**. The Rulings below stand unless he vetoes one in owner task 28 (text at the end of this plan,
for the main session to paste into `docs/owner/user_task.md`).

## Global Constraints

- Layers as in `CLAUDE.md`; the sim stays on a flat 2D plane, deterministic from the seed, fixed 30 Hz step. Effects and
  spells are applied in unit id order; no Dictionary iteration decides an outcome.
- Balance only in `data/` (`GameData`, `CampaignData`). A new troop is a `GameData.UNITS` block; a new spell an
  `GameData.SPELLS` block; a new ability an `GameData.ABILITIES` block. Rule code asks fields (`cls`, `sub`, `spell`,
  `engine`, `brace`, `shield`, `vs`, `gate_mult` ...), never keys.
- No "player"/"enemy" kinds: every rule applies to every side; the computer plays every class (mages and engines too) as
  attacker and defender. `tools/blender/units.py` keeps its existing `side` argument (preview colour only); new models pass
  the values the old ones use.
- Help pages (`BattleHud.help_pages()` / `help_tables()`, `ui/campaign_help.gd`) change in the same commit as their rule.
  Every `SPELLS` and `ABILITIES` entry has a `desc` the help page and the stat panel read (as `TERRAIN.desc`), kept in step
  with its numbers.
- New controls are mouse and keyboard only, each listed under "Gamepad deferred to phase 11" in `docs/decisions.md`;
  existing pad bindings keep working (D-pad selects slots 1 to 4 as now). No key labels in visible text
  (`tests/test_no_key_hints.gd`); tooltips may.
- Text 18 px or more at 1280x800; style guide `docs/plans/ui-design-pass.md`.
- Saves: no campaign state field changes are planned (new troop and building keys in existing dictionaries load as they
  are). A task that changes the state's shape bumps `CampaignData.SAVE_VERSION` and adds a fixture
  (`tests/make_save_fixture.gd`); `tests/test_save_versions.gd` stays green.
- Before Task 1 record in `docs/plans/phase-7-notes.md`: `tests/scripted_battle.gd -- --preset=field --seed=1 --size=1.99
  --profile` step_avg; mirror / field / siege / defence durations (size 1, seed 1); `tests/auto_resolve_check.gd`;
  `tests/siege_balance.gd`; `tests/scripted_campaign.gd -- --seed=1` and `-- --seed=1 --size=medium --map-seed=1`;
  `BattleSim.state_hash()` after 600 steps of every preset at seed 1 (Task 1's equality test reads these).
- **Frame time:** no task adds more than 10 % to step_avg of the field profile line above. From Task 4 on the same limit
  holds for `--preset=roster --seed=1 --size=1.99 --profile` (baseline taken when Task 4 creates the preset).
- `tests/auto_resolve_check.gd` stays at AUTO >= 20/24 and AUTO_HOLDOUT >= 28/32 (AUTO_SIEGE missed since the battle pace;
  a task that improves it says so); `tests/siege_balance.gd` walls_hold 5/5 and no_walls 0/5. A task that changes fought
  results runs both and re-fits `CampaignData.AUTO_*` when a target fails.
- `tools/selfcheck.sh` exit 0 at the end of every task (`tools/selfcheck_logged.sh` + `tools/wait_log.sh`, CLAUDE.md
  "Agents"); anything visible gets a 1280x800 screenshot, looked at by the main session.
- Branch `phase-7`, worktree `.claude/worktrees/phase-7`; parallel model tasks in their own worktrees
  (`.claude/worktrees/p7-models-h`, `p7-models-d`), merged into `phase-7` by the main session. Never touch the main
  checkout. The plan and its amendments also on `main` (owner reads main). `docs/plans/phase-7-notes.md` records per task
  what differs from this plan.

## Rulings (planner; the owner may change any of them under task 28)

Numbers are starting values. Where a ruling gives a measured target, the task tunes the data until the target holds and
writes the final numbers in the notes and `docs/decisions.md`.

1. **Which factions get what.** **Owner 2026-11-27 (veto of the first ruling): full rosters for ALL four factions in
   this phase**, at the same depth as the Humans (subclasses, tiers by promotion with a choice, two mages), keeping each
   faction's gaps (`docs/design.md` 9): the Beasts have no siege (they break a line with brutes and charges), the Cult no
   cavalry. The Humans (The Lantern Holds) and the Dead (The Hollow Host) get theirs in Part 1; the Beasts (**The
   Briarhorn Kin**) and the Cult (**The Sallow Covenant**) in Part 2 (Ruling 1b). The Beasts and the Cult still enter
   `GameData.FACTIONS` with `campaign = false` (owner 2026-11-27: quick battles and the builder only until phase 8 gives
   them a hero, buildings, a home start (`CampaignData.HOME`) and research names); the generator, the "You play" list and
   rivals skip them. Their troops carry `recruit` lists already, so phase 8 only adds the buildings.
1b. **The Beasts' and the Cult's rosters** (Part 2). **Owner 2026-11-27: the other factions must differ from the Humans
   and the Dead in the roster itself, not only in names**: "the beasts don't have mages but they have centaurs and so on";
   "the cult have summoning mages which could summon creatures, demons, on the battlefield". Numbers are starting points
   by analogy with Ruling 8; Task 13 / 13d tune them (`mage_check.gd`, `starters` preset). Names ours; the owner may rename.

   **The Beasts (The Briarhorn Kin): no mages, no siege.** Fast hybrids and monsters that hit hard and break when a charge
   fails (low morale). Centaurs take the place of both archers and riders.

   | Key | Name | Class / sub | Tier | From | hp | dmg | s/hit | reach | speed | armour / pierce | charge | morale | Hire | Traits |
   |---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
   | brute | Tusk Brute | inf / beast | 1 | - | 90 | 12 | 0.9 | 1.5 | 9.5 | 0 / 0 | 1.8 | 35 | 25, up 35 | next: gorehorn, bramblehide |
   | gorehorn | Gorehorn | inf / shock | 2 | brute | 140 | 18 | 0.85 | 1.6 | 10.5 | 0 / 0 | 2.4 | 45 | - | the only infantry with a rider's charge; vs inf 1.2 |
   | bramblehide | Bramblehide | inf / guard | 2 | brute | 160 | 12 | 0.8 | 1.8 | 9.0 | 2 / 0 | 1.4 | 50 | - | brace, vs cav 1.25 |
   | colossus | Horned Colossus | inf / monster | - | - | 1800 | 60 | 1.5 | 2.5 | 8.0 | 2 / 2 | 2.5 | 70 | 300, batch 1 | one huge creature (radius 1.6, about 20 men's health); hits up to 3 foes in front per blow (`cleave` 3) |
   | centaur | Centaur Skirmisher | cav / centaur | 1 | - | 80 | 12 | 2.5 | 35 | 16.0 | 0 / 1 | 2.0 | 40 | 45, up 60 | mounted shooter (javelins, flat): shoots and moves at horse speed; next: centaur_lancer, centaur_bow |
   | centaur_lancer | Centaur Lancer | cav / heavy | 2 | centaur | 130 | 20 | 0.7 | 1.8 | 15.0 | 1 / 1 | 3.0 | 50 | up 80 | melee only; next: stampede_lord |
   | centaur_bow | Centaur Bowman | cav / centaur | 2 | centaur | 90 | 12 | 3.0 | 65 | 16.0 | 0 / 0 | 1.8 | 45 | - | mounted shooter (bow, arc) |
   | stampede_lord | Stampede Lord | cav / heavy | 3 | centaur_lancer | 190 | 26 | 0.7 | 1.8 | 14.5 | 2 / 1 | 3.3 | 60 | - | - |
   | war_hound | War-Hound | cav / pack | 1 | - | 35 | 8 | 0.5 | 1.0 | 19.0 | 0 / 0 | 1.6 | 30 | 12 | cheap fast packs; vs rng 1.4, vs mage 1.4 |
   | horn_caller | Horn-Caller | inf / horn | - | - | 70 | 8 | 10.0 | 25 | 9.5 | 0 / 0 | 1.3 | 45 | 70, batch 2 | not a mage: blows `war_horn` (the old war_drum: own troops in 10 m get frenzy, speed x1.2, damage x1.15, 8 s) |

   Hired: `[["brute", "war_hound"], ["centaur"], ["horn_caller"], ["colossus"]]`. The Horn-Caller stays (owner 2026-11-27:
   "yes keep the horn caller").

   **The Cult (The Sallow Covenant): no cavalry, magic-heavy.** Weak, fanatical foot (high morale, fragile up close)
   carried by many priests, among them **summoners** who call demons onto the field.

   | Key | Name | Class / sub | Tier | From | hp | dmg | s/hit | reach | speed | armour / pierce | charge | morale | Hire | Traits |
   |---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
   | zealot | Zealot | inf / fanatic | 1 | - | 55 | 14 | 0.6 | 1.5 | 10.0 | 0 / 0 | 1.4 | 80 | 25, up 35 | next: flagellant, ashguard |
   | flagellant | Flagellant | inf / fanatic | 2 | zealot | 80 | 20 | 0.55 | 1.5 | 10.0 | 0 / 0 | 1.5 | 95 | up 60 | vs inf 1.2; next: pyre_warden |
   | ashguard | Ashguard | inf / sword | 2 | zealot | 95 | 14 | 0.7 | 1.5 | 9.5 | 1 / 0 | 1.3 | 75 | - | shield |
   | pyre_warden | Pyre Warden | inf / fanatic | 3 | flagellant | 110 | 24 | 0.55 | 1.6 | 10.0 | 1 / 1 | 1.6 | 100 | - | vs inf 1.2 |
   | slinger | Ash Slinger | rng / sling | 1 | - | 30 | 8 | 2.5 | 45 | 9.0 | 0 / 0 | - | 40 | 18, up 30 | arc; next: penitent_xbow |
   | penitent_xbow | Penitent Crossbow | rng / crossbow | 2 | slinger | 45 | 20 | 4.5 | 60 | 8.5 | 0 / 2 | - | 50 | - | flat |
   | pyre_priest | Pyre Priest | mage / area | - | - | 35 | 12 | 7.0 | 40 | 8.0 | 0 / 0 | - | 60 | 90, batch 2 | spell ash_storm (burns own men too) |
   | veiled_seer | Veiled Seer | mage / curse | - | - | 30 | 10 | 5.0 | 45 | 8.0 | 0 / 0 | - | 50 | 80, batch 2 | spell blind |
   | ember_mother | Ember Mother | mage / healer | - | - | 35 | 25 | 3.0 | 25 | 8.0 | 0 / 0 | - | 60 | 80, batch 2 | spell ember_mend: heals as mend, but each heal takes half its amount from the nearest own Zealot-line troop (a sacrifice) |
   | fiend_caller | Fiend-Caller | mage / summoner | - | - | 35 | 0 | 15.0 | 30 | 8.0 | 0 / 0 | - | 55 | 100, batch 2 | spell call_fiends: 4 Ash Fiends beside it, at most 8 of its own alive |
   | horror_binder | Horror-Binder | mage / summoner | - | - | 40 | 0 | 30.0 | 30 | 8.0 | 0 / 0 | - | 60 | 200, batch 1 | spell bind_horror: one Bound Horror, once per battle (`uses` 1) |
   | ash_fiend | Ash Fiend | inf / demon | - | - | 45 | 12 | 0.6 | 1.2 | 12.0 | 0 / 0 | 1.6 | - | never hired | summoned; crumbles (never routs) |
   | bound_horror | Bound Horror | inf / demon | - | - | 1500 | 50 | 1.4 | 2.4 | 9.0 | 1 / 2 | 2.4 | - | never hired | summoned; one huge demon, `cleave` 3, crumbles |
   | martyr_ram | Martyr Ram | siege / engine | - | - | 300 | (as ram) | 3.0 | 2.0 | 3.5 | 2 / 0 | - | - | 130, batch 1 | engine |

   Hired: `[["zealot", "slinger"], ["pyre_priest", "veiled_seer", "ember_mother"], ["fiend_caller", "horror_binder"],
   ["martyr_ram"]]`.

   **New rules this needs** (Task 13 / 13d, each with tests): a **mounted shooter** (a `cav` troop with a bow or javelins
   shoots like `rng` and moves like `cav`; the plan's "Later: horse archers" comes in here); **`cleave`** (a blow hits up to
   N foes in front); **summon spells** (`kind = "summon"`, `unit`, `count`, `max_alive`, `uses`): summoned troops appear
   beside the caster on its side, carry `summoned = true`, never join an army after the battle, never count as losses or
   for auto-resolve, and a side with only summoned troops (and engines) left is beaten, its demons vanish; **sacrifice
   heal** (ember_mend). The computer: summoners cast when foes are within 60 m; the Colossus and the Horror go with the
   infantry. The Dead and the Humans stay as built.
2. **The Charger and the Hexer stay with the Dead.** `docs/design.md` 9's table once listed them as the Beasts' and the
   Cult's first units, but their models are a dead warhorse and a hooded corpse-witch, and the presets, the auto-resolve
   fits and every save hold them as the Dead's. The design table is corrected in the close.
3. **Classes as data.** `GameData.CLASSES` replaces the class literals that position and group troops:

   | Class | Name | Place | Follow offset | Default slot | On walls (`DEFAULT_POSTS`) | Climbs ladders |
   |---|---|---|---|---|---|---|
   | `inf` | Infantry | front | 3.5 | 1 | gate | yes |
   | `rng` | Ranged | back | -3.0 | 2 | walls | no |
   | `cav` | Cavalry | flank | 0, flank | 3 | keep | no |
   | `mage` | Mages | back, `AI_MAGE_BEHIND` 4 m behind the ranged | -7.0 | 5 | walls | no |
   | `siege` | Siege | rear, `AI_SIEGE_BEHIND` 12 m behind the line | -12.0 | 6 | keep | no |

   `GROUPS`, `GROUP_NAMES`, `FORMATION`, `DEFAULT_POSTS`, `WALL_GROUPS`, `STAIR_GROUPS`, `CLIMB_GROUPS` are built from it.
   `SideAI` positions groups by `place` (front / back / flank / rear), so mages stand with the ranged and engines behind.
   The three old classes behave exactly as now: Task 1 must leave every preset's `state_hash` after 600 steps unchanged.
4. **Rock-paper-scissors.** `BEATS` becomes a list per class: infantry beats cavalry; cavalry beats ranged, mages and
   siege; ranged beats infantry; mages and siege beat nobody (x1.5 with the advantage, x0.7 against your counter, as now).
   Why: mages and engines are soft targets that riders hunt (Total War), and the triangle stays the one table to learn.
   **Spells ignore class counters and armour** (magic is its own thing; it is why mages break armoured elites), but take
   terrain and shape protection against arrows (forest halves, loose x0.6, shield wall from the front).
5. **Subclasses and traits.** A troop's `sub` names its job; one or two trait fields sharpen the triangle (no second table):
   `brace` (spears: braced against a charge into its front also while walking, not only standing), `shield` (arrows into
   its front x0.6, as the shield wall's protection), `vs = { class: multiplier }` (extra damage against a class: spears
   x1.25 against cavalry, swords x1.2 against infantry, light riders x1.3 against ranged and mages), `pierce` / `armour`
   (0 to 3, the existing rule, now per troop on top of the smithy), `arc = false` (flat shot: cannot shoot over a wall
   from the ground). The Spearman gains `brace` and `vs cav 1.25` (today's six types otherwise keep their stats; Task 3
   measures the change).
6. **Tiers.** Tier 1 is hired; tier 2 and 3 come only by promotion. Promotion to tier `t` needs barracks level `t`
   (barracks gets a level 3: 500 gold, 4 turns, "Promote to veteran troops", so tier 3 needs keep level 3).
   `PROMOTE_BARRACKS` goes; the target's `tier` decides. Bows by tier (owner 2026-11-19): hunter 50 m, crossbow 60 m,
   Hexer 60 m, archer and gravebow 75 m, longbow 90 m; thrown weapons and slings (Part 2) reach less than any bow.
7. **Promotion with a choice** (Mount & Blade): `next` becomes a list of keys. The town's garrison card shows one
   Promote plate per choice (target's name, price in the tooltip as now); the price is the source's `up`, the same for
   each choice. `Campaign.promote(city, key, count, to)`. The computer promotes too (today it never does): after hiring,
   with gold above `AI.promote_keep` (300), at its muster city, into the choice with the fewest men in the faction, so its
   army stays mixed. `Campaign.unit_value` finds the parent through the lists.
8. **The Humans' roster** (base numbers; in battle hp x `TROOP_HP_SCALE`, damage x `TROOP_DMG_SCALE` as every unit):

   | Key | Name | Class / sub | Tier | From (up) | hp | dmg | s/hit | reach | speed | armour / pierce | charge | morale | Hire | Traits |
   |---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
   | recruit | Recruit | inf / levy | 1 | - | 70 | 8 | 0.8 | 1.5 | 8.75 | 0 / 0 | 1.3 | 45 | 20, barracks 1, up 30 | next: spearman, swordsman |
   | spearman | Spearman | inf / spear | 2 | recruit | 130 | 15 | 0.75 | 2.0 | 8.75 | 0 / 0 | 1.4 | 65 | up 50 | brace, vs cav 1.25; next: halberdier |
   | swordsman | Swordsman | inf / sword | 2 | recruit | 120 | 16 | 0.7 | 1.5 | 8.75 | 1 / 0 | 1.4 | 65 | - | shield, vs inf 1.2 |
   | halberdier | Halberdier | inf / spear | 3 | spearman | 150 | 20 | 0.9 | 2.4 | 8.25 | 1 / 2 | 1.3 | 75 | - | brace, vs cav 1.25 |
   | hunter | Hunter | rng / bow | 1 | - | 35 | 7 | 3.3 | 50 | 8.75 | 0 / 0 | - | 35 | 25, range 1, up 35 | arc; next: archer, crossbowman |
   | archer | Archer | rng / bow | 2 | hunter | 50 | 13 | 3.0 | 75 | 8.75 | 0 / 0 | - | 45 | up 50 | arc; next: longbowman |
   | crossbowman | Crossbowman | rng / crossbow | 2 | hunter | 60 | 22 | 4.5 | 60 | 8.5 | 1 / 2 | - | 50 | - | flat |
   | longbowman | Longbowman | rng / bow | 3 | archer | 60 | 15 | 3.0 | 90 | 8.75 | 0 / 1 | - | 55 | - | arc |
   | squire | Squire | cav / horse | 1 | - | 60 | 10 | 0.6 | 1.5 | 14.0 | 0 / 0 | 2.2 | 45 | 30, stable 2, up 40 | next: rider, outrider |
   | rider | Rider | cav / heavy | 2 | squire | 100 | 17 | 0.5 | 1.6 | 15.5 | 0 / 0 | 2.6 | 60 | up 60 | next: knight |
   | outrider | Outrider | cav / light | 2 | squire | 75 | 12 | 0.5 | 1.5 | 18.0 | 0 / 0 | 2.0 | 50 | - | vs rng 1.3, vs mage 1.3 |
   | knight | Knight | cav / heavy | 3 | rider | 140 | 22 | 0.5 | 1.6 | 14.0 | 3 / 1 | 2.8 | 80 | - | - |
   | lamp_sister | Lamp Sister | mage / healer | - | - | 40 | 20 | 2.0 | 25 | 8.0 | 0 / 0 | - | 40 | 60, sanctum 1, batch 2 | spell mend |
   | chaplain | Lantern Chaplain | mage / support | - | - | 45 | 0 | 8.0 | 25 | 8.0 | 1 / 0 | - | 60 | 90, sanctum 2, batch 2 | spell steadfast |
   | ram | Ram | siege / engine | - | - | 400 | (Ruling 12) | 3.0 | 2.0 | 3.5 | 3 / 0 | - | - | 150, workshop 1, batch 1 | engine |
   | mangonel | Mangonel | siege / engine | - | - | 200 | (Ruling 13) | 8.0 | 120 | 3.0 | 1 / 0 | - | - | 250, workshop 2, batch 1 | engine (Part 2) |

   Upkeep per 10 troops: tier 1 and 2 as today's class (inf 0.8, rng 1.0, cav 1.2), tier 3 x1.5, mages 6, ram 15,
   mangonel 20. `food`: engines 4, the rest 1. Mages keep melee damage `melee_dmg` 2 (a dagger), `min_reach` 4 as bows.
   Hired lists (`FACTIONS.humans.recruits`): `[["recruit", "hunter"], ["squire"], ["lamp_sister", "chaplain"], ["ram",
   "mangonel"]]`. Why this shape: one clear job per type (stop horse, hold against foot, shoot far, pierce armour, hunt
   shooters, break the line, mend, steady, break gates), Bannerlord's tree of two choices per tier 1 troop, few enough to
   model in a task.
9. **The Dead's roster** (many cheap, never rout: every block keeps `breaks = "crumble"`; no tier 3 and no hero until
   phase 8):

   | Key | Name | Class / sub | Tier | From (up) | hp | dmg | s/hit | reach | speed | armour / pierce | charge | morale | Hire | Traits |
   |---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
   | swarm | Ghoul | inf / horde | 1 | - | 18 | 4 | 0.8 | 1.0 | 4.75 | 0 / 0 | - | 40 | 8, barracks 1, up 12 | next: ossuary_guard |
   | ossuary_guard | Ossuary Guard | inf / sword | 2 | swarm | 60 | 9 | 0.9 | 1.5 | 4.5 | 2 / 0 | 1.2 | 50 | - | shield |
   | shooter | Hexer | rng / bolt | 1 | - | 26 | 6 | 3.0 | 60 | 4.5 | 0 / 0 | - | 30 | 20, range 1, up 25 | flat; next: gravebow |
   | gravebow | Gravebow | rng / bow | 2 | shooter | 35 | 11 | 3.0 | 75 | 4.5 | 1 / 0 | - | 35 | - | arc |
   | charger | Charger | cav / beast | 1 | - | 50 | 14 | 1.0 | 1.2 | 10.75 | 0 / 0 | 2.0 | 50 | 30, stable 2, up 40 | breaks_walls; next: barrow_rider |
   | barrow_rider | Barrow Rider | cav / heavy | 2 | charger | 110 | 18 | 0.8 | 1.6 | 10.5 | 2 / 1 | 2.4 | 60 | - | - |
   | corpse_candle | Corpse-Candle | mage / area | - | - | 30 | 20 | 6.0 | 40 | 4.5 | 0 / 0 | - | 40 | 90, sanctum 1, batch 2 | spell grave_fire |
   | rot_cantor | Rot Cantor | mage / curse | - | - | 30 | 25 | 5.0 | 45 | 4.5 | 0 / 0 | - | 40 | 80, sanctum 2, batch 2 | spell rot |
   | gravedigger | Gravedigger | siege / sapper | - | - | 25 | 3 | 1.0 | 1.0 | 4.75 | 0 / 0 | - | 30 | 12, workshop 1 | gate_mult 6, ladder_work 3 |

   Upkeep: as the Humans' table by class (ghoul and gravedigger 0.3, ossuary guard 0.6), mages 6. `food` 0.25 for every
   Dead foot troop (as the Ghoul), 1 for the rest. Hired lists: `[["swarm", "shooter"], ["charger"], ["corpse_candle",
   "rot_cantor"], ["gravedigger"]]`.
10. **Mages in the sim.** A mage is a troop with `spell` (a `GameData.SPELLS` key). Its `dmg` is its spell's power (damage
    for a hurting spell, hit points for a heal, unused by a support spell) and goes through `dmg_of` like every damage, so
    the battle pace scales spells too. It casts every `attack_time` when its spell has a target within `reach`, instantly
    (as arrows land), in its own think, from its slot under Hold (as ranged) and with the hero under Follow. Under Charge,
    a mage whose spell hurts walks to the nearest foe until it is in reach (as ranged); a healer or support mage walks
    to half its reach of the own troop nearest a foe (it follows the fight, it never charges). Spells (data in
    `GameData.SPELLS`):

    | Spell | Who | Target | Shape | Effect | Starting numbers |
    |---|---|---|---|---|---|
    | mend (healer) | Lamp Sister | the `targets` 3 own troops in reach with the lowest health share under 0.95 (the Captain too; never the dead, a structure or an engine) | one each | + power hit points each, never above max | 2 s, reach 25 |
    | steadfast (support) | Lantern Chaplain | the own troop in reach nearest a foe | circle `radius` 8 m round it, own troops | effect steadfast: armour +1, morale losses x0.5, 8 s | 8 s, reach 25 |
    | grave_fire (area) | Corpse-Candle | the nearest foe in reach | circle 3.5 m round it, everyone | power damage each; own troops x `friendly` 0.5; morale -3 to each foe hit | 6 s, reach 40 |
    | rot (curse) | Rot Cantor | the foe in reach with the most max health (the Captain first), skipping one already rotting | one | power damage + effect rot: damage dealt x0.75, damage taken x1.25, 12 s | 5 s, reach 45 |
    | war_drum (support, Part 2) | Drum-Shaman (Beasts) | as steadfast | circle 10 m | effect frenzy: speed x1.2, damage x1.15, 8 s | 8 s, reach 25 |
    | ash_storm (area, Part 2) | Pyre Priest (Cult) | as grave_fire | circle 5 m, everyone | power damage each; own troops x `friendly` 1.0 (the Cult burns its own) | 7 s, reach 40 |
    | blind (curse, Part 2) | Veiled Seer (Cult) | the nearest foe ranged troop or mage in reach, else the nearest foe | one | effect blind: reach x0.6, attack time x1.5, 10 s | 5 s, reach 45 |

    Per faction (the owner's "dependable on factions"): the Humans heal and steady, the Dead burn and curse elites, the
    Beasts drive a charge, the Cult burns everything and blinds shooters. An area spell is skipped (the mage waits 0.5 s)
    when the circle holds at least as many own troops as foes; a blast hits only units on the same level as its centre
    (wall-top or ground). Spell hits are "ranged" for terrain and shape protection (Ruling 4), never flank or rear. Each
    cast is a sim event `{kind = "spell", spell, at, radius, side}`; the view draws a short expanding ring in the spell's
    `colour` (0.6 s) and the target's banner flashes; real spell effects wait for phase 10.
    **Balance target** (Task 4, `tests/mage_check.gd`, 5 seeds, field, every side computer-played): an army of N spearmen
    plus mages against spearmen of the same gold wins **3 or 4 of 5** for each mage type (a mage pays for itself, it is not
    a must-buy); area against a Ghoul swarm and curse against knights are the matchups. Counters (help page): cavalry
    (x1.5 and they are soft), loose formation and forest against area spells, keeping the Captain back against curses.
11. **Effects and hero abilities as data.** `GameData.EFFECTS[k] = { time, attack_speed, dmg, dmg_taken, armour, speed,
    reach, morale_loss }` (absent = no change); a unit carries its live effects (one entry per kind, re-applying refreshes
    the time, different kinds multiply). The sim ticks only units that carry one (`_fx_units`, id order). The war cry
    becomes `ABILITIES.war_cry = { name, icon, radius 20, wait 20, effect "war_cry", desc }` with `EFFECTS.war_cry =
    { time 5, attack_speed 2.0 }` (today's numbers, so `state_hash` stays equal), the hero block gets `abilities =
    ["war_cry"]`, `use_ability(side, k := 0)`, one wait per ability. The command bar's ability plate, the top bar's glyph
    and the help page read the hero's abilities. The Captain keeps one ability; a second and more hero types are phase 9.
12. **Siege class.** Two kinds, one rule: `gate_mult` multiplies a troop's damage against a structure. An **engine**
    (`engine = true`: Ram, Part 2 Mangonel) attacks only structures, is never a target for the computer's charge planning
    (troops still hit it when it is nearest), takes `ranged_in` 0.25 of arrows (a roof), does not count as fighting (a side
    with only engines left is beaten; its engines are lost) and holds behind the line in a field battle. A **sapper**
    (Gravedigger) is a poor fighter whose blows on a gate count `gate_mult` 6 times. **Target:** one ram alone breaks a
    level 1 gate (battle hit points) in **150 to 210 s** (a 2.5 x storm without one takes about 316 s); its damage per
    hit is set from that measurement. A ram has `breaks_walls` (an army with one may assault at once on the map, as the
    Charger). A gravedigger counts `ladder_work` 3 for the campaign's ladder points (a besieging Dead army with them builds
    ladders three times faster per digger). Under Charge, siege troops go for the gate first; the computer's besieger
    sends them to the gate at once (`SideAI._attack`) and its defender treats them like any foe. In a defending garrison
    engines stay at the keep. Walls stay unbreakable this phase (breaches: Later).
    **Targets** (`tests/siege_balance.gd -- --rams=2`, new line `rams`): a 1.5 x attacker with 2 rams breaks the gate in
    **3/5 or more** within 600 s; walls_hold (no rams) stays 5/5 and no_walls 0/5.
13. **Mangonel and breakable towers** (Part 2): towers get real hit points (`BUILDINGS.towers.tower_hp` [0, 4000, 6000],
    x `GATE_HP_SCALE` in battle); a mangonel (reach 120 m, arcs, hits only structures: the gate and towers, towers first)
    breaks one tower in **90 to 150 s** alone (measured). A broken tower stops shooting; men on its block stay; the view
    drops its crown. After the battle the city's towers are whole again (lasting damage later).
14. **Buildings that hire the new classes** (each takes a building place, levels capped by the keep as all):
    `sanctum` "Sanctum" (level 1: 250 gold, 3 turns, "Hire the first mage"; level 2: 450, 4 turns, "Hire the second
    mage") and `workshop` "Siege workshop" (level 1: 200, 3 turns, "Build rams and sappers"; level 2: 400, 3 turns, "Build
    mangonels"). One building name for every faction now; faction names for buildings are phase 8. The town picture of
    each level comes from `tools/blender/buildings.py` (new `sanctum`, `workshop`, `barracks` level 3).
15. **Hiring batches.** `batch` on a unit block overrides `CampaignData.RECRUIT_BATCH` (10): mages 2, engines 1. The
    recruit card's price is `cost x batch`. The computer hires mages up to `AI.mage_share` 0.05 of its army's men and keeps
    `AI.rams` 2 engines in its muster city once it has a workshop (a besieging army takes them); it builds the sanctum and
    workshop after its hiring buildings (they enter `CampaignAI._wanted` through the units' `recruit` field, as now).
16. **Control groups, up to eight** (Bannerlord): slots 1 Infantry, 2 Ranged, 3 Cavalry, 4 All (kept: the pad's D-pad down
    and the owner's habit), 5 Mages, 6 Siege; 7, 8 and 9 start empty. So eight group slots plus All. A unit card shows only
    for a slot that has men. A new **Split** order plate on the command bar (and F11 as its key, keyboard only) splits the
    selected group by `sub` (subclass): the largest subclass keeps the slot, each other one takes the next free slot of
    7, 8, 9, then 5 and 6 when their class is absent; with no free slot the rest stays. Ctrl+N saves and N selects as now.
    Split slots follow their men (a list of ids, as a Ctrl+N group).
17. **Formation and the computer in the field.** The computer's field plan holds its mages `AI_MAGE_BEHIND` (4 m) behind
    its ranged line and its engines `AI_SIEGE_BEHIND` (12 m) behind the rear; mages charge with the rest when the plan
    charges (Ruling 10 decides how each moves). In its odds (`SideAI.power`), and in auto-resolve, a mage counts its spell's
    `ai_dps` (a field of the spell: the damage or healing a cast gives on average, divided by its time, measured in Task 4)
    with `AI_CLASS_DPS.mage` 1.0; engines count 0 in the field; sappers count as infantry.
18. **Auto-resolve.** `AUTO_CLASS_DPS` and `AUTO_FIELD_CLASS_DPS` get `mage` and `siege` weights fitted to fought
    battles; in a calculated siege each ram takes `AUTO_RAM_GATE` (start 0.25, at most 0.75 in all) of the gate's counted
    hit points. `tests/auto_resolve_check.gd` keeps its 56 setups and targets and gains a line `AUTO_ROSTER` over 8 new
    setups (a Humans mix of the new subclasses, a Humans mix with mages, a Dead mix with mages, a Dead mix of tier 2,
    each in the field and in a siege with rams or diggers): target winner right in **6/8 or more**, loss_err **<= 0.20**.
19. **Unit stats, icons, help.** The Space panel (`UnitStats.rows`) adds rows for tier, subclass, each trait (glyph +
    plain words: "Braced while walking", "Shield: arrows from the front x0.6"), the `vs` bonuses as "+N dmg vs Cavalry"
    rows, and the spell (its `desc`). At most 8 new ink glyphs (`ui/ink_icons.gd`): crossbow, halberd, lantern (healer),
    candle (support), flame (area; `flame` exists), rot-eye (curse), ram, shovel (sapper); other new types reuse a glyph
    whose silhouette fits (swordsman `sword`, longbowman `arrows`, outrider `helm`, knight `lance`, Ossuary Guard
    `shield`, Gravebow `bow`, Barrow Rider `tusks`). The battle help gets a page "Classes and mages" built from
    `CLASSES`, `BEATS`, `SPELLS[].desc` and the traits; the campaign help names the sanctum, the workshop, promotion
    choices, rams and gravediggers.
20. **Quick battle builder** (Part 2, owner 2026-11-19): a "Build armies" plate in the quick battle menu opens a screen:
    each side picks a faction (all four), who plays it (person or computer; at most one person), and spends a gold budget
    (5000 / 10000 / 20000 / 40000, default 20000, about the `field` preset's armies) on troop cards (each click buys one
    batch: 10 troops, mages 2, engines 1; right click sells one), priced at `Campaign.unit_value` (hire plus promotions),
    the gold left shown. Ground: plain, hills, forest, marsh, river, or siege. A siege prices the defender's wall
    (`BUILDINGS.wall` level costs), towers (`BUILDINGS.towers` level costs) and the attacker's ladders
    (`QUICK_LADDER_PRICE` 40 each, up to the ladder spots), all from the same budget. The Captain comes free with the
    Humans. At most `MAX_BATTLE_UNITS` men in all (buying stops there); the battle size setting does not scale a built
    battle. Mouse and keyboard only.
21. **Models.** Every new key gets `assets/models/<key>.glb` and `<key>_ss.glb` from `tools/blender/units.py`, built from
    the shared parts (`legs`, `torso`, `arm`, `kettle`, `hood`, `shield_heater`, `shield_round`, `polearm`, `bow`,
    `quiver`, `sword`, `horse`, `seat`, `skirt`, `tabard`, `hatchet`). New parts allowed only where none fits: a
    crossbow, a halberd head (as a `polearm` head kind), a lantern on a pole, a censer, a ram (beam, roof, wheels, a
    crew of two built from the foot parts) and, Part 2, a mangonel. Same scale and palette rules as the ten existing
    units; the team colour on tabard, shield or cloth so a band reads from above. A test checks every non-structure
    `UNITS` key has its `_ss.glb`.
22. **Exit test, measured** (Task 16, before the owner plays it): two Humans armies of 20000 gold from the builder,
    "Shield and shot" (swordsmen, crossbowmen, lamp sisters, a chaplain) and "Horse and bow" (knights, outriders,
    longbowmen, spearmen), each fights the same 20000-gold Dead army on plain and in forest, seeds 1 to 3, every side
    computer-played. Recorded: winner, time, survivors, routed share. If the two make-ups give the same result on both
    grounds (within 10 % in time and in survivors), the traits are too weak: the notes say so and the owner decides.

Later, not this phase: wall breaches and fire (design 10.3), horse archers, a third tier and a hero for the Dead, the Beasts
and the Cult on the campaign map with their full rosters (phase 8), spell and ability visuals and sounds (phase 10), a second
Captain ability and more hero types (phase 9), unlocks by research (phase 5), a cap on mages per army (cost limits them now).

## Review Focus

1. **Determinism** with effects and spells: same seed twice gives the same `state_hash` with mages of all four kinds and
   the war cry in one battle; effects expire in id order; a unit that dies with effects leaves `_fx_units`.
2. **Spells at the edges**: a heal never raises the dead, never passes max, never touches a structure or an engine; a blast
   at the foot of a wall does not hit the wall-top; an area mage with own troops in the circle waits; a curse with every
   target already rotting picks the next; a mage on a wall-top casts from it; a routed mage does not cast.
3. **Engines**: a battle with only engines left ends; a ram at a broken gate stops (or goes for the next structure); an
   engine in a defending garrison stays at the keep; engines never count in the field odds.
4. **Promotion choices**: old saves with tier 1 and 2 troops load and promote; `unit_value` of every type; the computer's
   choice keeps a mix; a type with an empty `next` shows no plate.
5. **Groups**: Split with no free slot; a split slot whose men all die; D-pad 1 to 4 unchanged; Ctrl+N over a default slot.
6. **Factions with `campaign = false`** never appear on a generated map, as a rival or in "You play"; the builder offers
   them.

## Task order and routing

| Task | What | Tier |
|---|---|---|
| 0 | Worktree, baselines, preset state hashes (main session) | main |
| 1 | Classes as data, BEATS lists (Rulings 3, 4) | tier-deep |
| 2 | Effects and hero abilities as data (Ruling 11) | tier-careful |
| 3 | Troop traits: brace, shield, vs, own armour, flat shots (Ruling 5) | tier-careful |
| 4 | Mages in the sim, `roster` preset, mage balance (Rulings 10, 17) | tier-deep |
| 5 | Siege class: ram, gravediggers, siege AI, campaign effects (Ruling 12) | tier-deep |
| 6 | The two rosters, buildings, tiers, promotion choice, computer hiring and promoting (Rulings 6-9, 14, 15) | tier-careful |
| 7 | Models: the Humans' new types (Ruling 21) | tier-careful |
| 8 | Models: the Dead's new types, building pictures (Rulings 14, 21) | tier-careful |
| 9 | Control groups up to eight, Split (Ruling 16) | tier-careful |
| 10 | Stat panel, icons, help pages (Ruling 19) | tier-standard |
| 11 | Auto-resolve and the computer's odds for the new classes; re-fit (Rulings 17, 18) | tier-deep |
| 12 | Part 1 close: review, docs, merge to `main` (main session) | main |
| 13 | The Beasts: data, mounted shooters, `cleave`, Horn-Caller, `starters` preset, balance (Rulings 1, 1b) | tier-deep |
| 13d | The Cult: data, summon spells, sacrifice heal, balance (Ruling 1b) | tier-deep |
| 13b | Models: the Beasts' 10 types (Ruling 1b) | tier-careful |
| 13c | Models: the Cult's 14 types incl. the two demons (Ruling 1b) | tier-careful |
| 14 | Mangonel and breakable towers (Ruling 13) | tier-deep |
| 15 | Quick battle builder (Ruling 20) | tier-careful |
| 16 | Close: exit test measured, review, docs, merge, owner play task (main session) | main |

Order: 7 and 8 touch only `tools/blender/` and `assets/` and start beside Task 1 in their own worktrees; both are merged
before Task 4 (its screenshots need the mage models). Then 1, 2, 3, 4, 5, 6 in order (each builds on the last), then 9, 10,
11 (10 and 11 may run side by side in two worktrees). Part 2: 13b and 13c (models only, own worktrees) beside 13, merged before 13's screenshots; 13, then 13d; then 14 and
15 side by side, then 16. Owner 2026-11-27: Part 2 grows by about 2 sessions (24 Beasts and Cult models instead of 8, and
new rules: mounted shooters, cleave, summoning).

Each task: tests first (red, then green), `tools/selfcheck.sh` exit 0, screenshots for anything visible, notes section,
one commit (plus review fix commits).

**Delegation:** the main session may hand a well-specified piece of a task to the OpenRouter worker `or-agent`
(model-router skill) when the note says it suits; the task's agent still owns the task, checks the piece and runs the
tests. Good for `or-agent`: data blocks copied from a table above, a small function with an exact signature and its test.
Bad: re-deriving expected values in big tests, sim rule changes, balance tuning, long prose (help, docs), design judgement.

---

## Part 1: rules and the two full rosters

### Task 0: Worktree and baselines (main session)

- [ ] `git worktree add .claude/worktrees/phase-7 -b phase-7 main`, `godot --headless --path .claude/worktrees/phase-7
  --import`; the two model worktrees from `phase-7`.
- [ ] Record the Global Constraints baselines in `docs/plans/phase-7-notes.md`, including `state_hash` after 600 steps of
  every preset at seed 1 (a 10-line throwaway script, not committed; the numbers go into Task 1's test).

### Task 1: Classes as data

**Files:** `data/game_data.gd` (`CLASSES`; `GROUPS`, `GROUP_NAMES`, `FORMATION`, `DEFAULT_POSTS`, `WALL_GROUPS`,
`STAIR_GROUPS`, `CLIMB_GROUPS` derived from it or checked against it; `BEATS` as lists; `AI_MAGE_BEHIND`, `AI_SIEGE_BEHIND`),
`sim/combat.gd` (counter by list), `sim/formations.gd`, `sim/side_ai.gd` (positions by `place`; `"inf"`/`"rng"`/`"cav"`
literals that choose a position become place lookups, the class plans keep their logic), `sim/battle_sim.gd`
(`_groups`), `game/battle.gd` (default slots from `CLASSES[].slot`), `ui/unit_stats.gd` (bonus rows loop the lists).
Interfaces: `GameData.class_of_place(place: String) -> Array[String]`; `BattleSim.place_ids(side: int, place: String) ->
Array[int]` if SideAI needs it.
Tests: `tests/test_classes.gd`: every unit's `cls` is in `CLASSES`; derived constants equal the old literals for the old
classes; `Combat.hit_multiplier` for every class pair against the table of Ruling 4; **every preset's `state_hash` after 600
steps at seed 1 equals the Task 0 value** (the refactor changes nothing for today's troops).
Delegation: no (refactor in bug-magnet files).

- [ ] Tests red, implement, green; hashes equal.
- [ ] Selfcheck, notes, commit `refactor: classes as data, counters as lists`.

### Task 2: Effects and hero abilities as data

**Files:** `data/game_data.gd` (`EFFECTS`, `ABILITIES`, hero `abilities`; `WAR_CRY_*` go, their numbers move into the
blocks), `sim/sim_unit.gd` (live effects and the cached multipliers), `sim/battle_sim.gd` (`apply_effect(u, key)`,
`_fx_units` tick, `use_ability(side, k := 0)`, one wait per ability; `_hit`, speed, reach and morale losses read the cached
multipliers), `sim/combat.gd` (`dmg`, `dmg_taken`, `armour`), `ui/command_bar.gd` and `ui/top_bar.gd` (ability plates and
glyph from the hero's `abilities`), `ui/battle_hud.gd` (help reads `ABILITIES[].desc`), `game/battle.gd`.
Interfaces: `BattleSim.apply_effect(u: SimUnit, key: String) -> void`; `BattleSim.ability_wait(side: int, k: int) -> float`.
Tests: `tests/test_effects.gd`: each effect field changes exactly its stat; refresh does not stack; two kinds multiply;
expiry on the step it is due; a dead unit leaves `_fx_units`; war cry as before (doubles attack speed for 5 s, 20 s wait,
radius 20); every preset's `state_hash` still equals Task 0's (the war cry is used in `last_stand`'s scripted run or the
test uses it explicitly at a fixed step and compares with a recorded hash from before the change).
Delegation: the `EFFECTS` / `ABILITIES` data blocks and the stat-multiplier helper with its unit test suit `or-agent`.

- [ ] Tests red, implement, green; screenshot of the command bar with the ability plate.
- [ ] Selfcheck, notes, commit `feat: effects and hero abilities as data`.

### Task 3: Troop traits

**Files:** `sim/combat.gd` (`brace` while walking, `shield` on front arrows, `vs` multipliers, per-unit `armour` and
`pierce` added to the smithy's), `sim/sim_unit.gd`, `sim/battle_sim.gd` (`arc = false` stops a ground shot over a wall as the
Hexer's bolts do now: check the existing `arc` path covers it), `data/game_data.gd` (Spearman `sub`, `brace`, `vs`; `sub`
and `tier` on all of today's types).
Tests: `tests/test_traits.gd`: a walking braced spearman takes no charge bonus from the front, a walking recruit does; a
shield halves no flank arrow and cuts a front arrow to 0.6; `vs` applies only to its class; own armour plus smithy
armour; a flat shooter on the ground does not shoot over a wall, an arcing one does. Measured before / after in the notes:
mirror, field (size 1, seeds 1 to 3) and `auto_resolve_check.gd` (the Spearman's traits move them a little; re-fit only if
a target fails).
Delegation: no.

- [ ] Tests red, implement, green; measurements in the notes.
- [ ] Selfcheck, notes, commit `feat: troop traits (brace, shield, vs, armour)`.

### Task 4: Mages in the sim

**Files:** `data/game_data.gd` (`SPELLS` mend, steadfast, grave_fire, rot with `desc`, `colour`, `ai_dps`; the four mage
blocks of Rulings 8 and 9; `EFFECTS` steadfast, rot), `sim/battle_sim.gd` (`_cast(u)`, target choice per spell, the
area level rule, the Charge movement of own-target mages, `spell` events), `sim/side_ai.gd` (mages behind the ranged; odds
count `ai_dps`), `view/battle_view.gd` (the spell ring and banner flash), `game/presets.gd` (new preset `roster`: Humans
with every Part 1 Humans type against the Dead with every Part 1 Dead type, about 1000 units at size 1, field, no siege),
`tools/selfcheck.sh` (eighth scripted battle `roster`), new `tests/mage_check.gd` (Ruling 10's balance runs; prints
`MAGE spell=... wins=N/5`).
Interfaces: `BattleSim._cast(u: SimUnit) -> bool`; `GameData.SPELLS[k] = { name, kind ("heal" | "buff" | "area" | "curse"),
targets, radius, effect, friendly, morale, colour, ai_dps, desc }`.
Tests: `tests/test_mages.gd`: mend picks the 3 most wounded in reach and caps at max; steadfast reaches only own troops in
the circle; grave_fire hits both sides in the circle (own x0.5), skips a cast with more own than foes, not the wall-top from
the ground; rot picks the Captain first and skips a rotting target; a mage casts at its `attack_time`, not faster; a routed
mage does not cast; Review Focus 1 and 2. `mage_check.gd` lines in the notes until each mage type wins 3 or 4 of 5 (data
tuned, numbers in the notes). Profile: `roster` baseline at the first green run, then field step_avg within 10 %.
Screenshots: each spell's ring in the `roster` battle (`render_battle_shot.gd --preset=roster --seconds=40`).
Delegation: the four `SPELLS` / unit blocks from the tables suit `or-agent`; the casting code does not.

- [ ] Tests red, implement, green; mage_check tuned; profile within limit; screenshots looked at.
- [ ] Selfcheck, notes, commit `feat: mages heal, steady, burn and curse`.

### Task 5: Siege class

**Files:** `data/game_data.gd` (ram and gravedigger blocks, `engine`, `gate_mult`, `ladder_work`), `sim/battle_sim.gd`
(engines hit only structures, are not fighting, are lost with their side; siege troops go for the gate first under Charge;
engines at the keep in a defending garrison), `sim/side_ai.gd` (`_attack` sends siege troops to the gate at once; field:
engines behind the rear), `campaign/campaign.gd` (`breaks_walls` from the ram, `ladder_work` in the ladder points),
`tests/siege_balance.gd` (`--rams=N`, line `rams`), help.
Tests: `tests/test_siege_class.gd`: a ram ignores a man beside it and hits the gate; one ram alone breaks a level 1 gate in
150 to 210 s (measured, the damage set from it); a battle with only engines left ends; a gravedigger's gate blow is 6 x its
blow on a man; an army with a ram may assault at once; ladder points with diggers; Review Focus 3. `siege_balance.gd`
walls_hold 5/5, no_walls 0/5, rams >= 3/5 in the notes.
Delegation: the two data blocks suit `or-agent`; the rest does not.

- [ ] Tests red, implement, green; siege_balance lines; screenshot of two rams at the gate (`--preset=siege --watch`).
- [ ] Selfcheck, notes, commit `feat: siege troops and rams break gates`.

### Task 6: The two rosters, buildings, tiers, promotion choice, the computer's hiring

**Files:** `data/game_data.gd` (every remaining block of Rulings 8 and 9; `FACTIONS[].recruits`), `data/campaign_data.gd`
(`barracks` level 3, `sanctum`, `workshop`, `AI.mage_share`, `AI.rams`, `AI.promote_keep`; `PROMOTE_BARRACKS` goes),
`campaign/campaign.gd` (`promote(city, key, count, to)`, tier rule, `batch`, `unit_value` through lists),
`campaign/campaign_ai.gd` (hiring caps, promotion into the thinnest choice), `ui/city_screen.gd` (one Promote plate per
choice; recruit card price x batch), `ui/campaign_help.gd`.
Tests: `tests/test_promotion.gd`: each choice promotes into its target at the source's `up`; tier 3 needs barracks 3; a
type with empty `next` has no plate; `unit_value` for every key equals hire plus the promotions on its path; the
computer's choices keep a mix (100 promotions split within 10 % between two choices); `tests/test_recruit_buildings.gd`
extended: sanctum and workshop hire their types, batches of 2 and 1; old saves (`tests/saves/`) load and play a turn.
Scripted campaign: fixed map seed 1 and medium map seed 1 run to their end without errors; lines in the notes (who wins
is the owner's call).
Delegation: the unit blocks and building levels from the tables suit `or-agent` (exact copy); the promotion code and the
computer's choices do not.

- [ ] Tests red, implement, green; screenshots: town X panel with two Promote plates, the sanctum and workshop on the plan.
- [ ] Selfcheck, notes, commit `feat: full rosters for the Humans and the Dead, promotion choice`.

### Task 7: Models: the Humans' new types

**Files:** `tools/blender/units.py` (swordsman, halberdier, crossbowman, longbowman, outrider, knight, lamp_sister,
chaplain, ram; new parts only per Ruling 21), `assets/models/<key>.glb`, `<key>_ss.glb`.
Tests: the build runs clean; `tests/test_unit_models.gd` (new): every non-structure `UNITS` key has its `_ss.glb` (it is red
until Task 6 lands the keys, so here it checks the list of Ruling 8 and 9 keys; Task 6 switches it to `UNITS`). Screenshots:
`tests/render_units_shot.gd` with the new types beside the old ones, and `--action`; looked at for scale, read from above,
team colour.
Delegation: no (Blender judgement).

- [ ] Build, look at the pictures, fix; commit `feat: models for the Humans' new troops`.

### Task 8: Models: the Dead's new types, building pictures

**Files:** `tools/blender/units.py` (ossuary_guard, gravebow, barrow_rider, corpse_candle, rot_cantor, gravedigger),
`tools/blender/buildings.py` (`sanctum` levels 0 to 2, `workshop` levels 0 to 2, `barracks` level 3), `assets/models/`,
`assets/ui/buildings/`, `ui/ink.gd` (the plan marks of the two new buildings).
Tests: as Task 7; a contact sheet of the building pictures (`montage`, as `docs/plans/phase-a-notes.md` Task 9).
Delegation: no.

- [ ] Build, look, fix; commit `feat: models for the Dead's new troops, sanctum and workshop pictures`.

### Task 9: Control groups up to eight

**Files:** `game/battle.gd` (default slots 1 to 6 from `CLASSES`, Split), `game/controls.gd` (`split` action, F11),
`ui/command_bar.gd` (cards only for slots with men, the Split plate), `ui/ink_icons.gd` (split glyph),
`ui/battle_hud.gd` (help row), `docs/decisions.md` (mouse list).
Tests: `tests/test_groups.gd`: default slots for an army with every class and with only infantry; Split of an infantry group
of three subclasses fills 7 and 8 and keeps the largest in 1; Split with no free slot; a split slot whose men die shows no
card; D-pad select 1 to 4 unchanged; Review Focus 5. Screenshot: command bar of the `roster` battle before and after Split.
Delegation: the slot-assignment function (`Battle.split_slots(groups: Dictionary, sub_counts: Dictionary) -> Dictionary`)
with its unit test suits `or-agent`.

- [ ] Tests red, implement, green; screenshots looked at.
- [ ] Selfcheck, notes, commit `feat: up to eight groups, split by subclass`.

### Task 10: Stat panel, icons, help pages

**Files:** `ui/unit_stats.gd` (tier, subclass, trait and spell rows), `ui/ink_icons.gd` (the new glyphs of Ruling 19),
`data/game_data.gd` (`icon` per new type), `ui/battle_hud.gd` ("Classes and mages" page from data), `ui/campaign_help.gd`.
Tests: `tests/test_unit_stats.gd` extended: rows for every `UNITS` key (no missing field, no "null"), trait and spell rows
present where the block has them, a `vs` row reads "+N dmg vs <class>"; `tests/test_no_key_hints.gd` green; every
`InkIcons` kind draws. Screenshots: Space on a crossbow band, on a Lamp Sister, on a Rot Cantor; the new help page; every
new glyph on one sheet (`render_ink_shot.gd`).
Delegation: no (prose and layout).

- [ ] Tests red, implement, green; screenshots looked at (18 px, nothing over the command bar).
- [ ] Selfcheck, notes, commit `feat: stats, icons and help for the new roster`.

### Task 11: Auto-resolve and the computer's odds

**Files:** `campaign/auto_resolve.gd` (mage `ai_dps`, siege weight, `AUTO_RAM_GATE`), `data/campaign_data.gd` (weights),
`data/game_data.gd` (`AI_CLASS_DPS.mage`, `.siege`), `tests/auto_resolve_check.gd` (8 roster setups, line `AUTO_ROSTER`),
`tests/auto_resolve_fit.gd` (the new weights in its grid), `docs/decisions.md` "Auto-resolve (phase 7)".
Tests: `tests/test_auto_resolve.gd` extended: a mage counts its `ai_dps`, an engine 0 in the field, rams lower the counted
gate. `auto_resolve_check.gd`: AUTO >= 20/24, AUTO_HOLDOUT >= 28/32, AUTO_ROSTER >= 6/8 with loss_err <= 0.20.
Delegation: no (fitting).

- [ ] Tests red, implement, re-fight, fit, green; the table before / after in the notes and decisions.
- [ ] Selfcheck, notes, commit `feat: auto-resolve counts mages and siege`.

### Task 12: Part 1 close (main session)

- [ ] Whole-Part-1 review (fresh reviewer, tier-deep) with Review Focus 1 to 5; one fix round with every finding.
- [ ] `CLAUDE.md` (Files: classes, effects, spells, the new tests and preset), `docs/design.md` 9 (table corrected per
  Ruling 2), 10.4 (the rosters as built), 10.5 (classes, traits, spells, hero ability), 16; `docs/decisions.md` "Roster
  (phase 7)" with the measured numbers; `docs/plan.md` status. Merge `phase-7` into `main`, `--import`, selfcheck on
  `main`.
- [ ] No owner play task yet (he plays phases 6 and 7 together after Task 16).

## Part 2: Beasts and Cult rosters, towers, the builder

### Task 13: The Beasts

**Files:** `data/game_data.gd` (`FACTIONS.beasts` with `campaign = false` and `recruits`; the Beasts' blocks of Ruling 1b;
`SPELLS.war_horn`, `EFFECTS.frenzy`; `cleave`), `sim/battle_sim.gd` (mounted shooters: a `cav` troop with a ranged
weapon shoots as `rng` and moves as `cav`; `cleave`), `sim/side_ai.gd` (centaurs on the wings, shooting first; the
Colossus with the infantry), `campaign/campaign.gd` and `game/new_campaign.gd` (skip `campaign = false` kinds),
`game/presets.gd` (dev preset `starters`: Beasts against Cult, every type, not in selfcheck), help.
Tests: every new block passes `test_classes`, `test_unit_stats`, `test_unit_models`; promotion lists resolve
(`Campaign.unit_value`); a centaur shoots while it keeps riding range; `cleave` hits at most N foes in front, never one
behind; `tests/test_generated_start.gd`: no generated campaign has a Beasts or Cult faction; `mage_check.gd` for war_horn
(3 or 4 of 5). Profile: field step_avg within 10 %. Screenshots: a `starters` battle (after 13b, 13c).
Delegation: the data blocks suit `or-agent`; the sim rules do not.

- [ ] Tests red, implement, green; balance lines in the notes.
- [ ] Selfcheck, notes, commit `feat: the Beasts' roster: centaurs, hounds, the Colossus`.

### Task 13d: The Cult

**Files:** `data/game_data.gd` (`FACTIONS.cult`, the Cult's blocks of Ruling 1b, `SPELLS` ash_storm, blind, ember_mend,
call_fiends, bind_horror, `EFFECTS.blind`), `sim/battle_sim.gd` (`summon` kind: spawn beside the caster, `max_alive`,
`uses`, `summoned` troops leave no losses and vanish when only they are left; sacrifice heal), `sim/battle_result.gd` and
`campaign/auto_resolve.gd` (summoned troops never counted), `view/battle_view.gd` (a summon ring), help.
Tests (`test_mages.gd` extended): a Fiend-Caller never has more than 8 of its own alive; the Horror-Binder casts once; a
side with only demons left is beaten; summoned troops are not in `BattleResult` losses or the army after; ember_mend takes
its share from the nearest own zealot-line troop and never kills it; same seed twice gives the same `state_hash` with
summons. `mage_check.gd` for ash_storm, blind, ember_mend, call_fiends, bind_horror (3 or 4 of 5).
Delegation: the data blocks suit `or-agent`; the summon rules do not.

- [ ] Tests red, implement, green; balance lines in the notes; summon screenshots looked at.
- [ ] Selfcheck, notes, commit `feat: the Cult's roster: priests and summoned demons`.

### Task 13b: Models: the Beasts' types

As Task 7 (`tools/blender/units.py`, `assets/models/`): 10 models, a horned hide-and-bone look; centaurs (horse body,
horned upper body), lean war-hounds, the Horned Colossus about three men tall. Contact sheet looked at. Commit
`feat: models for the Beasts`.

### Task 13c: Models: the Cult's types

As Task 7: 14 models, sallow robes, ash and fire, penitent chains; the Ash Fiend small, burning and clawed, the Bound Horror
huge and chained; the Martyr Ram a burning covered ram. Contact sheet looked at. Commit `feat: models for the Cult`.

### Task 14: Mangonel and breakable towers

**Files:** `data/game_data.gd` (mangonel block), `data/campaign_data.gd` (`towers.tower_hp`, workshop level 2 hires it),
`sim/battle_sim.gd` (towers with hit points, a broken tower stops shooting, engines with reach shoot structures, towers
first), `sim/side_ai.gd` (the besieger's mangonels hold at 0.9 x reach from the nearest tower), `view/city_view.gd`
(broken tower without its crown), `tools/blender/units.py` (mangonel model), `tests/siege_balance.gd` (`--mangonels=N`),
`campaign/auto_resolve.gd` (a mangonel lowers the counted tower damage, weight fitted), help.
Tests: `tests/test_towers.gd` extended: tower hit points from the wall level, a broken tower stops shooting and its men
stay, one mangonel alone breaks a tower in 90 to 150 s, a mangonel never shoots troops; `auto_resolve_check.gd` targets
kept. Screenshot: a siege with one broken tower (`--preset=siege --watch --focus=...`).
Delegation: no.

- [ ] Tests red, implement, green; screenshot looked at.
- [ ] Selfcheck, notes, commit `feat: mangonels break towers`.

### Task 14b: Mangonels breach walls (owner 2026-11-28, added after Task 14)

Owner: "the towers and walls also should be breakable by mangonels". His answers (2026-11-28):
- A broken wall section is a **breach**: a gap both sides walk through, like an open gate. Defenders standing on that
  section drop into the rubble, hurt but not killed.
- Only **recruitable siege units that shoot** break walls (the Mangonel now, any later engine with `engine` and a reach of
  `RANGED_REACH` or more): data, not a unit key. Rams, the Martyr Ram and the Dead's Charger keep hitting the gate only.
- Aim: in phase E (Regiments) the person clicks a tower, wall section or gate and the engines aim at it, Total War style.
  Until then the default order for person and computer alike: the nearest standing tower, then the wall section nearest
  the engine, then the gate.

**Files:** `data/campaign_data.gd` (`BUILDINGS.wall.section_hp` by wall level, like `towers.tower_hp`),
`data/game_data.gd` (`WALL_SECTION` length, `BREACH_FALL` share of hit points a dropped defender loses),
`data/city_layouts.gd` (sections along each wall line, outside the gate and tower blocks), `sim/battle_setup.gd`
(sections in `add_city`), `sim/battle_sim.gd` (sections as structures with hit points like the gate and towers; a broken
section: its cells unblocked on every nav grid as `_open_gate` does, its wall-top troops dropped beside the rubble with
`BREACH_FALL`, ladders on it removed and their climbers dropped; `_engine_mark` order above; a breach counts as an open way
for `_ladder_columns` and the Charge, the defender's gate plan covers breaches too), `campaign/auto_resolve.gd` (a
shooting engine lowers the wall's worth, weight fitted against `auto_resolve_check.gd`), `view/city_view.gd` +
`tools/blender/city.py` (`wall_broken` rubble piece), `view/battle_view.gd` / `battle_audio.gd` (`wall_break` event: dust
and the gate-break sound), help (battle help siege lines, campaign help), stat panel line of the Mangonel.
Tests (`tests/test_towers.gd` or a new `tests/test_breach.gd`): section hit points from the wall level; one mangonel
breaks a level 1 section in a measured time (write it in the notes); a path through the breach exists once it falls and
not before; a wall-top archer on the section lands on the ground alive with `BREACH_FALL` taken; a ladder on it is gone;
a ram never damages a section; the order tower -> section -> gate; the same seed twice gives the same `state_hash`.
`siege_balance.gd --mangonels=N` gains a breach time line. Screenshot: a breached wall with troops going through.
Frame time: siege preset and field limits as in Task 14.
Delegation: `section_hp` / `WALL_SECTION` data and the CityLayouts section list with its test suit `or-agent`; the sim
rules do not.

- [x] Tests red, implement, green; screenshot looked at.
- [x] Selfcheck, notes, commit `feat: mangonels breach walls` (c02d9c7, 2026-11-28).

### Task 15: Quick battle builder

**Files:** new `game/army_builder.gd` + `.tscn` (the screen), `game/quick_battle.tscn` scripts (the "Build armies"
plate), `campaign/campaign.gd` (`unit_value` used as is), `data/campaign_data.gd` (`QUICK_BUDGETS`, `QUICK_LADDER_PRICE`),
`game/presets.gd` (`Presets.built(sides, ground, siege) -> BattleSetup`), `ui/unit_card.gd` (`set_price` exists),
`docs/decisions.md` (mouse list), `tests/render_menu_shot.gd` (`--scene=army_builder`).
Interfaces: `ArmyBuilder.price(units: Dictionary) -> int` and `ArmyBuilder.siege_price(wall: int, towers: int, ladders: int)
-> int` (pure, testable); `Presets.built(...)`.
Tests: `tests/test_army_builder.gd`: price of a mix equals the sum of `unit_value` x count; a buy that would pass the
budget or `MAX_BATTLE_UNITS` is refused; batches per type; siege prices from `BUILDINGS`; `Presets.built` gives the counts
bought exactly (no battle-size scaling) and one person at most; a Beasts against Cult built battle runs 60 s headless
without errors. Screenshots: the builder empty, half spent, a siege set up.
Delegation: `price`, `siege_price` and their tests suit `or-agent`; the screen does not.

- [ ] Tests red, implement, green; screenshots looked at (18 px).
- [ ] Selfcheck, notes, commit `feat: quick battle army builder by gold`.

### Task 16: Close (main session)

- [x] Exit test measured (Ruling 22): `Presets` "shield_shot" and "horse_bow" (20000 gold each) against "dead_20k",
  plain and forest, seeds 1 to 3; the table in the notes and `docs/decisions.md`.
- [x] Whole-Part-2 review (fresh reviewer, tier-deep) with Review Focus 3 and 6; one fix round.
- [x] `CLAUDE.md`, `docs/plan.md` status, `docs/design.md` 9, 10.4, 16, `docs/decisions.md`; merge into `main`,
  `--import`, selfcheck on `main`.
- [x] Owner play task for phases 6 and 7 together in `docs/owner/user_task.md` (task 27 closes into it): the exit test (two
  armies of the same gold that play differently), the six task 27 points, the generated maps, the new roster.

---

## Owner task text (for `docs/owner/user_task.md`, written by the main session when building starts)

### 28. Phase 7 plan: Roster (being built, your veto)

You asked to give feedback on phases 6 and 7 together, so phase 7 is being built now without stopping:
`docs/plans/phase-7-roster.md`. Read the "Rulings" list when you have time; no answer means "go on". The ones that are my
guesses:

1. **Factions:** the Humans and the Dead get full rosters now. The Beasts (**The Briarhorn Kin**) and the Cult (**The
   Sallow Covenant**) get four troops each and fight in quick battles only; they join the campaign in phase 8 with a hero
   and buildings. Rename them if you like.
2. **Humans:** Recruit becomes Spearman or Swordsman (then Halberdier); Hunter becomes Archer or Crossbowman (then
   Longbowman, 90 m); Squire becomes Rider or Outrider (then Knight). Each promotion asks which.
3. **Dead:** Ghoul -> Ossuary Guard, Hexer -> Gravebow, Charger -> Barrow Rider. The Charger and the Hexer stay the Dead's.
4. **Mages:** the Humans heal (Lamp Sister) and steady (Lantern Chaplain: +1 armour, half morale loss); the Dead burn an
   area (Corpse-Candle) and curse the strongest foe, your Captain first (Rot Cantor); the Beasts drum their charge; the
   Cult burns an area that also hits its own men and blinds shooters. Spells ignore armour and class counters; cavalry
   hunts mages; loose formation and forest blunt area spells. Hired in a new **Sanctum**, 2 at a time, costly.
5. **Siege:** the Humans' **Ram** (one ram breaks a gate in about 3 minutes, an army with one assaults at once) and, later
   in the phase, the **Mangonel** that breaks towers; the Dead's **Gravediggers** batter gates and build ladders three
   times faster. Built in a new **Siege workshop**. Walls themselves stay unbreakable for now.
6. **Groups:** 1 Infantry, 2 Ranged, 3 Cavalry, 4 All (as now), 5 Mages, 6 Siege; a **Split** plate splits a selected
   group by subclass into 7, 8, 9. Eight groups at most, as in Bannerlord.
7. **Tiers:** tier 3 needs barracks level 3 (so keep level 3).
8. **Quick battle builder:** pick both factions and spend a gold budget on troops, walls, towers and ladders.

Write under **Your comments:** what to change.

**Your comments:**
