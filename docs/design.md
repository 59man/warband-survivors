# Warband: game design

Status: **draft for the owner's approval**, written 2026-11-13. It replaces the earlier design, which described
a wave-survival game. That prototype still exists and is described in "What exists today".

Lines marked **(owner)** are decisions the owner made. Lines marked **(proposal)** are the designer's calls,
open to correction. The working title "Warband Survivors" no longer fits a campaign game; the name is open.

## 1. The game in one paragraph

You rule a city in a grim medieval world that is being overrun. Between battles you build and upgrade the city,
recruit and research. On a turn-based map, hostile factions hold their own cities and send armies at you; when
one arrives you defend your city on the battlefield, with the walls, gate and towers you built standing there in
3D. You also march out to take other cities. One campaign is long, is saved, and is played over many evenings.

## 2. Who it is for, and why

One player, the owner, on a CachyOS desktop and a Steam Deck. His most-played games are Mount & Blade and the
Total War series, and he thinks about controls and tactics in their terms. The game should give him what those
give him, army command and a place that grows under his rule, in a form one person and an AI can actually build.

Success is that he plays it for many evenings because he wants to see his city stand.

## 3. Goals, non-goals, anti-goals

**Goals**
- The city is the centre of the game: what you build there is visible and matters in battle. **(owner)**
- Battles are commanded, not just watched: groups, orders, terrain, counters, charges, walls.
- A whole campaign loop (city, map, battle, save) is playable early, then deepened phase by phase. **(owner)**
- Every phase ends with a build the owner can play and judge.
- ~~Playable on a Steam Deck with a gamepad alone.~~ Dropped by the owner 2026-12-21: desktop, mouse and keyboard only.

**Non-goals**
- Online multiplayer, mod support, selling the game, localisation.
  (Local multiplayer is a possible later addition, see section 18.)
- Diplomacy and trade between factions, in the first complete version (possible later, section 18).
- Free placement of buildings (a Stronghold-style builder). The city layout is fixed. **(owner chose fixed layout)**
- Realistic graphics. Low-poly models, readable from above.

**Anti-goals: these would make it a failure even if it works**
- A city that is only a menu of numbers, with nothing of it visible in battle.
- Battles that play themselves, or a campaign where auto-resolve is the sensible way to play.
- A map that is decoration, with no real decisions about where enemy armies are and what to attack.
- Cheerful toy-soldier looks. The mood is grimdark.

## 4. Decisions made by the owner

| Topic | Decision |
|---|---|
| Setting | Medieval grimdark fantasy, Warhammer Fantasy as the mood reference only (section 5) |
| View | 3D, camera above the battlefield |
| Core of the game | Building and upgrading the city; defending it on the battlefield |
| Map | Turn-based, like Total War |
| City and battle | The city stands on the battlefield with a fixed layout; upgrades are visible and fight |
| Campaign | One long saved campaign; win by destroying the enemy factions; losing the home city is defeat |
| Map source | Random map generator, a new map for each campaign |
| Progress | A research tree inside the campaign unlocks better troops and upgrades |
| Factions | Several distinct factions, built one at a time. **All are playable: the player chooses which faction to play.** The Humans are one of the factions |
| Terrain | Hills, forest, marsh (built); rivers with bridges and fords (to be added) |
| Heroes | Have personal stories that play out during a campaign |
| Growth | Lists in this document (factions, terrain, troops, subclasses, buildings, research, heroes) are starting sets and will grow |
| Possibly later | Local multiplayer, diplomacy, trade, flying units (section 18) |
| Armies | The Captain's army plus city garrisons the player commands; later, several hero-led armies |
| Roster | Troop types and hero types will keep growing. Every class has subclasses (bowman, crossbowman, mage; spearman, axeman, and so on) |
| Battle mechanics | Class counters, charge bonus, terrain and group orders (built); morale and routing, flank and rear attacks, formation shapes, armour and weapon types, more hero abilities (to be added). No fatigue |
| Hero | The Captain fights and commands |
| Troop death | Permanent |
| Controls | Bannerlord and Total War conventions |
| Platforms | CachyOS desktop (Radeon RX 9060 XT since 2026-12-21); desktop only (Steam Deck dropped 2026-12-21) |
| Build order | A thin slice of the whole game first, then deepen each part |
| Language | English |

## 5. Setting and tone

**(owner)** Medieval grimdark fantasy, with Warhammer Fantasy as the reference for the feel.

- A late-medieval world at war that is losing: plague, ruin, mud, fanatics, mercenaries. Nobody is clean.
- Human soldiers look practical and worn: spears, halberds, crossbows, mail and plate, tattered banners, bold
  heraldry in a few strong colours so units read clearly from above.
- Enemies are things that should not exist: the walking dead, beasts, cultists.
- Dark humour is welcome. Heroism is rare and costly. Dead troops stay dead.
- Palette: muted earth, rust, bone and dirty steel, with one saturated colour per side for readability.

Warhammer Fantasy is the reference for mood only. Factions, names, characters, symbols and unit designs are our
own; nothing is copied from it.

## 6. How a campaign plays

### 6.1 Start, win, lose
- A new campaign generates a map **(owner)**. Size is a setting: small 8 cities, medium 12, large 20 **(proposal)**.
- You choose a faction **(owner)**, then start with one city, that faction's hero, and a small warband.
- **Win:** every enemy faction has lost all its cities. **Lose:** your home city falls. **(owner)**
- Losing any other city of yours just loses that city **(proposal)**.
- The campaign is saved automatically at the start of every turn and before every battle, with a few manual
  save slots **(proposal)**. Defeat is not final: an earlier save can be loaded.

### 6.2 A turn
1. **City:** in each city you own, start building or upgrading one thing, queue recruits, and set research.
2. **Map:** move your armies along roads. Moving onto an enemy army or city starts a battle.
3. **End turn:** each enemy faction then does the same: builds, recruits, moves. Their armies are visible on the
   map with a rough strength, so you can see an attack coming and decide whether to go out or stay home.
4. Income arrives, buildings finish, research advances.

### 6.3 The three kinds of battle
| Battle | When | Who attacks |
|---|---|---|
| City defence | An enemy army reaches one of your cities | They assault your walls |
| City assault | Your army reaches an enemy city | You assault theirs |
| Field battle | Two armies meet on a road **(proposal)** | Open ground with terrain, as in today's prototype |

### 6.4 Where troops live (proposal)
- Every troop belongs to exactly one place: a city's garrison or a field army.
- Troops move between a garrison and a field army only while that army stands in the city.
- If a city is attacked while a field army stands in it, both fight together.
- Field armies do not split or merge in the first version; that comes with hero armies (phase 9).
- **(built, phase E)** An army and a garrison are lists of regiments, each `{id, key, men}`, instead of counts per troop
  type. A troop's full regiment size is data (`GameData.CLASSES[cls].regiment`, overridden by a unit's `regiment`: 60 foot
  and shooters, 40 riders, 4 mages, 1 for engines and single-figure monsters, fewer for tier-3 troops, 120 for the Dead's
  swarm). Recruiting buys one whole regiment at the hire price times its size; there is no cap on regiments. Losses shrink a
  regiment and one at 0 men is gone. Regiments move between a garrison and an army one at a time (`Campaign.transfer`),
  promotion turns one regiment into another type (`Campaign.promote`; a target with smaller regiments splits the men into the
  fewest that hold them), and two regiments of one type in one place can merge. A regiment below full strength that stands
  in an own city with the building that hires its troop refills each turn at the hire price per man. Saves of version 6 and
  older are converted to regiments when loaded (`SAVE_VERSION` 7).

