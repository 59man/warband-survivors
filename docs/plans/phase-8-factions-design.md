# Phase 8: playable factions — design

Status: design written on the owner's auto-approve (2026-12-15: "do the design, implementation and then start the
coding process"). The owner's answers (three rounds, `phase-8-owner-answers.md`) are marked **(owner)**; everything
else is Claude's ruling, listed at the end, open to his veto.

## Why

The plan's phase 8 goal: the player chooses his faction. The owner wants each faction to play differently, not a
renamed Humans tree (memory: factions distinct rosters and mechanics), and wants all three new ones done before he
plays (**owner**: all three in one go).

Success: the owner starts a campaign as the Dead, the Beasts or the Cult, and each one asks him to think about
different things: the Dead about the bones of the fallen, the Beasts about where their hordes eat and what they burn,
the Cult about the foes they beat and turn. The computer plays every faction, smarter on a harder level, never richer.

## Goals

1. **Start screen (owner).** Map size, who plays each faction (person, computer or absent), difficulty, and the
   person's starting hero (from his faction's heroes).
2. **Difficulty = a smarter computer, never more resources (owner).** Three levels change how the computer decides in
   the campaign, in battle and with its heroes.
3. **Each faction its own economy (owner: fully own economy)** with its own buildings, and its own second resource or
   rule:
   - Humans: gold and food (farms support troops), as today.
   - Dead: **bones (owner)** from the fallen of every battle and from graveyards; troops cost bones and a little gold;
     no food, no upkeep; the number of troops is capped by binding buildings.
   - Beasts: **a horde (owner)**. They hold no towns: every army carries its own camp, which grows. Gold and meat come
     from **raiding and burning (owner)** foe towns and land, and from camps; a horde eats free in foe land and from
     its meat elsewhere.
   - Cult: **converts (owner)**. Beaten foes and taken towns give converts, who join as zealots for free; gold pays
     for the rest.
4. **Dead in battle (owner):** never rout but crumble (exists: `breaks = "crumble"`), cause fear, raise the fallen.
5. **Beast sieges (owner):** the Colossus batters gates; a new rock-throwing beast breaks wall sections and kills men
   standing on them.
6. **Own 3D town kit per faction, now (owner):** Humans stone (as today); Dead black barrow stone, bone spikes,
   crypts; Beasts log palisade, totems, hide tents (their army camps); Cult dark brick, braziers, pyres, iron spikes
   **(owner: approved)**.
7. **Every faction complete:** heroes for the Beasts and the Cult (three each, like the others), a tier-3 troop per
   Dead line and a second Dead siege engine, `CampaignData.HOME` and captain names for all four.

## Non-goals

- Research (phase 5, dropped by the owner); the plan's "research names" goes with it.
- New Humans content.
- Local multiplayer play-through (the start screen allows two people already; testing it is not part of this phase).
- Hero stories, several heroes per army (phase 9).

## Anti-goals

- A difficulty that cheats: no extra gold, troops, income, sight or knowledge on any level (owner; fog rule).
- A faction that is the Humans renamed: each economy must change what the person decides each turn.
- Code branches per faction key. A faction's economy is data (`CampaignData.ECONOMY[kind]`) read by shared rules
  (`bones`, `horde`, `converts` are rule switches named in data, each rule one function that any faction could use).

## Approaches

1. **Economy rules as data switches on shared code (chosen).** Every faction has a building set and an `ECONOMY`
   block naming which rules apply (food support, bones, horde camp, converts) and their numbers. The campaign runs
   every rule for a faction whose block names it. The AI reads the same block. Fits the data-driven rule in
   CLAUDE.md, keeps one turn loop, and lets a later faction mix rules.
2. **One subclass of `Campaign` per faction.** Clear per faction, but splits the turn loop four ways and breaks the
   "computer plays every faction through one AI" rule. Rejected.
3. **Thin factions first, economies later.** Fastest, but the owner chose full economies now. Rejected.

## The design

### A. Data shape

- `CampaignData.BUILDINGS` becomes one set per faction: `BUILDINGS[kind][key]`. The structure keys `keep`, `wall`,
  `towers` stay in every set (the city layout and the siege need them), with each faction's names. Every other
  building is the faction's own, and a building's effects stay fields (`income`, `support`, `armour`, `bones`,
  `binding`, ...). Recruiting stays the unit's `recruit = {building, level}`, so a faction's troops name its own
  buildings. Code that names `barracks` for promotion reads a `promotes` field instead.
- `CampaignData.ECONOMY[kind]`: `{ food: bool, bones: {...} | {}, horde: {...} | {}, converts: {...} | {} }`. Missing
  block = Humans-like (gold and food).
