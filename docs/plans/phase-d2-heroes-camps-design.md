# Phase D Part 2: heroes and neutral camps — design

Status: design for the owner's approval (2026-12-13). The owner's answers are marked **(owner)**; everything else is
Claude's call, open to correction.

## Why

The owner (2026-11-27): the campaign map lacked "variety like neutral enemies and other possible loot for levelling
heroes"; "neutral armies which could be defeated for equipment for the hero ... the equipment would work like Heroes of
Might and Magic 3". Part 1 (merged 2026-12-11) made the land worth crossing; Part 2 gives a reason to cross it between
towns: camps to beat, loot to win, heroes that grow and are worth protecting.

Success: in a campaign the owner chooses which camps to fight, sees his heroes level and dress up, and feels the loss
when a strong hero's army is beaten.

## Goals

1. **Every army has a hero (owner).** Today only the Humans' first army has one (the Captain); raised armies have a
   named leader without abilities, and the Hollow Host has no hero at all.
2. **Hiring (owner).** Raising an army offers 2-3 heroes of the faction with different starting strengths; the person
   picks one, the computer picks for itself.
3. **Levels (owner).** A hero earns experience; each level offers 2-3 choices (pick 1), Heroes 3 style. The computer
   picks for its heroes.
4. **Gear (owner).** About 6 slots by body part (weapon, armour, helmet, shield, banner, trinket), one item each. Items
   boost the hero and/or his army.
5. **Neutral camps (owner).** Neutral armies guard a spot on the map and never move. Their strength is visible (to a
   faction that sees the cell). Beating one gives loot: any mix of equipment, gold, experience and recruits; recruits
   may be troops of other factions (owner), so armies can be mixed.
6. **Hero defeat (owner).** When a hero's army is wiped out, the hero escapes to the faction's nearest town, keeps his
   level and skills, and loses his gear to the winner.
7. **The computer plays all of it** by the same rules: it hires, levels, equips, and fights camps it has seen (fog rule,
   owner 2026-12-10: no shortcuts).

## Non-goals

- Heroes that leave an army, sit idle in a town as a pool, or swap armies (phase 9; approach 2 below).
- Hero stories, a hero out of action for turns (phase 9).
- Camps that move or raid (the owner chose guard-only).
- Pick-ups or resources lying on the map, shops for gear, trading gear between heroes. (Possible later; not asked for.)
- Changing how troops move between garrison and army (owner: judge it while playing first).
- The Beasts and the Cult in the campaign (phase 8).

## Anti-goals

- A hero so strong he wins battles alone: gear and skills boost his army more than his own blade.
- Loot the computer cannot see or use; an AI that knows what a camp guards before it has seen it.
- New code per item or per skill: items, skills and hero types are data blocks.

## Approaches

1. **Heroes and camps as records; troops reused (chosen by the owner, 2026-12-13).** Each army carries a hero record
   (type, level, xp, picked skills, gear). Camps are their own list on the map. Gear and skills reach the battle through
   the bonus systems that exist (troop armour like the smithy, timed `EFFECTS` like the war cry, hero `ABILITIES`). A
   beaten hero becomes an army with no troops in his nearest town (as a raised army already starts). Fits everything
   the owner chose without rebuilding army ownership.
2. **Heroes as a faction roster, apart from armies.** Closer to Heroes 3 (idle heroes, swaps, re-hiring), but rebuilds
   armies, saves and the computer's turn around heroes: most of phase 9. Rejected for now; it can follow in phase 9.

## The design

### Heroes

- **Hero types are data** (`GameData.UNITS` blocks with `cls = "hero"`, like today's Captain): name, icon, model, stats,
  `abilities`, and new fields: `faction`, `start` (starting skills or a starting bonus that makes the type distinct:
  e.g. a warrior with stronger own blows, a commander whose troops hold morale better, a scout who marches farther and
  sees farther). Each campaign faction gets at least 3 types: the Humans keep the Captain as one; the Hollow Host gets
  its first heroes (its armies today have only leaders).
- **The army record** gains `hero` as a Dictionary: `{type, name, level, xp, skills: [keys], gear: {slot: item key}}`
  (the leader name list `CAPTAIN_NAMES` gives names). The old `hero` String and `leader` become this record; saves move
  to a new `SAVE_VERSION` (older ones refused with a plain message, as phase D Part 1 did).
- **Hiring:** `raise_army` offers 2-3 types (drawn from the faction's types with the campaign rng); the person picks in
  the town screen; the hero starts at level 1. Cost stays `CAPTAIN_COST` unless the builder finds a reason.
- **Experience:** from battles won (field, siege, camp), scaled by the foe's strength beaten; numbers in
  `CampaignData`. Losing gives nothing.
- **Levels:** a level needs more xp each time (a table in data). Each level offers 2-3 skill choices drawn from
  `HERO_SKILLS` (data: name, icon, desc, effect, max picks), weighted by the hero type. A skill is one of: a bonus to the
  hero's own stats, a bonus to his army in battle (an always-on `EFFECTS`-style multiplier on dmg / armour / speed /
  morale), a campaign bonus (movement points, sight, upkeep, loot), or a new battle ability (`ABILITIES` key). The
  person picks in a small panel when the level comes (after the battle result); the computer picks by a simple weight.
- **Gear:** 6 slots. `ITEMS` (data: name, icon, slot, rarity, desc, effect, same effect kinds as skills). Equipping
  happens in the army panel (a slot row under the hero card); an item won goes on if its slot is empty, else to a small
  army pack (a few items) the person can swap from. The computer equips the better item by a value field.
- **In battle:** `BattleSetup` side gets the hero's level and the summed skill and gear effects; `BattleSim` applies
  them once at spawn through the existing effect and armour paths. Auto-resolve counts them through `side_strength`.
- **Defeat:** army wiped out with its hero: the hero moves to the faction's nearest own town as an army with no
  troops (keeps level, skills; gear goes to the winner's loot). If the faction has no town, the hero is lost. A hero
  is never killed in Part 2.

### Neutral camps

- **Placement:** `map_gen` puts camps on cells away from towns and roads' ends: guarding crossings, ruins, passes.
  Numbers per map size in `CampaignData` (a few per size, stronger farther from every start town). Deterministic from
  the map seed. Drawn on the 3D map as a small model group with a banner of no faction; a strength mark shows to a
  faction that sees the cell.
- **Record:** `state.camps`: `{id, cell, regiments: [{id, key, men}], loot: {...}, beaten: bool}`. The guards are
  troops of any faction's roster (a mix fits "neutral"), sized by a strength budget.
- **Loot:** rolled when the map is made (so saves and the computer see the same): any mix of an item, gold, xp and a
  recruit regiment, possibly of another faction (owner). What a camp guards shows only after it has been seen; the item
  itself shows only after the camp is beaten (Heroes 3 hides the prize).
- **Fighting:** ordering an army onto a camp's cell is an attack (Part 1's attack order); a field battle on the cell's
  ground with the camp as a computer-played side, fought or auto-resolved like any field battle. Camps never join other
  battles and never attack.
- **After:** the camp is gone; loot goes to the winning army (gold to its faction, xp to its hero, the item to the
  hero or the pack, recruits as regiments; an army over its regiment limit leaves the rest behind).

### Mixed armies

- A regiment of another faction's troop is an ordinary `{id, key, men}` regiment. It fights, pays upkeep and takes
  losses like any. **Claude's call:** it refills and is promoted only in a town of its own faction (so a captured
  regiment wears down over time); it cannot be recruited at home.

