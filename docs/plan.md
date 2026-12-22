# Warband: roadmap

Written 2026-11-13 from the approved design, `docs/design.md`. This is the map of all phases. Each phase gets its
own task-level plan in `docs/plans/` when it starts, because each one depends on what the previous one taught.
Phase 0 has its plan already: `docs/plans/phase-0-foundations.md`.

## How every session runs

1. Read `CLAUDE.md`, then this file's status table, then the current phase plan in `docs/plans/`.
2. If the phase has no task-level plan yet, write it first (superpowers:writing-plans), show it to the owner, and
   build only after he approves it. No building without an approved plan for the phase.
3. Route the work (model-router): the main session plans, briefs and checks; tasks go to the cheapest tier that
   fits. The tier column in each phase plan is the starting point.
4. A task is done when its tests pass and its evidence (command output, a screenshot looked at) is shown.
   Things nobody could test are listed as untested, never described as working.
5. End of session: update the status table below and `tasks/todo.md`, commit, and write what the next session
   starts with.

A phase is finished only when its **exit test** is met and the owner has played the result.

**Owner 2026-11-27: playtests and questions.** The owner plays the game properly once phase 10 (Look and sound) is
finished; until then a built phase goes on to the next without waiting for his playtest (the exit tests are checked by
Claude with tests, scripted runs and screenshots, and listed for his play then). But **at the start of every new phase,
before its plan is written, ask him the clarification questions** that would make it better (one at a time, the
brainstorming way), then write the plan.