### 6.5 Who fights which battle
You play every battle that involves your troops; auto-resolve is offered only when the odds are overwhelming
**(proposal)**. Factions fighting each other are resolved by calculation. **(proposal)** The calculation starts as a plain
comparison of army strength with some chance; it is refined only if its results look wrong on the map.

## 7. The city

### 7.1 Fixed layout
**(owner)** Each city has set places for its walls, gate, towers and buildings. You decide what to build and
upgrade, not where. What is built is really there in 3D when the city is fought over.

**(built, phase 4)** A city has a size class (village, town, city) that sets how many building places it has:
3, 5 and 7 (`CityLayouts` `places`). The keep, wall, gate and towers have their own spots; every other building takes
a free place when first built, in build order, and a town with no free place cannot start a new building. A
captured city keeps its buildings and their places, and the siege battle stands each one in its place in 3D.

### 7.2 Buildings, first set (built in phase 4 but for the war college)
| Building | Effect in the campaign | Effect in battle |
|---|---|---|
| Keep | City level; unlocks building places and higher building levels | The last strongpoint; if it falls, the city falls |
| Walls | Level sets wall strength | Wall sections block the way and carry your ranged troops |
| Gate | Level sets gate strength | The weak point attackers go for |
| Towers | Number and level | Shoot attackers within range |
| Barracks | Recruit infantry; level 2 promotes troops | – |
| Range | Recruit ranged troops | – |
| Stable | Level 2 recruits cavalry | – |
| Smithy | – | +1 / +2 armour for every troop of the faction, the Captain too |
| Market | Gold per turn | – |
| War college | Enables research; level sets research speed | – |
| Farms | Raise the number of troops the city can support | – |