### The computer

- Hires the type its plan wants (weighted), picks skills and items by data weights.
- Treats a seen camp as a target in `best_target` with its odds (`sortie_odds`-style from the seen guards) and the
  loot value; never targets an unseen camp (fog rule).

### Screens (mouse and keyboard; gamepad deferred to phase 11)

- Town screen, raise army: a hire panel with 2-3 hero cards (portrait icon, type, starting strength in numbers).
- Map side panel: hero card with level, xp bar, skills (icons), 6 gear slots and the pack; a camp's panel shows its
  guards (as last seen) and "Guards: gold, item, ..." once seen.
- Level-up panel after a battle: 2-3 skill cards, pick one.
- Battle result panel: loot won.
- Help: the campaign help gains a "Heroes and camps" page (rules stated with numbers from data).

## Constraints

- Layers as `CLAUDE.md`: rules in `campaign/`, numbers in `data/`, `ui/` and `view/` read only.
- Data-driven: a new hero type, skill or item is a block; no branch per key.
- Deterministic from seeds; saves hold everything (new `SAVE_VERSION`, fixture in `tests/saves/`).
- Fog: camps, their guards and loot follow `known` rules like towns.
- Readable at 1280 x 800; no key labels beside buttons.
- Work routing: OpenCode first, tier agents review (`CLAUDE.md` "Agents").

## Left to the builder

- The exact numbers: xp per battle, level table, camp count and strength per size, loot odds, item and skill values
  (start from guesses, tune with the scripted campaign).
- The list of hero types, skills and items (a first set: 3 hero types per campaign faction, about 12 skills, about 18
  items across 6 slots), named in the setting's mood.
- Hero and camp models (from `tools/blender/units.py` pieces) and icons (`ui/ink_icons.gd`).
- How the scripted campaign reports heroes and camps (`CAMPAIGN_HEROES` line: levels reached, camps beaten).

## Calls made after the builder check (Claude, 2026-12-13; the owner may correct any)

1. **The old fallen-hero rule goes.** Today a hero who falls is out for `HERO_OUT_TURNS` (3) and comes back
   (`hero_back`, `state.heroes_out`, phase 1). The owner's "hero escapes home" replaces it: the hero is at once a
   troop-less army in the nearest own town, free to take troops there. The old fields are removed with the save
   version raise.
2. **A hero-only army lives.** An army with a hero and 0 men is never disbanded by the cleanup, desertion or upkeep
   (it pays the hero's upkeep, a data number). The person may dismiss a hero from the army panel (hero, level and gear
   lost, with a confirm dialog). A hero always stays with his army record: `transfer` and merging never move a hero;
   an army whose troops all leave keeps its hero.
3. **Defeat edge cases.** The nearest *own* town counts (a foe-held town never). No own town left: the hero is lost.
   Gear of a beaten hero goes to the winning army's hero (empty slot, else the pack of 4; a full pack drops its lowest
   value item). A winner with no hero (a camp, a town's garrison) takes no gear; it is lost.
4. **A camp battle** is a field battle with the camp as side 1: controller "ai", a neutral grey colour and a plain
   banner, the field plan in its `hold` stance (it defends its spot), the normal field `cap` and waiting rules. Guards
   of the Beasts or the Cult need no campaign faction: a side's units are plain unit keys.
5. **Always-on bonuses** get a permanent effect path at spawn (an effect with no time limit, or folded into the
   unit's stats), not a timed `EFFECTS` entry. `AutoResolve.side_strength` counts them; the `AUTO_*` targets in
   `docs/decisions.md` are re-measured and re-baselined, with the before and after recorded.
6. **Quick battle and presets** keep level-1 heroes with no skills or gear. The army builder offers the faction's
   hero types, nothing more.