**How tasks are run (owner's choice, 2026-11-13):** subagent per task. The main session (Opus, high effort) reads
the plan, briefs a fresh agent for each task at the tier the plan names, has a second fresh agent review the
result, and checks the evidence itself before the next task starts (superpowers:subagent-driven-development).

## Status

| Phase | State | Plan |
|---|---|---|
| 0. Foundations | **done 2026-11-14** (merged to `main`) | `docs/plans/phase-0-foundations.md` |
| 1. Thin slice | **played by the owner 2026-11-15**, merged to `main`; his fixes listed in `tasks/todo.md` | `docs/plans/phase-1-thin-slice.md` |
| 2. Sieges | **siege battles played 2026-11-15**, merged to `main`; exit test not met yet (fixes and siege rework in `tasks/todo.md`) | `docs/plans/phase-2-sieges.md` |
| Look pass (part of 10, pulled forward 2026-11-15) | **built 2026-11-15**, merged to `main`; look test done by the owner 2026-11-15 | `docs/plans/look-pass.md` |
| A. Fixes (owner's playtest list, 2026-11-16) | **built 2026-11-16**, merged to `main`; owner playtest open (`docs/owner/user_task.md`) | `docs/plans/phase-a-fixes.md` |
| B. Siege rework (2026-11-16) | **built 2026-11-17**, merged to `main`; owner playtest with task 17 (`docs/owner/user_task.md`) | `docs/plans/phase-b-siege-rework.md` |
| 3. Battle depth | **built 2026-11-17**, merged to `main`; owner playtest with tasks 17 and 19 (`docs/owner/user_task.md`) | `docs/plans/phase-3-battle-depth.md` |
| C. Owner fixes and UI pass (2026-11-17) | **built 2026-11-18**, merged to `main`; owner playtest task 21 (`docs/owner/user_task.md`) | `docs/plans/phase-c-fixes-and-ui.md` |
| 4. Owner notes (task 21) + City depth | **built and merged to `main` 2026-11-21** (Part 1 2026-11-20; Part 2 City depth and the owner's task 23 notes 2026-11-21); owner playtest task 24 | `docs/plans/phase-4-notes-and-city.md` |
| 6. Owner notes (task 25) + Map depth | **built** 2026-11-26: Part 1 merged to `main` 2026-11-23, Part 2 (Map depth) merged to `main` 2026-11-26; the owner plays phases 6 and 7 together | `docs/plans/phase-6-notes-and-map.md` |
| 7. Roster | **built 2026-11-28**, merged to `main`: Part 1 (Humans and Dead tiers, mages, siege engines, groups), Part 2 (Beasts, Cult, Mangonel with wall breaches, quick battle builder); exit test measured; owner plays phases 6 and 7 (task 29) | `docs/plans/phase-7-roster.md` |
| D. Living map (owner 2026-11-27) | **done 2026-12-15** (Part 2 heroes and camps merged to `main`, owner playtest task 34); **Part 1 built 2026-12-11**, merged to `main`: cell map with movement points and ground costs, rivers and crossings, held ground, attack orders, fog of war (the computer explores too), the 3D map view; owner playtest task 31. **Part 2 built 2026-12-14** (heroes per army with levels, skills and gear; neutral camps with loot; the computer hires, levels and raids; owner battle controls task 32 and the WASD wall bug task 33): `docs/plans/phase-d2-heroes-camps.md`, notes `phase-d2-notes.md`; garrison transfer not built (owner had not tried it) | `docs/plans/phase-d-living-map.md` (design `phase-d-living-map-design.md`, notes `phase-d-notes.md`) |
| E. Regiments (owner 2026-11-27) | **built 2026-12-06**, merged to `main`; summon fix 2026-12-09; owner playtest task 30 | `docs/plans/phase-e-regiments.md` (design `phase-e-regiments-design.md`) |
| 8. Playable factions | **built 2026-12-16**, merged to `main`: Part 1 framework (faction setup, difficulty), Part 2 the Dead (bones, fear, raising), Part 3 the Beasts (horde camps, raids, meat), Part 4 the Cult (converts), Part 5 town kits per faction, towns drawn in their owner's style, the smarter computer on Hard, auto-resolve re-fit (fear counted; SIEGE still 14/24, open); owner playtest: play each faction, try Hard | `docs/plans/phase-8-factions-design.md`, plans `phase-8-part1..5-*.md`, notes `phase-8-notes.md` |
| 9. Hero armies | **Part 1 UI overhaul built and merged to `main` 2026-12-20** (options, campaign clicks and layout, hero figures, unit pictures, battle HUD, tips); Part 2 hero armies **built and merged to `main` 2026-12-20** (exchange, wounds and death, stories; `docs/plans/phase-9-part2.md`); Part 3 (hero types 13-16, turn's battle list, calculated sieges) and the owner's notes of the evening **built 2026-12-22** (owner task 45); three playtesters next (`docs/plans/playtest-2026-12.md`) | `docs/plans/phase-9-ui.md`, `docs/plans/phase-9-part3.md` |
| 10. Look and sound | **part 1 (battle effects) MERGED to `main` 2026-12-22** (owner task 39); part 2 (animation) MERGED to `main` 2026-12-22 (owner task 40); part 3 (weather), melee at contact and the fix round MERGED to `main` 2026-12-22 (owner tasks 41, 42); part 4 (terrain and lighting) MERGED to `main` 2026-12-22 (owner task 43); parts 4b (towns), 5 (unit models), 6 (sound and music) and 7 (graphics settings) MERGED to `main` 2026-12-22 (owner task 44); the exit test is the owner playing | `docs/plans/phase-10-design.md`, `docs/plans/phase-10-part1-effects.md`, `docs/plans/phase-10-part2-animation.md` |
| 5. Research (moved after 10 by the owner, 2026-11-19) | **deferred** (owner 2026-11-27: dropped for now) | – |
| 11. Steam Deck | **dropped** (owner 2026-12-21: desktop only) | – |

Sizes below are rough guesses in work sessions (one session = one usage window), to be corrected as phases finish.

## Phase 0. Foundations

**Goal:** the battle rules run as a self-contained, tested rules engine, drawn in 3D with a free camera and the
new models, at a frame rate that is known.

**You can play:** a quick battle in 3D: a Human army against waves of the Dead, with all of today's orders,
counters, charge and terrain.

**Work:** performance measurement of drawing approaches; test runner; rules engine without any drawing, equal
for all sides, deterministic; 3D view, camera, input, HUD and order menu; models in the chosen drawing form;
removal of the 2D prototype.

**Exit test:** the owner plays a 3D quick battle on the desktop; tests and the scripted battle pass; frame rate
at 400 units is written down for the desktop.

**Depends on:** nothing. **Size:** 2 to 3 sessions. **Tiers:** mostly Sonnet (careful), Opus for the rules engine.

**Owner decisions inside it:** if the frame rate bar is missed, fewer units or simpler looks.

## Phase 1. Thin slice

**Goal:** the smallest complete game. Everything exists, nothing is deep.

**You can play:** a campaign as the Humans against the computer-played Dead on a fixed map of four cities, from
new game to win or loss in about an hour.

**Work:**
- First task: battle size (owner, 2026-11-14: 500 to 3000 units per battle, fallback about 1000). Add a battle size
  setting (one multiplier on troop counts, in the game data), add an army-against-army preset with both armies
  deployed in full at the start (how real battles start, owner 2026-11-14), run it at about 1000, 2000 and 3000 units,
  and read the frame rate on the desktop with vsync off. If B drops under 60, try approach C (`MultiMesh`, measured
  in phase 0) and lighter distant units; the measured ceiling and the chosen default go into `docs/decisions.md`.
  The game logic step and the neighbour grid are measured at the same counts.
- Campaign state: factions (person or computer), cities, armies, garrisons, gold, turn counter.
- Turn loop: city actions, army movement along roads, the computer's turn, income.
- City: keep, barracks, market, wall with gate; building takes turns and gold; recruit and promote here.
- City screen and map screen, both usable with a gamepad.
- The three battle kinds through one hand-over: the campaign gives the battle a setup, the battle gives back a
  result (who won, who survived).
- Simplest siege: the wall blocks, the gate breaks, the keep is taken. Units walk around blocked ground.
- A first city layout standing on the battlefield, built from a small kit of model pieces.
- The Dead's turn: recruit, send an army every few turns.
- Calculated result for battles the player is not in.
- Save and load. Movement by code and a handful of sounds.
- Command UI done properly (owner, 2026-11-14, after the phase 0 playtest): in command mode, select specific troops
  with the mouse (click, shift-click, drag a box) and order the selection, Total War style, beside the four group
  keys. A gamepad way to do the same is part of the work (no feature may need a mouse alone).

**Exit test:** the owner starts a campaign, plays it to a win or a loss, saves and loads along the way, and says
which part to deepen first. The order of phases 2 to 9 is then reviewed with him.

**Depends on:** 0. **Size:** 5 to 7 sessions. **Tiers:** Opus for campaign state and the battle hand-over design,
Sonnet for screens, kit models and the computer's turn.

**Owner decisions inside it:** names (game, factions); how the map and city screens should look, from mockups.

## Phase 2. Sieges

**Goal:** defending and assaulting a city feels different from a field battle.

**Work:** troops on walls with the wall-top bonuses; towers that shoot; gate strength and battering; garrison
placement before the fight; the attackers' plan (gate, then keep) and the defenders' plan (man the walls);
damage that stays on the city after the battle; siege layout per city size.

**Exit test:** the owner defends his city against a larger army and wins because of the walls, and takes an
enemy city by breaking its gate.

**Depends on:** 1. **Size:** 2 to 3 sessions.

## Phase 3. Battle depth

**Goal:** the Total War feel: armies break instead of dying to the last, and position matters.

**Work:** morale and routing, with rally and the end-of-battle rule; facing, flank and rear attacks; formation
shapes (line, shield wall, loose) in the order menu; rivers with bridges and fords, on the battlefield and as
crossings on the map; the computer using flanks and holding crossings; markers for wavering and routing groups.
Owner 2026-11-16 (after playing `main`): "AI needs to properly use tactics and formations, not just almost always
charge". So the computer side gets a field plan: it forms a battle line, keeps its archers behind the infantry and
lets them shoot before it closes, sends riders round a flank, holds good ground (a hill) when it is the weaker or the
defending side, and only charges when it has the better odds or the enemy is broken.

**Exit test:** the owner wins a battle by a flank charge that routs a larger force, and holds a bridge against one.

**Depends on:** 0 (can come before 2 if he prefers). **Size:** 3 sessions.

## Phase 4. City depth

**Goal:** the city is worth thinking about every turn.

**Work:** the full building list with levels; city sizes and building places; upkeep and farms; smithy with
armour and weapon types (armour and piercing in the hit rule); conquered cities keeping layout and damage; city
screen showing the real 3D city.

**Exit test:** two campaigns by the owner end with visibly different cities because he built differently.

**Depends on:** 1, and 2 for walls and towers. **Size:** 3 sessions.

## Phase 6. Map depth

**Goal:** every campaign is a new map, and the map is a real opponent.

**Work:** the random map generator with its guarantees (all cities reachable, room to start, factions apart);
map sizes 8, 12 and 20; terrain between cities deciding the battlefield; faction behaviour on the map (expand,
defend, pick targets, fight each other); growing pressure over time; visible enemy armies with rough strength.
From phase 3 (2026-11-17): marches limited to bridges and fords where a road crosses a river (phase 3 built river
grounds as a battle ground only, ruling 9 of its plan). Owner 2026-11-17 (task 19b): armies cannot swim; they cross a river only
at a bridge or a ford.
After this phase, saves are kept working across versions.

**Exit test:** three generated maps in a row are playable and feel different; the owner loses a city to an attack
he saw coming and could have stopped.

**Depends on:** 1. **Size:** 3 sessions.

## Phase 7. Roster

**Goal:** every faction's army is a tree of choices (owner 2026-11-27: full rosters for all four factions; the Beasts
and the Cult fight in quick battles until phase 8 makes them playable in the campaign).

**Work:** subclasses for the Humans (spearman, swordsman, axeman; bowman, crossbowman, mage; light and heavy
cavalry) with tiers and traits; choosing a subclass on promotion; command groups split by subclass, up to eight;
hero abilities as data; models for all of it from the shared builder.
Owner note 2026-11-19 (task 21): a quick battle builder: choose your army and the foe's by a gold budget (unit costs),
siege equipment and towers included.
Owner 2026-11-19: bows reach 50 to 90 m by tier (phase 4 sets hunter 50, Hexer 60, archer 75; 90 m is for a tier-3 shooter here).

**Owner 2026-11-22 (scope widened): rosters for ALL factions in this phase** (not only the Humans), and two new
classes beside infantry, ranged and cavalry:
- **Siege**: troops and engines whose job is breaking walls, gates and towers.
- **Mages**, with subclasses: **healer** (heals units), **support** (boosts the stats of units), and **damage mages**
  that differ: some make area (AoE) attacks, some single-target attacks with debuffs. Which mages a faction has, and
  how they look and work, depends on the faction.
Both classes need a place in rock-paper-scissors (`GameData.BEATS`), formation position, command group, help text and
auto-resolve weight; decided with the owner when this phase is planned. Phase 8 then makes the remaining factions
playable on top of these rosters.

**Exit test:** the owner fields two armies of the same size that play differently because of their make-up.

**Depends on:** 3 and 4 (traits use armour and morale); unlocks by buildings (research, phase 5, comes later). **Size:** 3 to 4 sessions.

## Phase D. Living map (owner 2026-11-27)

**Goal:** a campaign map that feels alive: free movement, a varied landscape, and things worth a detour.

**Work** (brainstorm notes with his words: `docs/plans/living-map-brainstorm.md`): free movement like Heroes of Might
and Magic 3 or a Total War campaign map instead of 2 road steps a turn, with the reach for the turn shown and the ground
affecting movement; colour and landscape instead of black ink on parchment, different each campaign; towns about 2 turns
apart and fewer neutral towns; neutral armies guarding places, beaten for loot; the hero levels up and wears equipment
(like Heroes 3 artifacts) that boosts him and his army (pulled forward from phase 9's neutral camps); better control for
moving troops between garrison and army; mouse-wheel scrolling. Our own names and look (genre conventions are fine,
one-to-one copies are not).

**Owner decisions inside it:** the look (painted top-down like Heroes 3, or a 3D landscape like Total War); the way to
build free movement (a real free-movement map, or a Heroes-3-like feel on top of the road net).

**Exit test:** the owner says the map feels alive: he walks his hero across it, beats a neutral army, and equips what it
dropped.

**Depends on:** 7. **Size:** not yet estimated (a large rebuild of `campaign/`, `campaign_ai.gd`, `map_gen.gd`, saves).

## Phase E. Regiments (owner 2026-11-27)

**Goal:** battles decided by tactics, as in Medieval and Rome Total War.

**Work** (notes with his words: `docs/plans/regiments-brainstorm.md`): the army is made of regiments (about 40 to 80 men,
a single figure for the hero or a special troop such as an ogre), each with its own card, banner, formation, facing and
morale; flanking and rear hits that matter; cavalry charge bonus with **charge damage growing with charge speed**; mass
routing that can collapse a line; hill advantage; no cap on regiments in an army or a garrison for now; the battle UI
redone like Total War's (a clickable card per regiment with a proper regiment icon); a little variety among the men
inside a regiment; recruiting whole regiments that refill in own towns (proposal); battle length set once regiments
exist (it was made long on 2026-11-21 and the owner now finds it long and boring without tactics).

**Exit test:** the owner wins a battle by a flank or a charge he planned, and sees a line break and run.

**Depends on:** 7 (its troop types become regiments), D (neutral armies fought as regiments). **Size:** not yet estimated.

## Phase 8. Playable factions

**Goal:** the player can choose his faction.

**Work:** the Dead completed and made playable (hero, three classes with tiers, buildings, city look, research
names, traits such as never routing); the computer playing the Humans; faction choice at campaign start; then the
Beasts, then the Cult, each complete and playable when added.

**Exit test:** the owner plays a campaign as the Dead against computer-played Humans. Then again per new faction.

**Depends on:** 7. **Size:** 3 sessions per faction, 9 or more in all. The largest phase.

## Phase 9. Hero armies

**Goal:** several armies, each with its own leader.

**Work:** more hero types as data; several field armies on the map, with split and merge; choosing which battle
to fight yourself; hero stories as data (text, choices, lasting effects); a hero being out of action for turns.

Owner 2026-11-22: **neutral camps** on some map stops (like the jungle camps in Dota or League of Legends): a neutral
army guards the stop, and beating it gives better gear for heroes. Placed on stops of the generated map (phase 6).

**Exit test:** the owner runs two armies in one campaign and meets a hero's story along the way.

**Depends on:** 6, 7. **Size:** 3 sessions.

## Phase 10. Look and sound

**Goal:** it looks and sounds like the grim world it describes.

**Work:** the model fix list in `tasks/todo.md`; more detail and wear on models; battlefield terrain with varied,
irregular shapes (not circles) and better forest, marsh and hill assets (owner 2026-11-18); real animation in the form phase
0 chose; effects (arrows, spells, dust, blood, fire, smoke): every missile modelled and flying its real path (arrows and bolts on
their arc in volleys, javelins, sling stones; every ranged siege engine's shot, the Mangonel's stone and any later engine, flying on its arc
with its hit on wall, tower, gate or men; the towers' arrows), each spell with its own missile or effect and its
hit (today: a 0.15 s straight line per hit and a ring per spell; owner asked 2026-11-29); lighting, fog and weather; the full sound set with
layered battle noise; music by situation and by faction; volume controls; a graphics settings menu (resolution,
window mode, vsync and frame cap, shadow and effect quality, render scale, quality presets), placed here because the
heavy art arrives here (owner asked 2026-11-14).

**Exit test:** the owner says a battle and his city look and sound right.

**Depends on:** rules settled (after 8). A light pass can be pulled earlier at any time. **Size:** 4 or more sessions.

**Owner decisions inside it:** where the music comes from (answered: made locally with ACE-Step, `tools/make_music.sh`).

**Design (owner answers 2026-12-22):** `docs/plans/phase-10-design.md`. Order: effects, animation, weather (affects rules), terrain, models, sound, graphics menu.

## Phase 5. Research

**Deferred (owner 2026-11-27): dropped for now; not planned or built until he brings it back.**

**Goal:** a campaign has a direction you choose.

**Work:** the research tree as data with four branches (Arms, Fortification, Command, Rule); war college and
research speed; unlocks wired into recruitment, buildings, orders and abilities; the research screen; the
computer researching.

**Exit test:** the owner can name the research path he took and what it gave him in battle.

**Depends on:** 4, 7 and 8 (a tree needs troops, buildings and factions deep enough to unlock). **Size:** 2 sessions.

**Moved by the owner 2026-11-19:** research comes after phase 10, just before the Steam Deck, because the game is
not deep enough yet for a proper research tree. Until then troops and upgrades unlock by buildings.

## Phase 11. Steam Deck

**Dropped (owner 2026-12-21): desktop only.** No Deck port, no gamepad path, no 1280x800 rule. The text below is kept
for history only.

**Goal:** it plays well on the Deck.

**Work:** export templates and a native Linux build; installing it on the Deck; gamepad polish on every screen;
text size; battery and heat sanity (no frame-rate target, owner 2026-12-21).

**Exit test:** the owner plays a full evening on the Deck without touching a keyboard.

**Depends on:** version one complete (phases 1 to 10, research included). The owner decided on 2026-11-14 that the Deck is tested
last, after everything else is done; no earlier Deck test. Owner 2026-11-16: new features get no gamepad path
before this phase (`docs/decisions.md` "Gamepad deferred to phase 11"); this phase adds it for everything listed
there. Text stays readable at 1280x800 meanwhile. **Size:** 1 to 2 sessions.

## Possible later, not scheduled

Local multiplayer, diplomacy, trade, flying units. See design section 18.

## Risks, watched at every phase

| Risk | What is done about it |
|---|---|
| Frame rate on the desktop | Desktop measured in phase 0 before anything was built on a drawing approach, re-measured when unit counts or model detail rise; no Deck frame-rate target (owner, 2026-12-21) |
| The whole thing is too big to finish | Every phase ends playable. Stopping after any phase leaves a game, not a half-built engine |
| City, map and siege turn out not to be fun together | Phase 1 exists to find this out for the price of a few sessions |
| Three more factions triple the content work | Factions are data on shared rules; phase 8 can stop after any faction |
| Rules drift away from what the screens and help text say | Help text and rules change in the same task; tests name the rule they check |
| Music cannot be made here | Flagged as an owner decision in phase 10 |