- Faction state gains `bones` (Dead), `meat` (Beasts); armies gain `camp` (Beasts' horde camp record).
- SAVE_VERSION 10. Older saves are refused (as v8 was in D2).

### B. Start screen and difficulty

- The New Campaign screen lists every campaign faction with a three-way switch person / computer / absent (at least
  one present, at least two in all), the map size, the difficulty (Easy, Normal, Hard), and for each person his
  starting hero type (from `FACTIONS[kind].heroes`).
- Difficulty is stored in the state; `CampaignData.AI_LEVELS[level]` holds only decision knobs (no resource
  numbers): Normal is today's computer. Hard adds: gathering two armies before striking a strong target, choosing the
  weakest seen town, sending help to a threatened own town, building by a fuller plan; in battle keeping a reserve,
  flanking with every rider band and focusing fire of ranged bands on one target, using mages and abilities at the
  best moment; with heroes, picking skills and gear that fit its army's classes and pulling a high-level hero back from
  bad odds. Easy turns some of today's tricks off (no flank plan, attacks at worse odds, no camp raiding).
- The battle computer (`SideAI`) receives the level through `BattleSetup` (a side field, like `bonus`).

### C. The Dead: bones

- Bones: each battle gives the Dead faction bones for the fallen of both sides within its armies' battles
  (`BONES_PER_MAN`), and graveyard buildings give bones each turn. Troops cost bones (unit `bones` price) plus a small
  gold price; the Dead pay no upkeep and need no food (their sieges never starve them).
- Binding: the faction's troop count is capped by `binding` (keep plus binding buildings), the Dead's form of
  `support`; over the cap nothing new can be raised (no desertion).
- Battle: fear: a Dead band's `fear` aura takes `MORALE.fear` per second from living foe bands within `FEAR_RADIUS`
  (units whose faction's `ECONOMY` has no `bones` count as living; a unit field `undead = true` is immune). Raise the
  fallen: a band with `raise` (the Dead heroes and the Rot Cantor) turns men that die within its radius into a new
  band of the faction's `raise_key` troop (Swarm), at most `RAISE_MAX` men per battle per raiser, through the seeded
  sim rng. The raised count goes back to the campaign as a regiment.
- Content: a tier-3 troop for each of the three lines and a second siege engine (a bone catapult, the Dead's Mangonel),
  their models (Blender `units.py`).

### D. The Beasts: the horde

- No towns: a Beast faction starts with armies only. Each army carries a `camp` record: level, buildings (from the
  Beasts' set), growth points. An army that encamps (an order; it ends the army's movement for that turn) builds and
  recruits like a town: its buildings, recruit list and a population-like growth that raises the camp's level.
- Taking a town: the Beasts raid and burn it: the town's gold store, a share of its building worth, and meat go to the
  faction; the town becomes a ruin (neutral, buildings lost, small garrison none) that any faction can take and
  rebuild. A horde standing in a foe's land (cells within `RAID_REACH` of a foe town) may raid: gold and meat each turn,
  the town's income drops.
- Food: a horde in foe land eats free; elsewhere each turn costs meat by its troops; with no meat the army loses men
  (`HORDE_STARVE`). Camps beaten give meat as well as their loot.
- Sieges: the Colossus gets a high `gate_mult`. A new rock thrower (a horned brute that hurls boulders) shoots like the
  Mangonel at wall sections and towers, and its stone hurts every man within `ROCK_SPLASH` of where it lands
  (including men on the wall-top).
- Content: three Beast heroes, the rock thrower, their models; the horde camp look on the map (tents and totems round
  the army) and the Beasts' town kit for a burned or held camp in battle (a palisade camp, for a camp defended in
  battle).

### E. The Cult: converts

- Converts: a won battle gives the Cult `CONVERT_SHARE` of the beaten men (living foes only: no undead, no summons,
  no engines), and a taken town gives `CONVERT_TOWN[size]`. Converts wait in the faction's pool and join an army or
  garrison as zealot regiments for free (in a town or an army standing in its own land). Gold pays for every other troop.
- Content: three Cult heroes and their models.

### F. Town kits

- `tools/blender/city.py` gains a style per faction (`--style dead|beasts|cult`): the same pieces (wall, gate, tower,
  keep, stair door, buildings) with the faction's shapes and materials, at the same sizes and collision, so the sim and
  the siege code do not change. `CityView` and `MapView` pick the kit by the town's owner's faction.

### G. The computer plays every faction

- `CampaignAI` reads `ECONOMY`: the Dead buy with bones under binding, the Beasts encamp, raid and burn, the Cult places
  its converts. Same fog rules.

## Rulings (Claude's calls, open to the owner's veto)

1. The phase is built in parts with a plan each, all merged before the owner plays: Part 1 framework (data shape, start
   screen, difficulty levels, save 10), Part 2 the Dead, Part 3 the Beasts, Part 4 the Cult, Part 5 town kits and the
   smarter computer. The owner plays after Part 5.
2. Difficulty names: Easy, Normal, Hard; Normal is today's computer.
3. A Beast-burned town becomes a neutral ruin others can rebuild (not removed from the map), so maps do not run out of
   towns.
4. Raised Dead are Swarm (the cheapest Dead troop), never the fallen's own type.
5. Fear touches only living troops; Dead, summons and engines are immune.
6. Hero names, troop names and all numbers are first guesses, tuned with scripted campaigns per faction (each faction
   must win some campaigns against the others when all are computer-played).