### 7.3 Economy (built, phase 4)
- One currency, **gold**: from markets, from owned cities, and from battles won.
- Troops cost gold to recruit and a small upkeep each turn (`upkeep` per unit type). A faction supports
  `CampaignData.SUPPORT_BASE` troops plus what its farms add (a unit's `food` says how much of a troop it counts for);
  troops above that pay `OVER_SUPPORT_UPKEEP` times their upkeep. When gold would go below 0 every army and garrison
  loses `DESERT_SHARE` of each troop type (desertion).
- Deliberately simple. More resources can be added later if the city feels thin.

### 7.4 Research
**(owner)** A research tree unlocks better troops and upgrades. **(proposal)** It is researched inside a
campaign and starts again with each new campaign; nothing carries over between campaigns. Branches:
- **Arms:** higher troop tiers, new troop types.
- **Fortification:** stronger walls and gates, tower types, defensive works.
- **Command:** larger armies, new orders and formations, Captain abilities, later more heroes.
- **Rule:** income, upkeep, build speed.

One research runs at a time and takes a number of turns.

**Owner 2026-11-19:** research is built late (after phase 10), once troops, buildings and factions are deep enough for
a tree worth choosing in; until then unlocks come from buildings.

## 8. The map

- **(owner)** Turn-based. **(phase D, 2026-12-11)** Free movement on a grid of cells, like Heroes 3 or a Total War
  campaign map: an army has movement points each turn, each ground costs its own (roads cheap, forest, hills and marsh
  dear), rivers are crossed at bridges and fords, and the cells round an army are held ground (a foe stops there). The
  path shows what is reached this turn (green) and after (red). Clicking a foe army is an attack order: the army
  follows it and attacks; nearby armies join. The ground of the cell decides what the battlefield looks like (forest,
  hills, marsh, river).
- **(owner, 2026-12-10)** Fog of war in three states: land never seen is dark, land seen before is grey with towns as
  last seen, land in sight of an army or town is clear. Computer factions get no shortcut: they know only what they
  have seen and explore like a person.
- **(phase D)** The map is a 3D landscape seen from above, different each campaign; towns about two turns apart.
- **(owner, 2026-12-13; built in phase D Part 2)** Every army is led by a hero, hired from a few of the faction's hero
  types when the army is raised. A hero gains experience from won battles and camps, picks one of 2-3 skills at each
  level and wears gear in a few slots by body part (weapon, armour, helmet, shield, banner, trinket) plus a pack. When
  his army is wiped out he escapes home. Neutral camps guard a spot on the map; beating one gives any mix of gold,
  experience, an item and recruits, which may be of another faction.
- **(owner)** Generated at random for each campaign. **(proposal)** The generator guarantees every city is
  reachable, that you start with some room before the first attack, and that factions start apart.
- Enemy factions own cities, recruit armies and send them out. They fight you and each other **(proposal)**.
- A faction grows stronger over time, so waiting forever is not safe.

## 9. Factions

**(owner)** Several distinct factions, built one at a time. **All factions are playable: at the start of a
campaign the player chooses which one to play.** The Humans are a faction like the others. **(proposal)** The
first four:

| Faction | How it fights | Units today (phase 7) |
|---|---|---|
| The Humans | Balanced, disciplined lines, strong walls, few but solid troops | Captain; Recruit, Spearman, Swordsman, Halberdier; Hunter, Archer, Crossbowman, Longbowman; Squire, Rider, Outrider, Knight; Lamp Sister, Lantern Chaplain; Ram, Mangonel |
| The Dead | Slow, endless numbers, never routs (crumbles), frightens the living, raises the fallen; runs on bones, not food (phase 8) | Ghoul, Ossuary Guard, Bone Spear, Deathless Guard; Hexer, Gravebow, Bone Crossbow, Wight Archer; Charger, Barrow Rider, Ghoul Hound, Doom Rider; Corpse-Candle, Rot Cantor; Gravedigger, Bone Catapult |
| The Beasts | Fast, hard charges, weak in sieges; no mages. A horde with no towns: each army carries a camp, raids and burns towns, eats meat (phase 8) | Tusk Brute, Gorehorn, Bramblehide, Horned Colossus; Centaur Skirmisher, Centaur Lancer, Centaur Bowman, Stampede Lord; War-Hound; Horn-Caller (war horn); Rock Thrower; heroes Brood Chief, Stone Seer, Howl Mother |
| The Cult | Ranged and sorcery, fragile up close; no cavalry | Zealot, Flagellant, Ashguard, Pyre Warden; Ash Slinger, Penitent Crossbow; Pyre Priest, Veiled Seer, Ember Mother, Fiend-Caller (Ash Fiends), Horror-Binder (a Bound Horror); Martyr Ram. Quick battle only until phase 8 |

The Charger and the Hexer belong to the Dead (a dead warhorse, a hooded corpse-witch); this table once listed them as the
Beasts' and the Cult's first units (phase 7 Ruling 2). **(owner, 2026-11-27)** Every faction gets a roster of its own
kinds, not a renamed Humans tree.

**(owner, 2026-12-15, phase 8)** Every faction is made playable, each with its own economy and town look:
the Dead run on bones (from every battle's fallen and graveyards; troops cost bones and a little gold, no food, no
upkeep, a binding cap from the keep and graveyards), never rout, cause fear and raise the fallen; the Beasts are a
horde whose armies carry their own growing camps and live by raiding and burning; the Cult gains converts from
beaten foes and taken towns (built in phase 8 Part 4: converts wait in a pool and join as zealot regiments,
free, in an own town or an army near one). Difficulty makes the computer smarter, never richer (Hard, built in phase 8 Part 5: attacks the weakest town it has
seen, gathers before striking, holds and shoots at even odds, aims spells at the thickest foes, uses the Captain's
abilities in the press). Each faction's towns have their own look (phase 8 Part 5): the Dead black barrow stone and
bone spikes, the Beasts a log palisade, totems and hide tents, the Cult dark brick, braziers and iron spikes. Design:
`docs/plans/phase-8-factions-design.md`.

What "all playable" means for how the game is built:

- **Factions are equals in the rules.** Every faction has cities, buildings, an economy, research, a hero and
  armies, and takes its turn the same way. Whether a faction is played by a person or by the computer is a
  setting on the faction, not a different kind of faction.
- **Every faction needs a full set:** a hero, troops in all three classes with tiers, its own buildings with its
  own look, and its own research names. Today only the Humans have a full roster; the others have one unit each.
- **The computer must be able to play every faction,** the Humans included, on the map and in battle, as attacker
  and as defender.
- **Factions differ by their numbers and a few traits,** not by separate rules: the Dead field many cheap troops,
  the Humans few and solid ones. The battle must work both as "few against many" and as "many against few".
- All factions use the same three classes (infantry, ranged, cavalry), so counters and orders work for all.
- Factions are hostile to each other and fight on the map **(proposal)**. No diplomacy in the first version.

Build order **(proposal)**: the first complete campaign is the Humans (player) against the Dead (computer),
with both built on the equal rules above from the start. Then the Dead become playable, then the Beasts and the
Cult are added, each playable when it arrives. This is about three times the unit and building work of having
one playable faction, spread over the later phases.

## 10. Battle

### 10.1 Rules that carry over from today's prototype
All battlefield systems of the prototype carry over: unit stats, class counters, charge bonus, terrain, group
orders and formations. They are written out in full in section 10.5, because every faction's troops are built on
them.

### 10.2 What changes
- **View:** 3D, camera above the battlefield **(owner)**. **(proposal)** The camera moves freely over the field
  as in Total War (pan, rotate, zoom), with an option to follow the Captain. This is needed because some battles
  are fought without him.
- **The Captain** remains a strong unit you can steer directly, and he can die; if he dies in battle he is out
  for some turns, not lost for good **(proposal)**.
- **Armies:** the Captain's field army, and a garrison in each city. **(owner)** If a city is attacked while the
  Captain is away, you command the garrison. Later, more heroes lead more field armies.
- **The camp shop and the ten-wave run disappear.** Recruiting and promotion move into city buildings.
- **(owner, 2026-11-14)** A battle is army against army: both armies stand on the battlefield in full from the
  start, no waves. Reinforcements arriving during a battle come only when an army is too big for the field, and
  are solved in a later phase. The wave code from phase 0 stays only as that later reinforcement mechanism and in
  the `last_stand` test preset.
- **(built, phase E)** The unit of command is the regiment, not the single man. Both sides' armies come onto the field as
  regiments (a battle's `BattleSetup` carries them with their campaign ids), and a person or the computer gives orders to
  whole regiments. Reinforcements are back for one reason only: an army larger than the field's cap (`BattleSetup.cap`)
  keeps the regiments that do not fit waiting, and they enter in a set order from the side's entry point.
- **Scale** stays large: 500 to 3000 units in a battle (owner, 2026-11-14; see the performance bar in section 13). How many are yours depends on the faction you play:
  few solid troops as the Humans, a horde as the Dead.

### 10.3 Siege rules, first version (proposal)
- Wall sections cannot be crossed. Ranged troops on a wall shoot further and take less damage from below.
- The gate has strength. Attackers batter it; when it breaks the way is open.
- Towers shoot at attackers in range.
- The city falls when the attackers take the keep, or the defenders are all dead.
- When you attack, the same rules apply to their city.
- **Enemy behaviour in a siege (proposal):** attackers go for the gate, then the keep; their ranged units shoot
  at defenders on the walls. Defending enemies man their walls and hold the gate. Nothing cleverer at first.
- **How the city is put together (proposal):** a kit of model pieces (wall section, gate, tower, keep, building
  types) built by Blender scripts, and one layout per city size written as data that says which piece stands
  where. All cities of a size share that layout at first; more layouts and a look per faction come later.
  The ground around the city is part of the layout, with terrain features placed by rule.
- Later additions: defensive works such as stakes and ditches, fire. (Rams came in phase B and 7, the Mangonel and wall
  breaches in phase 7 Task 14 and 14b.)
- **Built in Phase B (2026-11-17, `docs/plans/phase-b-siege-rework.md`):** a siege lasts several turns on the map
  (an army that marches onto a walled enemy city stops and besieges it; ladders are built each turn, more men build
  faster; food runs out, then the garrison starves; both sides lose men; the owner may sally out once a round, a
  field battle; an empty city falls without a battle; a Charger army can assault at once). The siege battle has one
  8 m wall across the whole map, the town behind it and the keep at the back; ladders stand at fixed spots, infantry
  climbs them and fights on the wall-top (the computer uses them only after the gate falls); infantry may stand on
  the walls. The computer besieges, assaults, sallies and lifts sieges by the same rules. How ladders should help
  more was an owner question, answered in phase C.
- **Built in phase C (2026-11-18):** Charge sends free attacking infantry and the hero to the nearer of the gate and
  a ladder with a free place, for every side; 6 climbers who stand at the inner gate for 5 s with no defender near open
  it for good. Stair doors on the town side take troops up (3 s) and down the wall; attackers on the wall-top go down
  into the town by them. On the map the ladder chip shows the ladders built per turn and when the next is ready,
  leaving a siege asks first, and auto-resolve is offered before every battle.

### 10.4 Rosters: classes, subclasses, tiers

**(owner)** Every class has subclasses, for example bowman, crossbowman and mage under ranged, or spearman and
axeman under infantry. Troop types and hero types will keep growing.

A troop type is placed by three things:

| Level | What it decides | Examples |
|---|---|---|
| **Class** | Its place in rock-paper-scissors, its formation position, its default command group | Infantry, Ranged, Cavalry |
| **Subclass** | Its weapon and its job inside the class: what it is especially good and bad at | Spearman, Axeman, Bowman, Crossbowman, Mage |
| **Tier** | How strong and expensive it is within its subclass | Recruit, veteran, elite |

**(owner, 2026-11-22)** Two more classes come with the rosters of phase 7: **siege** (breaks walls, gates and towers)
and **mages**, with subclasses healer (heals units), support (boosts units' stats) and damage mages (area attacks, or
single-target attacks with debuffs). Which mages a faction has depends on the faction. Every faction gets a full
roster in phase 7.

**(proposal)** First subclasses for the Humans. Other factions get their own lists with the same structure.

| Class | Subclass | Good at | Weak at |
|---|---|---|---|
| Infantry | Spearman | Stopping cavalry, bracing against charges | Slow to kill other infantry |
| Infantry | Swordsman (sword and shield) | Fighting infantry, shield against arrows | Armoured targets, cavalry charges |
| Infantry | Axeman / halberdier | Piercing armour, killing elites | Arrows (no shield), slow |
| Ranged | Bowman | Fast shooting, long range, cheap | Armoured targets |
| Ranged | Crossbowman | Piercing armour | Slow to reload, shorter reach |
| Ranged | Mage | Hitting many at once, special effects | Very few, very expensive, helpless in melee |
| Cavalry | Light cavalry | Speed, hunting ranged units, flanking | Standing fights |
| Cavalry | Heavy cavalry | The charge, armour | Cost, forests and marsh, spears |

How it fits the other rules **(proposal)**:
- **Counters:** the class triangle stays the base rule. Subclasses sharpen it through their stats and one or two
  traits each (spears brace and hit cavalry harder, shields reduce arrow damage, axes and crossbows pierce
  armour). No second rock-paper-scissors table to learn.
- **Growing a troop, the Mount & Blade way:** a class starts as a plain tier-1 troop (Recruit, Hunter, Squire).
  When it is promoted you choose its subclass, and later promotions go up the tiers of that subclass.
- **Unlocking:** which subclasses and tiers you may choose comes from city buildings and research. Mages need
  their own building and research; magic stays rare and costly, as the setting asks.
- **Commanding:** groups are by class to begin with (keys 1 to 3). When subclasses exist, a class can be split
  into separate groups by subclass, so that crossbowmen and bowmen, or spears and swords, take different orders,
  up to eight groups as in Bannerlord.
- **Building it:** a troop type is a block of data plus a model made from shared parts, not its own code. The
  model builder already assembles units from parts (body, helmet, shield, weapon), so a new subclass is mostly a
  different weapon and gear on the same body.

**As built (phase 7 Part 1, 2026-11-28).** Five classes in `GameData.CLASSES` (infantry, ranged, cavalry, mages,
siege), each with its place in the line, its default control group and its wall and ladder rules. A troop type is a
block in `GameData.UNITS` with `cls`, `sub` (subclass), `tier`, `next` (the promotion choices, a list) and `up` (the
price of one promotion). Promotion is done in a town: a plate per choice, ten men at a time; a target of tier t needs
barracks level t.

| Faction | Tier 1 (hired) | Tier 2 (promoted) | Tier 3 | Mages (sanctum) | Siege (workshop) |
|---|---|---|---|---|---|
| Humans | Recruit, Hunter, Squire | Spearman or Swordsman; Archer or Crossbowman; Rider or Outrider | Halberdier (from Spearman), Longbowman (from Archer), Knight (from Rider) | Lamp Sister (heals), Lantern Chaplain (steadies) | Ram (breaks the gate), Mangonel (towers, wall sections, gate) |
| Dead | Ghoul, Hexer, Charger | Ossuary Guard, Gravebow, Barrow Rider | none | Corpse-Candle (area fire), Rot Cantor (curse) | Gravedigger (gate x6, ladders x3) |
| Beasts | Tusk Brute, Centaur Skirmisher, War-Hound, Horned Colossus, Horn-Caller | Gorehorn or Bramblehide; Centaur Lancer or Centaur Bowman | Stampede Lord (from Lancer) | none (the Horn-Caller's war horn is an infantry trait) | none |
| Cult | Zealot, Ash Slinger | Flagellant or Ashguard; Penitent Crossbow | Pyre Warden (from Flagellant) | Pyre Priest, Veiled Seer, Ember Mother, Fiend-Caller, Horror-Binder | Martyr Ram |

Mages and siege troops are hired, not promoted, in small batches (mages 2, a ram 1). The Beasts and the Cult (Part 2)
have their own kinds (`docs/plans/phase-7-roster.md` Ruling 1b); they are in the quick battle builder only (`campaign =
false`) until phase 8 puts them on the campaign map. Hero types grow the same way: a hero type is
data (stats, abilities) plus a model.

### 10.5 Battlefield systems in detail

These rules are built and were asked for by the owner after playing. Numbers are today's values from `data/game_data.gd`
and will be tuned by playing; the mechanics are the design. They apply to every faction alike.

**Unit stats.** Every unit of every faction, hero included, is described by the same set:

| Stat | Meaning |
|---|---|
| Class | Infantry, ranged, cavalry, or hero |
| Subclass | Its weapon and job inside the class, for example spearman, crossbowman, mage (section 10.4) |
| Traits | One or two special rules from the subclass, for example braces, shield, pierces armour |
| Health | Damage it can take |
| Damage | Per hit, before multipliers |
| Reach | Melee reach, or shooting range for ranged units |
| Attack time | Seconds between hits |
| Speed | Movement on open ground |
| Charge | Multiplier on the first hit after a run (melee units only) |
| Size | Body radius, for crowding and formations |
| Armour | Reduces damage taken: x (1 - 0.12 x (armour - pierce)), from the smithy (phase 4) |
| Armour piercing | Armour points the unit's hits ignore (phase 4; all units 0 for now) |
| Morale | How much it endures before it breaks and runs (built in phase 3; the Dead crumble instead, phase C) |
| Tier, cost, upkeep | Place in the roster and price |
| Promotes to | The next tier, after surviving enough battles |

A final hit is: damage x class counter x charge bonus x terrain modifiers x flank or rear bonus (built in phase 3)
x the target's shape protection x the armour factor (phase 4).

**Battle pace** (owner 2026-11-21, `docs/decisions.md` "Battle pace"): an even battle of normal size lasts 3 to 5 minutes.
In battle every unit has 9 x the `hp` in the table data and deals 0.2 x its `dmg`; a siege gate is 4 x tougher; morale's
in-combat rates follow the same pace. A charge needs a fresh run (6 m, and 3 s without fighting) and then takes about the
same share of a target as before; a man fighting in the line keeps his foe.

**Class counters (rock-paper-scissors).** Infantry beats Cavalry beats Ranged beats Infantry.
- With the advantage: x1.65 damage. Against your counter: x0.7.
- Same class, or the hero: no modifier.
- Cavalry of every faction goes for ranged units first. Protecting your shooters is a job for your line.
- **(phase 7, as built)** The counters are lists in `GameData.CLASSES` (`beats`), so mages and siege fit in: cavalry
  beats mages too (x1.65, and riders hunt them as they hunt shooters); siege troops are nobody's counter.

**Traits, spells, abilities (phase 7, as built).** All are data, so a new troop is a new block:
- **Traits** on a troop block: `brace` (spears hit a charging rider harder, halberds also while walking), `shield`
  (arrows from the front x0.5), `vs` (bonus damage against one class, shown as "+N dmg vs Cavalry"), own `armour`, and
  `pierce`; tier-3 shooters shoot flat and far (the Longbowman 90 m).
- **Spells** (`GameData.SPELLS`, kinds heal, buff, area, curse): a mage casts at its attack time instead of shooting;
  spells pass armour and the class counters, never through a standing wall; forest, a wall-top, loose order and a
  shield wall's front blunt them as they blunt arrows.
- **Effects** (`GameData.EFFECTS`): timed changes to attack speed, damage, damage taken, armour, speed, reach and morale
  loss; never stacked, the same kind refreshed. The war cry, the Chaplain's steadfast and the Rot Cantor's rot are
  effects.
- **Hero abilities** (`GameData.ABILITIES`): the hero block lists them; the Captain keeps one, the war cry.
- **Siege troops:** an engine hits only structures, never fights or routs and is lost with a beaten side: the Ram
  batters only the gate and takes a quarter of arrow damage; a shooting engine (the Mangonel) breaks the nearest tower,
  then the wall section nearest it (a breach, a way in for both sides like an open gate; men on it drop into the rubble,
  hurt), then the gate; a sapper (the Gravedigger) hits a gate six times harder and builds ladders three times
  faster. Under Charge siege troops go for the standing gate first.

**Charge bonus.**
- A melee unit that has run 6 m without stopping multiplies its next hit by its charge stat, then the run
  counter starts again.
- Today's values: light cavalry x2.2, heavy cavalry x2.6, infantry x1.3 to x1.4, the enemy charger x2.0.
- Braced: infantry that is standing still takes no charge bonus.
- No charge bonus for an attacker standing in forest or marsh.
- Pulling back and charging again earns the bonus again (cycle charging).
- **(phase E, as built)** On top of the multiplier, a fresh charge blow adds impact that grows with the speed the man
  really covered last step: nothing at 1.5 m/s or less, full at his run speed (`Combat.impact`; extra damage is
  `dmg x IMPACT_DMG x weight x speed share`, weight 1.0 for cavalry, 0.25 for infantry, 0 for the rest). The blow also
  shakes the morale of the regiment it hits. A braced front takes no impact. A charge from 30 m therefore hurts far more
  than one from 5 m.

**Regiments in battle (phase E, as built).** A regiment is a fixed group of men of one troop type, made when the battle
starts from the campaign regiment or the quick battle army. It has a facing, a width, ranks, an order, a formation shape
and its own morale; the old loose "band" is the same thing.
- **Ranks.** Each man has a slot by rank and file. A man strikes only foes within reach of his slot, plus a small slack
  (`SLOT_SLACK`); the front rank fights, and a second rank fights over it with a long weapon (reach 2.0 or more:
  spears, halberds). When a front man falls, the man behind steps up, so a regiment loses depth before width. Regiments
  standing side by side under one Hold order are laid out in a row with a gap (`BAND_GAP`).
- **Facing.** Flank and rear hits are judged against the regiment's facing. A regiment turns by wheeling, slower the wider
  it is (`WHEEL_RATE`, `WHEEL_WIDTH`), so it cannot turn on the spot at once.
- **Morale and rout.** Morale belongs to the regiment and falls with losses, flank and rear hits, charges, being
  outnumbered and the Captain's fall. A regiment is steady, wavering, routing or shattered (it routed before, or has
  under half its men left); the Dead crumble instead of running. When a regiment breaks, every man runs at once and
  friendly regiments within `MORALE.ally_rout_r` lose morale once, so one break can run along a line. A routing
  regiment can rally once it is safe, but only once.
- **Orders.** A person selects whole regiments (click a card or the banner, box select takes whole regiments) and
  right-clicks a foe regiment to attack it, a structure to aim engines at it, or ground to hold it; a second quick right
  click runs; a right drag lays the selected regiments side by side along the line. The computer gives each of its
  regiments a target regiment the same way, so a line meets a line regiment by regiment, riders hit the end of the line
  from the wing, and spear regiments turn to face riders.
- **Card bar.** One card per regiment (men over full strength, a men bar, a morale bar, a frame by state) in a box per
  control group, plus a box of waiting regiments that can be reordered before the battle.
- **Reinforcements.** When an army is larger than the field cap, the regiments that do not fit wait and enter in order
  from the side's entry point as room frees up.

**Terrain.** The same for all sides. Wall-tops and other built places will use the same system (section 13).

| Terrain | Effect |
|---|---|
| Hill | Ranged +30 % range; +25 % damage to anyone not on a hill; movement -15 % |
| Forest | Half damage from ranged attacks; cavalry slow and -25 % damage; no charge bonus; movement -20 % |
| Marsh | Movement about half; no charge bonus |
| River (to be built) | Cannot be crossed, except at bridges and fords |
| Bridge (to be built) | The only fast way over a river: a narrow crossing a few units wide |
| Ford (to be built) | A shallow crossing: slow, no charge bonus, and troops in it fight at a disadvantage |

**(owner)** Rivers with bridges are part of the game. **(proposal)** A river splits the battlefield, so bridges
and fords become the places to hold or force: a small force can stop a large one there, ranged troops can shoot
across, and cavalry must find another way round. On the campaign map a road that crosses a river means a battle
there is fought over the crossing. Units find their way to a crossing on their own when ordered across.

**Groups, selection and orders.** Each class is a group. Select a group with its key, or pick specific troops (Total War
style), then give the order; orders go to the selection. A picked band is the troops that were last given one order
together.

| Action | Keyboard and mouse | Gamepad |
|---|---|---|
| Select Infantry / Ranged / Cavalry / All | 1 / 2 / 3 / 4 | D-pad left / up / right / down |
| Select Mages / Siege, a split group (phase 7) | 5 / 6, 7 to 9 | |
| Split the selected group by subclass (phase 7) | F11 or the Split plate | |
| Select the band under the pointer / crosshair | Left click | X (tap) |
| Add it to the selection | Shift + left click | Y |
| Select every own unit in a box | Left drag | Hold X and move the camera, release |
| Clear the selection | Left click on empty ground | B |
| Hold position at the pointer (selection) | F1 or right click | R1, aimed with the right stick |
| Follow me | F2 | L1 |
| Charge | F3 | R2 |
| Halt where they stand | F4 | L2 |
| Hero ability (war cry) | G | A |
| Show ranges while held | Space | |

- **Hold:** the group forms a line at the point, facing the nearest enemy, and fights only what comes close.
- **Follow:** formation around the hero, turned towards the nearest threat.
- **Charge:** every unit attacks the nearest enemy freely.
- **Halt:** the group holds where it stands.
- An order menu on screen shows each group's size and current order and the keys, and switches to gamepad labels.
- **(owner, 2026-11-14)** The player also picks specific troops (click, shift-click, drag a box) and gives the order to
  that selection, as in Total War; left click selects and right click gives Hold. Built in phase 1. The gamepad does
  the same with X, Y and B. A drag under 6 px is a click; the hero is never in a selection.

**Formation.** Infantry in front in ranks of 12, ranged behind, cavalry on both flanks. A group holding alone
forms its own block.

**Hero ability.** Today one: war cry, troops near the hero attack twice as fast for 5 seconds, 20 second wait (data in
`GameData.ABILITIES` since phase 7).

**Experience.** A troop that survives enough battles can be promoted to its next tier for gold. Dead troops are
gone for good.

**Mechanics to be added (owner chose these on 2026-11-13).** The mechanic is decided; the first-version
rules below are proposals and will be tuned by playing.

*Morale and routing*
- Every unit has morale. It falls when the unit takes losses quickly, is hit from the side or behind, is charged,
  is outnumbered where it stands, or sees its hero fall. It recovers out of combat and near the hero.
- A unit whose morale is gone routs: it stops obeying, runs for the edge of the field, and can be cut down.
  A routed unit that gets away can rally and return, and survives the battle if its side wins.
- A battle ends when one side has nobody left who is still fighting. Armies are beaten, not killed to the last.
- Morale is where factions differ most: the Dead never rout but crumble when their leader falls; the Humans
  hold while their line holds; the Beasts break fast if their charge fails.
- Shown to the player with a simple marker on wavering and routing groups.

*Flank and rear attacks*
- Units have a facing. A hit from the side does more damage, a hit from behind more still, and both hurt morale.
- Units in formation face the way the formation faces; a unit that is fighting faces its opponent.
- This is what makes cavalry on the flanks, holding a line, and not being surrounded matter.

*Formation shapes*
- A group can be told its shape as well as its order: **line** (the default), **shield wall** (close ranks, slow,
  better against arrows and charges, infantry only), **loose** (spread out, safer from arrows, weak in melee).
- Built in phase 4: **hollow square** and **ring** (every man on the edge facing out: no flank or rear hits, slow,
  steady against a charge) and **wedge** (point first: charge hits x1.25, takes x1.2 flank hits, keeps its shape on
  Charge). Research may gate them later.
- Chosen from the command bar's plates or the keys (F5 to F10), in battle and while placing the army before it starts
  (owner 2026-11-21: there the band stands in the shape at once).

*Bows* (phase 4): hunter 50 m, Hexer 60 m, archer 75 m, towers 90 m (80 m until 2026-11-28; owner: no bow outranges a tower, the tier-3 Longbowman ties it). Inside 4 m a
bowman fights in melee at 0.4 x damage. Seconds between shots: hunter 3.3, archer 3.0, Hexer 3.0 (owner 2026-11-21:
bows shoot slower than the phase 4 Part 1 2.2 / 2.0).

*Armour and weapon types*
- Armour reduces damage taken. Each unit's damage has a share that pierces armour.
- This separates troops that are otherwise alike: crossbows and halberds against armoured targets, bows and
  swords against unarmoured ones.
- The smithy and research raise armour and piercing, so city upgrades show up directly in battle.
- It works together with the class counters, it does not replace them.

*Hero stories* **(owner)**
- Heroes have personal stories. **(proposal)** Each hero type has a background, and during a campaign a short
  chain of story moments comes up for him: a few lines of text, a choice, and a consequence that lasts, such as a
  new ability, a trait, a troop type only he can lead, an enemy made or a debt owed.
- Stories are data (text, choices, effects), so a new hero brings his own without new code.
- They are short and rare: seasoning for the campaign, not a second game. Built with the hero armies phase.

*Hero abilities*
- Each hero type has one or two abilities, unlocked or improved by research. War cry is the first.
- Abilities are data, like troops, so a new hero type does not need new code.

**Considered and left out:** fatigue (units tiring). The owner did not choose it.


**Built in phase 3 (2026-11-17)**, numbers in `data/game_data.gd` (`MORALE`, `FLANK_*`/`REAR_*`, `SHAPES`, `RIVER`, `AI_*`), the
rulings and measured results in `docs/plans/phase-3-notes.md` and `docs/decisions.md` "Battle depth (phase 3)":
- **Facing.** A melee hit from the side is x1.325, from behind x1.65; arrows and hits on gates are front hits. Infantry
  braces only against a charge into its front.
- **Morale.** Field battles without waves only (sieges and wave battles fight to the last). Every unit has a morale
  number; it falls when allies die near it, when charged, when outnumbered, and when the Captain falls; it recovers with
  no foe near. At zero the unit routs: it ignores orders and runs; a routed unit that reaches the edge has fled and
  survives; one with no foe near for long enough rallies. A battle ends when a side has nobody left fighting. The Dead
  rout like everyone for now; "never rout, crumble when the leader falls" waits for their hero (phase 8).
- **Shapes.** Line, shield wall (infantry: tight and slow, halves arrows, blunts a frontal charge) and loose (wide,
  fewer arrow hits taken), F5 to F7 on a held band.
- **Rivers.** A strip across the field, crossed only at a bridge and a ford (slow, no charge bonus); arrows fly over.
  On the campaign map two road nodes are river ground: a field battle there is fought across a river. Marching is not
  limited to crossings yet (phase 6, with the random map).
- **The computer's plan.** It forms a line with archers behind and riders on a wing point beside the foe's line, holds
  good ground (a hill, a bridge mouth) when it is the weaker or the defending side, advances when it is the attacker or
  is being outshot, charges when far stronger or the foe is broken, and closes after a stall. At a river it holds the
  crossings or covers them with archers and forces the bridge and the ford.
- **After the battle.** The beaten side's surviving armies retreat to their home city and cannot move that round;
  auto-resolve lets the loser keep a quarter and counts morale.

**Changed in phase C (2026-11-18, owner's playtest notes)**, `docs/plans/phase-c-fixes-and-ui.md`:
- **Morale** losses count 35 % less (`MORALE.loss_scale`). A rallied unit joins its group's current order.
- **The Dead crumble** instead of routing (unit field `breaks = "crumble"`): at morale zero they keep their order and
  fight, losing 4 % of their max health a second until morale returns above the waver mark.
- **Bows** reach 1.5 x further (hunter 19 m, archer 23 m, Hexer 17 m). A shooter with a foe inside `min_reach` (4 m)
  fights it in melee at 0.4 x its damage (`melee_dmg`).

**Changed in phase 4 (2026-11-19, owner)**: bows reach 50 to 90 m by tier (hunter 50 m, Hexer 60 m, archer 75 m, 90 m is
kept for a tier-3 shooter) and fire half as fast (`attack_time` x2); towers reach 80 m so a wall still outranges the field (90 m from 2026-11-28, as far as the Longbowman).
Also phase 4 part 1 (2026-11-20): three more formation shapes (hollow square and ring: every side a front; wedge: a
harder charge, weaker flanks); the Captain takes stair doors; siege quick battles bring two ladders and the computer
attacks with ladder columns (at most 8 men a ladder) beside the gate; any faction raises an army in a city with
barracks (200 gold, at most 1 + cities held). Numbers in `docs/decisions.md` "Phase 4 part 1".

## 11. Controls

- Battle keeps today's scheme (full table in section 10.5): select a group, give an order; keyboard and mouse or gamepad.
- City and map screens are built for mouse and keyboard on the desktop (gamepad and 1280x800 rules dropped 2026-12-21).
- **(proposal)** On a gamepad the map is moved through from city to city and army to army along the roads, and
  the city screen from building place to building place; there is no free pointer. The mouse works as usual.
- Total War and Bannerlord conventions wherever a choice exists.

## 12. Look, animation, sound and music

### 12.1 Models
- Low-poly 3D models built by Blender scripts in this project (`tools/blender/`), exported as `.glb`.
  One recolourable material per model carries the side's colour.
- Buildings, walls, gates and towers are built the same way, in pieces that match the fixed city layouts.
- The mood comes as much from the scene as from the models: overcast light, fog, mud, smoke, a muted palette.

### 12.2 Animation (proposal)
Units are small on screen and there are hundreds of them, so animation has to be cheap and readable, not detailed.

What each unit needs, in order of importance:

| Animation | Why it matters |
|---|---|
| Walk and run | A moving army must look alive |
| Attack | You must see who is fighting; one swing or thrust per weapon type, one shot for ranged |
| Hit and death | Losses must be visible; bodies stay on the field for a while |
| Idle | Small movement so a standing line is not frozen |
| Charge | Lances down, weapons forward |
| Rout | Running away must look different from advancing |
| Brace and shield wall | A formation's stance should be readable |

Mounted units need the horse's gaits as well. Buildings need a gate that opens and breaks, and damage states.

How it is made, three ways from cheapest to best:
1. **Movement by code:** bobbing, leaning, a lunge on attack, falling over on death, with no skeleton at all.
   Costs almost nothing to draw. Enough for the thin slice.
2. **Simple skeletons made by script:** a few bones per unit (body, arms, legs, weapon) and short loops built in
   the same Blender scripts as the models. Stiff, but real walking and swinging.
3. **Animation baked for crowds:** the same loops stored so that hundreds of units animate at almost no cost.
   Used if skeletons prove too heavy for the Steam Deck.

Which of these the game uses for large battles is decided by the performance measurement in phase 0.

Also part of animation: arrows and bolts in flight, spell effects, dust, blood, fire and smoke, banners moving,
and a moving camera on charges and gate breaks if it does not get in the way.

### 12.3 Sound (proposal)
| Kind | Examples |
|---|---|
| Battle | Weapons on shields and armour, arrows loosed and landing, hooves, marching, charges, a gate being battered and breaking, walls and towers |
| Crowd | The roar of a melee that grows with the number fighting, cheers on a win, panic on a rout |
| Voices | Short shouts when you give an order, a horn for each order, the hero's war cry, the sounds of each enemy faction |
| World | Wind, rain, crows, fire, the city at work between battles |
| Interface | Clicks, building finished, research done, turn ended, an enemy army sighted |

- Hundreds of units cannot each play their own sounds. Sounds are grouped: one layered battle noise whose
  loudness and density follow how many are fighting near the camera, plus single sounds for what is close.
- Orders are confirmed by sound, so you know a command was taken without looking.
- Each faction sounds different: the Dead are quiet and wrong, the Beasts roar, the Cult chants.

### 12.4 Music (proposal)
- Music follows what is happening: a theme for the campaign map, a calmer one for the city, tension before a
  battle, full battle music once lines meet, a short piece for victory and one for defeat.
- Battle music that can rise and fall with the fight, built from layers that are added and removed.
- A theme per faction, heard when you play it and when it marches on you.
- Tone: low strings, drums, horns, choir, bells. Grim and heavy, never cheerful.

### 12.5 Where sound and music come from
- Free packs whose licence allows this use; the licence of each is checked and written down before it goes in.
- Simple effects can be made here from recorded or generated sources.
- Music is the hard part: it cannot be composed to a good standard inside this project. It comes from free
  libraries, from a pack that is bought, or from a tool or a person the owner chooses. Open point.
- Volume controls for music, effects and voices, separately.

### 12.6 When
A first pass of each arrives early so the game is never silent or frozen: movement by code and a handful of sounds
in the thin slice. The real work is the look and sound phase, after the rules have settled, so that animations
and sounds are not made for mechanics that later change.

## 13. Technical shape (left to the builder, within these limits)

- Godot 4.7, GDScript, no addons, native Linux build for the Deck.
- Game rules are kept separate from drawing, so rules can be tested without rendering and the view can change.
- **The battle rules run on a flat plane.** 3D is how it is drawn. Height is a property of a place, not a third
  coordinate: a hill or a wall-top is a zone that gives its modifiers to whoever stands in it, and a wall section
  or building is a zone nobody can enter. Units find their way around blocked zones on a grid. Fighting on
  ladders or stairs, when it comes, is handled as moving between zones.
- **Performance bar:** 60 frames per second on the desktop with 400 units in a battle (the Steam Deck bar was
  dropped by the owner on 2026-12-21). **Raised by the owner on 2026-11-14:** battles of 500 to 3000 units on the desktop at 60 fps; if 3000
  cannot hold 60, about 1000 is the fallback. A battle size setting (one multiplier on every army's troop count) sets it. Phase 0 starts by measuring this with plain models, before any rules are ported, because the answer
  decides how units are drawn (ordinary models, instanced drawing, or simpler stand-ins at a distance). If the
  desktop cannot reach the bar, the choice between fewer units and simpler looks goes back to the owner.
- Units, buildings, research, factions and map settings are data, not code branches.
- Each layer (battle, city, map, campaign) has a scripted self-check that plays it without a person, as the
  battle prototype has today.
- Performance is measured, not assumed: frame rate on the desktop is checked whenever unit counts or model
  detail go up. The Deck is tested last, in phase 11, once version one is complete (owner, 2026-11-14).
- One save format with a version number. While the game is being built, a save from an older phase may stop
  working; the game then says so and offers a new campaign instead of crashing. Keeping old saves alive across
  versions starts once the campaign rules settle (after phase 6).

## 14. Approaches considered

1. **Bottom up:** finish 3D battles, sieges, rosters and factions first, then the city, then the map. Rejected:
   the actual game (city and map) is reached last, after most of the work, so a bad fit is found too late.
2. **Campaign first in 2D:** build city, map and saving on today's 2D battles, go 3D at the end. Rejected: the
   city on the battlefield would be built twice, and 2D is a poor test of sieges.
3. **Thin slice of everything, then deepen (chosen by the owner):** build the smallest complete game first, then
   improve one part per phase. The owner steers by playing, and each phase ends in a playable build.

## 15. Phases at a glance

Detailed steps for each phase are in the implementation plan, written after this design is approved.

| Phase | Result you can play |
|---|---|
| 0. Foundations | A performance measurement first, then today's battle running in 3D with free camera and the new models; rules split from drawing |
| 1. Thin slice | The whole loop, rough, with movement by code and a handful of sounds, Humans against the Dead on equal rules: your city with four buildings and one wall with a gate, a fixed map of four cities, the Dead, turns, saving |
| 2. Sieges | Walls, gate, towers and garrison that make defence and assault feel different from field battles |
| 3. Battle depth | Morale and routing, flank and rear attacks, formation shapes, rivers with bridges and fords |
| 4. City depth | Full building list, city sizes, economy that needs decisions; armour and weapon types through the smithy |
| 5. Research | The research tree with its four branches |
| 6. Map depth | Random map generator, map sizes, faction behaviour on the map |
| 7. Roster | Subclasses and higher tiers for the Humans, choosing a subclass on promotion, split command groups, hero abilities |
| 8. Playable factions | The Dead become playable (full roster, hero, buildings); then the Beasts and the Cult are added, each playable |
| 9. Hero armies | More hero types leading their own armies, hero stories |
| 10. Look and sound | Model fixes and detail, real animation, effects, lighting and atmosphere, full sound, music |
| 11. Steam Deck | Deck build, gamepad polish, performance |

**Phase 1 in detail,** since everything later builds on it:
- Map: four cities on fixed positions, yours, two held by the Dead, one empty ruin to take. No generator yet.
- City: keep, barracks, market, and a wall with one gate. Building takes turns and gold.
- Battles: field battle, city defence and city assault all exist. The siege is the simplest form: the wall
  blocks, the gate can be broken, the keep must be taken. No towers, no troops on walls yet (phase 2).
- Armies: the Captain's army and a garrison per city, with transfer while the army is in the city.
- The Dead take turns: they recruit and send an army at you every few turns.
- Saving and loading work.
- **Done when** the owner can start a campaign and play it to a win or a loss in about an hour, on the desktop,
  and say which part to deepen first. The order of phases 2 to 9 is then reviewed with him.

## 16. What exists today

- Phase 0 (done 2026-11-14): a 3D battle with the camera above the field, in `sim/` (rules on a flat 2D plane,
  deterministic), `view/` (unit models drawn as single-surface meshes with a side-colour shader, ground, hill /
  forest / marsh, effects), `ui/` (HUD, order menu, help) and `game/` (quick battle menu with three presets,
  input, camera). Group orders, terrain, class counters and the charge bonus carry over from the 2D prototype,
  which is deleted. A computer side plays any faction; scripted battles and about 100 tests run headless.
- Phase 1 (built 2026-11-15, owner's playtest pending): a campaign as the Humans against the computer-played Dead on
  a map of four cities (map and city screens, buildings, recruiting, turn loop, the Dead's turn, save and load),
  battles handed over and back at the chosen battle size (ceiling 2000 units), calculated battles, Total War style
  troop selection, blocked ground with paths, the simplest siege (gate, keep), a city kit, a handful of sounds.
- Phase 2 (built 2026-11-15, owner's exit test pending): archers on wall-tops, towers that shoot, gate battering,
  garrison placement before a siege, siege plans for the computer and a 15-minute siege limit, gate damage that stays
  on the city and is repaired, village / town / city layouts. Numbers in `docs/decisions.md` "Siege balance (phase 2)".
- Phases A, B, 3 and C (2026-11-16 to 2026-11-18): the owner's playtest fixes, the siege rework, battle depth (see
  10.3 and 10.5) and a UI pass after `docs/plans/ui-design-pass.md`: a battle command bar with a unit card per group,
  a top bar, banners over bands, unit cards in the battle, result, town and map panels, help as tables, a menu
  backdrop.
- Phase 4 (2026-11-19 to 2026-11-21): the owner's task 21 notes and City depth (building places, upkeep, the smithy,
  hired captains). Battle pace (2026-11-22): even battles last minutes, not seconds.
- Phase 6 Part 1 (2026-11-23): the owner's task 25 notes: left click marches on the map, range zones, unit stats on
  Space, formation keys while placing the army, shorter battles with routs that spread, Charge that uses the ladders.
- Phase 6 Part 2 (2026-11-26): a new generated map every campaign (small, medium or large, 2 to 6 factions, rivals with their
  own names and colours, unclaimed cities to take); computer factions that expand, defend, fight each other and gather at a
  muster city; their income grows from turn 15; strength dots on every banner, red arrows and a turn report for an army
  marching on you; saves that keep loading across versions.
- Phase 7 Part 1 (2026-11-26 to 2026-11-28): full rosters for the Humans and the Dead (section 10.4), mages and siege
  troops, classes, traits, effects, spells and hero abilities as data, promotion with a choice and three tiers, the
  sanctum and the siege workshop, up to eight control groups with Split, stat rows and glyphs for the new types, and an
  auto-resolve that counts mages and rams.
- Phase 7 Part 2 (2026-11-28): the Beasts and the Cult with rosters of their own (quick battle only until phase 8), the
  Mangonel that breaks towers and wall sections (a breach is a way in for both sides), and the quick battle army builder
  by gold for any two factions.
- Phase E (built 2026-12-06): regiments. Bands are regiments with ranks, facing, wheeling and morale of their own; a
  charge hits harder the faster it comes; one routing regiment can set its neighbours running; a card per regiment in
  the battle bar; Total War style orders (attack a regiment, aim engines, run, draw a line); the computer commands
  regiments too; reinforcements past the field cap; the campaign holds armies and garrisons as regiments that are
  recruited whole and refilled in own towns (saves converted, version 7). Balance is judged by the owner playing.
- A scripted Blender pipeline that builds the unit models (Humans and Dead, 25 models) and the city kit.
- Measured: 400 units drawn at 330-450 fps on the desktop integrated GPU; the real game holds 60 fps (vsync cap)
  at the peak of `last_stand` (`docs/decisions.md`).
- Not tested by anyone: a real gamepad, the Steam Deck, frame rate with vsync off.

## 17. Open points

- The game's name.
- Where the music comes from (section 12.5).
- Exact numbers everywhere: they are tuned by playing.
- How the enemy's cities look and defend, per faction.
- Whether the old ten-wave run stays as a quick-battle mode.
- Names for the factions, their heroes and their troops.

## 18. Possible later

Nothing here is planned or scheduled. These are noted so that earlier work does not close the door on them.

**What does not need to be here.** More of something the game already has a place for (another faction, terrain
type, troop subclass, building, research item, hero, map size) is just a new entry and can be added at any time.
Only a new *kind* of rule needs a note here or a change to this design.

### 18.1 Local multiplayer (owner: possible, local only)
- "Local" still has to be defined by the owner: two players at one machine taking turns, two players on one
  screen with two gamepads, or two machines on the home network. These are very different amounts of work.
- The turn-based map suits it well: players take their turns one after another.
- The hard part is a battle between two people, which needs either a shared screen with two sets of controls or
  two machines kept in step. A cheaper first form: map turns shared, and battles between two human players
  resolved by calculation or played by one of them against the computer.
- What to respect from now on, at no real cost: every faction is controlled by "a player" or "the computer" as a
  setting; the game never assumes there is exactly one human; the campaign state and the save hold everything
  about every faction; battle rules produce the same result from the same inputs.
- Online play stays a non-goal.

### 18.2 Diplomacy (owner: possible)
- Peace, truces, alliances, tribute and threats between factions, instead of everyone being at war with everyone.
- Door kept open by: recording for each pair of factions how they stand to each other (today always "at war"),
  and never writing the computer's map behaviour as "attack whoever is nearest" without asking that record.

### 18.3 Trade (owner: possible)
- Trade routes between cities and trade agreements between factions, as a source of gold and a reason for peace.
- Needs diplomacy first, and probably more than one resource to be worth having.
- Door kept open by: income being a list of sources per city, not one fixed formula.

### 18.4 Flying units (owner: possible)
- Units that ignore walls, rivers and ground troops' blocking, and that only some troops can hit.
- This changes sieges a great deal, since walls stop meaning what they mean.
- Door kept open by: "can this unit enter this place" and "can this unit hit that one" being questions asked of
  the unit's data, not assumptions written into the movement and combat code.
