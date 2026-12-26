class_name CampaignData
## Every campaign number: buildings, economy, the fixed map, the start, the computer's turn, the save version.
## All values are proposals, tuned by the owner playing.

## Raise when the save format changes. Only saves from SAVE_LOADABLE on load (a field added since gets its default in
## CampaignState.from_dict); every older one is refused with a plain message (SaveGame, BUG-54). SAVE_OLDEST is the oldest
## shape from_dict can still fill (the migration tests build such a state by hand); SaveGame never loads below SAVE_LOADABLE.
const SAVE_VERSION := 12 # 4: armies have a `leader`; 5: cities have `slots` (building places); 6: the state has `map`; 7: armies and garrisons are regiments (phase E); 8: the living map, armies on cells; 9: every army has a `champion` (the leader and the fallen-hero fields are gone); 10: the state has `difficulty` (phase 8 Part 1); 11: the hero record has main / wounded / won / took / story / traits (phase 9 Part 2); 12: the state has `weather` (phase 10 Part 3)
const SAVE_OLDEST := 3
## The oldest version SaveGame still loads (from_dict fills what a later version added); every older file is refused.
const SAVE_LOADABLE := 10

const RECRUIT_BATCH := 10 # troops hired at once (a unit block's `batch` overrides it: mages 2, engines 1; Campaign.batch)
const HIRE_STEP := 10 # a regiment the purse is too small for is hired in part: this many men or a multiple
const REFILL_SHARE := 0.25 # share of a regiment's full size refilled per round in a town that hires its key
const CITY_INCOME := 50 # gold per owned city per turn
## Bones (phase 8 Part 2, the Dead's economy, design C): BONES_PER_MAN bones per fallen man of either side in a battle a
## bones faction took part in (Campaign.apply_result), and a graveyard's `bones_income` each round (Campaign.bones_income);
## a troop costs its own `bones` a man (Campaign.bone_price) besides a little gold, and the faction's men are capped by its
## buildings' `binding` (Campaign.binding), the Dead's form of `support`: over it nothing new is hired (no desertion).
## First guesses (design Ruling 6): Task 4 tunes them with scripted campaigns.
## Upkeep (Campaign.upkeep, GameData.UNITS `upkeep`): each round a faction pays it from its gold. Each city supports
## SUPPORT_BASE troops (a unit's `food` says how much of a troop it counts for), plus its farm's `support`; troops above the faction's total pay OVER_SUPPORT_UPKEEP times their
## upkeep. When the gold would go below 0 it stays 0 and every army and garrison loses DESERT_SHARE of each troop type
## (rounded up: a stack of 1 to 20 loses one troop).
const SUPPORT_BASE := 400
const OVER_SUPPORT_UPKEEP := 3
const DESERT_SHARE := 0.05
const BONES_PER_MAN := 0.5 # bones a bones faction takes from each fall
const START_BONES := 400 # bones a bones faction starts a campaign with (CampaignData.start_bones): three Ghoul regiments
## Converts (phase 8 Part 4, the Cult's economy, design E): a won battle gives the Cult's faction CONVERT_SHARE of the beaten
## men (living foes only, Campaign.convert_worth) and a town it takes CONVERT_TOWN[size] men. They wait in the faction's
## `converts` pool until placed (Campaign.place_converts) as free regiments of ECONOMY.convert_unit. First guess.
const CONVERT_SHARE := 0.15
const CONVERT_TOWN := { village = 40, town = 80, city = 140 }
const START_COAL := 80 # coal a coal faction (the Crown, note 72) starts a campaign with: two steam carts
const CITY_BONES := 20 # bones every city of a bones faction gives each round before its graveyard (its own dead; without it
# a Dead faction that has not fought yet could never hire: a Ghoul regiment costs 120 bones)
## The Beasts' horde camp (phase 8 Part 3 Task 1): an army that encamps carries a camp whose buildings, recruits and growth
## stand in for a town. CAMP_GROWTH growth a turn the army stays encamped; CAMP_LEVELS[i] the growth at which the camp
## reaches level i + 1 (so its Den, the core building, may be raised: Campaign.can_build_camp). First guesses, Ruling 6.
const CAMP_GROWTH := 4
const CAMP_LEVELS := [0, 20, 60]
## The Beasts' plunder economy (phase 8 Part 3 Task 2, design D): a horde's army in foe land (a cell within RAID_REACH of a
## town of another faction) may raid each turn for RAID_GOLD gold and RAID_MEAT meat (Campaign.raid, an order that ends
## the army's movement), and the raided town's income falls by RAID_INCOME_CUT while it is marked `raided_by` that turn.
## A town a horde beats in a siege is burned, not held: BURN_SHARE of its building worth as gold and BURN_MEAT, and it is
## left a neutral ruin any other faction may take and rebuild (a horde never holds a town). A horde feeds on meat: an army
## outside foe land costs HORDE_EAT meat per 100 men a turn, and a faction that cannot pay loses HORDE_STARVE of each
## hungry army's men a turn (one man a regiment stays, so no starve tick wipes it: Review Focus 2). A beaten camp gives
## CAMP_MEAT (Campaign._camp_loot). First guesses (design Ruling 6): Task 4 tunes them with scripted campaigns.
const RAID_REACH := 5 # cells (Chebyshev) from a foe town: a horde's foe land, where it raids and eats free (owner note 30: was 3)
const LAND_REACH := 3 # cells (Chebyshev) from a town: its own faction's land, where converts join an army and a besieger is supplied
const RAID_GOLD := 60
const RAID_MEAT := 40
const RAID_INCOME_CUT := 0.5 # share of a raided town's income lost that turn
const BURN_SHARE := 0.4 # share of a burned town's building worth taken as gold
const BURN_MEAT := 120
const HORDE_EAT := 2.0 # meat per 100 men per turn eaten in a horde's own land
const HORDE_STARVE := 0.1 # share of each troop type a hungry army loses a turn with no meat
const CAMP_MEAT := 60 # meat a beaten camp gives a horde
## The computer horde (CampaignAI._horde_order) marches for foe land to feed and raid while its store is under this many
## meat; at or above it, it may stay encamped to grow and hire. First guess (design Ruling 6).
const HORDE_MEAT_LOW := 80
## The computer horde (CampaignAI._horde_order) marches at a known target within this many turns of march; a farther one is
## left until its camp has nothing more to raise (it stays to grow, build and hire first). First guess (design Ruling 6).
const HORDE_NEAR := 2
const ARMY_POINTS := 8.0 # movement points per turn (CampaignData.MAP_TERRAIN costs)
## Armies within this Chebyshev distance of either fighter join its side of a field battle (Campaign._joiners).
const JOIN_REACH := 2
## How far a faction sees from its own armies and towns, in cells (Campaign.in_sight, through Campaign.sees_army); the
## ground at the viewer adds its MAP_TERRAIN `sight` (hills farther, forest less).
const TOLD_ROUND := 3 # cells round the nearest unclaimed town a person knows from the start (Campaign.open_campaign)
const SIGHT := { army = 8.0, town = 10.0 }

## Campaign weather (phase 10 Part 3, owner 2026-12-22): the year runs SEASONS, each TURNS_PER_SEASON rounds, from spring at
## turn 1. The map is cut into WEATHER_REGION-cell squares (a medium map has about 12, a small one 6); each region's weather is
## rolled from WEATHER_ODDS[season][the region's commonest ground] (weights over GameData.WEATHER kinds) one round ahead, so every
## faction sees tomorrow's weather. The weather block (GameData.WEATHER) sets the map cost of its cells and the sight there, and the
## battle fought in it.
const SEASONS: Array[String] = ["spring", "summer", "autumn", "winter"]
const TURNS_PER_SEASON := 6
const WEATHER_REGION := 40
const WEATHER_ODDS := {
	"spring": {
		plain = { clear = 5, rain = 3, fog = 4, storm = 1 },
		hills = { clear = 4, rain = 3, fog = 3, storm = 3 },
		forest = { clear = 4, rain = 3, fog = 4, storm = 1 },
		marsh = { clear = 3, rain = 3, fog = 6, storm = 1 },
	},
	"summer": {
		plain = { clear = 10, rain = 2, fog = 1, storm = 1 },
		hills = { clear = 8, rain = 2, fog = 1, storm = 3 },
		forest = { clear = 9, rain = 2, fog = 1, storm = 1 },
		marsh = { clear = 7, rain = 2, fog = 3, storm = 1 },
	},
	"autumn": {
		plain = { clear = 3, rain = 5, fog = 3, storm = 3 },
		hills = { clear = 2, rain = 4, fog = 2, storm = 5 },
		forest = { clear = 3, rain = 5, fog = 3, storm = 3 },
		marsh = { clear = 2, rain = 4, fog = 5, storm = 3 },
	},
	"winter": {
		plain = { clear = 3, rain = 1, fog = 2, storm = 6 },
		hills = { clear = 2, rain = 1, fog = 1, storm = 8 },
		forest = { clear = 3, rain = 1, fog = 2, storm = 5 },
		marsh = { clear = 2, rain = 1, fog = 4, storm = 5 },
	},
}
## Turns a computer faction keeps a foe army in mind after it leaves sight (CampaignAI): it may still march at where it
## was seen, no longer.
const AI_MEMORY := 2
## What one turn of marching costs an exploring computer army's score (CampaignAI.explore): a cell must hold this many
## more unseen cells per turn of the walk to be worth going to.
const AI_EXPLORE_COST := 4.0
## Strength pips on an army's pin (Campaign.strength_pips): its Lanchester strength over the median army's, under
## PIP_EDGES[0] is one pip, then one more at each edge, so the median army (ratio 1) has three and 5 is over the last
## edge. Strength is squared in the numbers: 0.35 is 0.6 of the median army's men, 2.8 is 1.7 times.
const PIP_EDGES := [0.35, 0.7, 1.4, 2.8]
const ATTACK_WARN_TURNS := 2 # a foe army whose target is this many turns (or fewer) from one of your cities is drawn and reported
const CAPTAIN_COST := 200 # gold to raise an army in a city with barracks (Campaign.raise_army); 1 + cities held at most
## Leaders of raised armies per faction key (GameData.FACTIONS): a living army of the faction never shares a name while
## one is free. Our own names, grimdark in mood. A faction with no entry here raises unnamed armies (Campaign.army_name).
const CAPTAIN_NAMES := {
	"humans": [
		"Aldric Vane",
		"Osric Hale",
		"Bertolf Grimm",
		"Wendel Marsh",
		"Corwin Ashby",
		"Hadrian Stoke",
		"Edric Thorne",
		"Godwin Kell",
	],
	"dead": [
		"Sexton Grael",
		"Morrow the Pale",
		"The Ashen Warden",
		"Vigil Cairn",
		"Old Mourn",
		"The Rot Abbot",
		"Gallow Kess",
		"The Hollow Reeve",
	],
	"crown": [
		"Rodrigo Vasceal",
		"Ines Caldera",
		"Tomas Quillon",
		"Baltasar Orrante",
		"Leonor Vexa",
		"Duarte Salvan",
		"Isidro Montefer",
		"Catalina Ruedo",
	],
	"cult": [
		"Brother Ashmael",
		"Mother Cinder",
		"Prior Vesper",
		"The Lamp Warden",
		"Sister Hollowgaze",
		"Father Pyre",
		"Deacon Marrow",
		"The Veiled Penitent",
	],
	"beasts": [
		"Gorehoof",
		"Bramblejaw",
		"Old Tusk",
		"Thornmaw",
		"Snarltusk",
		"Hollowhorn",
		"Runebark",
		"Bloodmane",
	],
}
## Heroes and their gear (phase D Part 2). HERO_XP[i]: experience to reach level i + 1, so the first at 0 and the level
## cap the table's size; HERO_HIRE types are offered when an army is raised, HERO_OFFER skills on a level-up; HERO_PACK
## is the spare items a hero's army carries; a hero-only army pays HERO_UPKEEP gold a turn (Campaign.upkeep).
const HERO_XP := [0, 100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200]
const HERO_XP_PER_MAN := 0.6 # experience per man the beaten side lost (split by the winners' men; tuned in Task 8)
const HERO_HIRE := 3 # hero types a raise-army screen offers
const HERO_OFFER := 3 # skills a level-up offers
const HERO_PACK := 4 # spare items an army's hero carries
const HERO_UPKEEP := 2.0 # gold a turn for an army of a hero and no troops
const HERO_WOUND_TURNS := 3 # a beaten hero is wounded this many turns (Campaign.hero_escape, the turn-start count-down)
const HERO_DEATH_CHANCE := 0.1 # a beaten hero dies with this chance (Campaign.hero_escape): main and deathless never do
## Neutral camps (phase D Part 2, Task 4): per map size, how many are placed, the guards' total men (`strength`, [min, max]:
## stronger farther from every home) and the cells kept free of a town (`gap`). `loot` is the odds each kind of loot is
## rolled when the map is made: an item, gold (x the beaten camp's strength), experience and a recruit regiment.
const CAMPS := {
	"small": {
		count = 3,
		strength = [30, 90],
		gap = 4,
		loot = { item = 0.5, gold = 0.9, xp = 0.7, recruits = 0.3 },
	},
	"medium": {
		count = 4,
		strength = [40, 120],
		gap = 4,
		loot = { item = 0.55, gold = 0.9, xp = 0.75, recruits = 0.35 },
	},
	"large": {
		count = 6,
		strength = [50, 160],
		gap = 5,
		loot = { item = 0.6, gold = 0.95, xp = 0.8, recruits = 0.4 },
	},
}
const CAMP_COLOUR := Color("#8c8c8c") # a camp's neutral grey (BattleSetup side colour)
## Most regiments one army holds (phase D Part 2 Task 4): a camp's recruits beyond this are lost, and the winner's pack
## drops its lowest item past HERO_PACK (Heroes.wear).
const ARMY_LIMIT := 8 # most regiments a camp's recruit may add at once (can_recruit_camp)
const ARMY_CAP := 20 # most regiments one army holds at all: the army panel's "n / 20" and an exchange target's room
const CAMP_GOLD_PER_MEN := 1.5 # gold a camp's loot is worth per guard (rolled at map time, x 1 + the hero's `loot`)
const CAMP_XP_PER_MEN := 1.0 # experience a camp's loot gives per guard
const LOOT_SHARE := 0.25 # the winner gets this share of the gold value of the loser's losses
const AUTO_RESOLVE_ODDS := 3.0 # only the scripted campaign bot (tests/scripted_campaign.gd) calculates at this ratio of squared (Lanchester) strengths or better (3 is about 1.7 x the troops); the panel offers Auto-resolve always
const AUTO_JITTER := 0.2 # a calculated battle's strength varies by up to this share
# Phase 4 Task 3 (bows 50 to 90 m, half the fire rate): re-fitted on the 12 shards re-fought: siege rng 6 -> 48, wall 1.5 -> 0.15,
# tower 25 -> 17, gate 0.25 -> 0.1; field rng 6 -> 12, loss 1.0 -> 0.8, rout keep 0.25 -> 0.15.
# Phase B: the gate, tower and wall weights were re-fitted on 80 setups (the 56 below plus 24 sieges with ladders and a hungry
# defender), see docs/decisions.md "Auto-resolve (phase B)".
# The class weights below were fitted to 56 fought battle setups (tests/auto_resolve_check.gd, docs/decisions.md
# "Auto-resolve (phase A)"): Humans and Dead only, six unit mixes (archer-, rider-, infantry-heavy Humans, three Dead mixes),
# field and village/town sieges with a level 1 wall and 2 towers. Another faction, a mix of other types or other walls
# need measuring again; pure ranged or pure cavalry armies are only covered by one mix each.
# Battle pace (owner 2026-11-21: troops hp x9, dmg x0.2, fresh charges, a man in the line keeps his foe): re-fitted on the
# 12 shards re-fought (gate x4 in battle): siege rng 48 -> 4, tower 17 -> 4, gate 0.1 -> 2.0 (grids); field rng 12 -> 2, cav 1 -> 0.5,
# loss 0.8 -> 2.0, rout keep 0.15 -> 0.2 (tests/auto_resolve_fit.gd). AUTO 23/24, AUTO_HOLDOUT 29/32, AUTO_SIEGE 14/24 (0.217: ladders and hunger it cannot read).
# Phase 6 Task 5 (troops hp x8.5, routs spread, loss_scale 0.95; fights re-run): only the field rout keep 0.2 -> 0.25 (loser_err 0.170 -> 0.134); a grid of
# 320 siege weight sets and 36 field sets found nothing better. AUTO 23/24 (0.171), AUTO_HOLDOUT 29/32 (0.177), AUTO_SIEGE 14/24 (0.224).
# Phase 7 Task 11 (Ruling 18, docs/decisions.md "Auto-resolve (phase 7)"): a mage counts its spell's ai_dps times `mage`, a sapper
# its dmg / attack_time times `siege`; an engine counts nothing (each ram lowers the counted gate instead, AUTO_RAM_GATE). Fitted on
# 8 roster setups (tests/auto_resolve_fit.gd -- --roster): siege mage 3 (the Corpse-Candles' siege loss), field mage 1 (flat from
# 0 to 1), siege 1 both (sappers as infantry: no setup moves with it), AUTO_RAM_GATE 0.25 (no value flips a setup; rams point that way).
# Phase 9 Part 3 Task 1: the way in counts for itself (AutoResolve._approach) instead of as hit points and wall factors, fitted on the
# sieges re-fought on 2026-12-22 (docs/decisions.md "Calculated sieges", tests/auto_resolve_fit.gd -- --siege).
const AUTO_SIEGE := {
	shots = 0.15, # the share of the garrison's and towers' damage per second that lands on men under the walls
	tower = 12.0, # a tower counts this many times its own damage per second
	men = 0.096, # the share of the attackers' blows that goes into the gate
	ram = 180.0, # gate hit points an engine takes a second, its walk to the gate included (one ram: a level 1 gate in 150 to 210 s)
	climb = 10.0, # seconds until men are over the wall with a ladder on every spot; half the ladders, twice as long
	time_max = 900.0, # a siege battle's limit in seconds
}
const AUTO_CLASS_DPS := { "inf": 1.0, "rng": 10.0, "cav": 0.3, "mage": 6.0, "siege": 1.0 } # a troop's damage per second counts this much by class
const AUTO_MANGONEL_TOWER := 0.5 # in a calculated siege each of the attacker's mangonels (engines that shoot) takes this share of the towers' counted damage (all of it at most); fitted in phase 7 Task 14 (tests/auto_resolve_check.gd AUTO_MANGONEL_FIT: 0, 0.125 ... 0.5, the lowest loss_err)
# A field battle (no city attacked) has its own numbers (docs/decisions.md "Auto-resolve (phase A)" Task 15 and "Auto-resolve (phase 3)"):
# the arena is twice as long and wide, and since phase 3 troops rout (morale), so they were re-fitted to 80 fought setups on the
# campaign's field (a river ground gets its river, the defender holds). Sieges keep the numbers above.
const AUTO_FIELD_CLASS_DPS := { "inf": 1.0, "rng": 6.0, "cav": 3.0, "mage": 1.0, "siege": 1.0 } # a field battle's class weights (phase E Task 11 re-fit, tests/auto_resolve_fit.gd: AUTO 22/24, HOLDOUT 29/32)
const AUTO_FIELD_LOSS := 0.7 # a calculated field battle's winner loses the square law's share to this power (under 1: flatter, a close winner pays more) (phase E Task 11 re-fit, tests/auto_resolve_fit.gd: AUTO 22/24, HOLDOUT 29/32)
const AUTO_MORALE_POWER := 0.0 # a field battle counts a troop's hit points (morale / MORALE.default) to this power (0: plain hit points; troops that break early count less, no morale in a siege) (phase E Task 11 re-fit, tests/auto_resolve_fit.gd: AUTO 22/24, HOLDOUT 29/32)
const AUTO_ROUT_KEEP := 0.5 # owner 2026-12-24 (task O; 0.75 before, 0.85 until 2026-12-20: fewer chase ping-pongs; not fitted to the fought shards); a calculated field battle's loser keeps this share of its troops (rounded down) and retreats; fitted to the fought loser's surviving share: 0.35 until phase 8 Part 2, 0.85 since (the beaten flee alive, `BattleSim.result` counts a fled man as a survivor, and the Dead's fear makes them flee; fought loser loss 0.52 -> 0.18; phase 8 Part 5, AUTO_LOSER 0.507 -> 0.122)
const AUTO_REACH_SHARE := 0.5 # phase 10 Part 3: the share of a shooter's lost reach (rain, fog) that costs its dps in a calculated battle (first guess, not fitted; clear weather is unchanged)
const AUTO_FEAR := 16.0 # phase 8 Part 5: in a field battle a side's hit points are divided by 1 + AUTO_FEAR x (the foe's mean `fear`) x (its own share of men who can feel fear); fitted on the fought field matchups with the shards of 2026-12-16 (plateau 12 to 24: AUTO 23/24, HOLDOUT 29/32, ROSTER 5/8; 0 gave AUTO 21/24, ROSTER 3/8)
const AUTO_RAISE_SHARE := 0.3 # phase 8 Part 2: a calculated battle estimates the winner's raised as min(its raisers' max, the foes' fallen x GameData.RAISE_CHANCE x this); the fought sim raises by chance (first guess)
## Phase D Part 2 Task 3: a hero's army effects in a calculated battle. Its `army_dmg` multiplies the side's strength by
## (1 + AUTO_HERO_DMG x army_dmg) and `army_morale` by (1 + AUTO_HERO_MORALE x army_morale); `army_armour` counts like the
## smithy (added to every troop's armour, AutoResolve._totals). Task 8 tunes them.
const AUTO_HERO_DMG := 1.0
const AUTO_HERO_MORALE := 0.5
const BATTLE_TERRAIN := 7 # terrain features around a siege, BATTLE_TERRAIN_GROW times the small ones of a preset (a field battle takes its node's GROUND instead)
const BATTLE_TERRAIN_GROW := 2.2
# What a field battle's ground is made of (MAP.nodes[].ground), see BattleSetup.ground_terrain: a few large features and smaller
# copses beside them, never on a deploy strip, at most GROUND_MAX_FEATURES in all. `cover` is the share of the arena the features
# cover, `weights` how likely each GameData.TERRAIN kind is for a large feature (the first is always the heaviest kind),
# `clumps` how many large features, `main_share` the share of the cover they take, `copses` how many small ones fill the rest
# beside each, up to `copse_reach` metres off its edge. The terrain is drawn from these and the battle seed.
const GROUND_MAX_FEATURES := 30
const GROUND := {
	"plain": {
		name = "Plain",
		cover = 0.16,
		weights = { hill = 2, forest = 2, marsh = 1 },
		clumps = 3,
		main_share = 0.85,
		copses = 1,
		copse_reach = 6.0,
	},
	"hills": {
		name = "Hills",
		cover = 0.28,
		weights = { hill = 6, forest = 2, marsh = 1 },
		clumps = 3,
		main_share = 0.85,
		copses = 2,
		copse_reach = 8.0,
	},
	"forest": {
		name = "Forest",
		cover = 0.32,
		weights = { hill = 2, forest = 6, marsh = 1 },
		clumps = 3,
		main_share = 0.85,
		copses = 2,
		copse_reach = 8.0,
	},
	"marsh": {
		name = "Marsh",
		cover = 0.28,
		weights = { hill = 1, forest = 2, marsh = 6 },
		clumps = 3,
		main_share = 0.85,
		copses = 2,
		copse_reach = 8.0,
	},
	# The plain's cover, fought across a river (BattleSetup.add_river): a road that crosses a river means a battle over
	# the crossing. Only a battle ground; marches ignore rivers (phase 6 adds the bridge rule with the map generator).
	"river": {
		name = "River",
		river = true,
		cover = 0.16,
		weights = { hill = 2, forest = 2, marsh = 1 },
		clumps = 3,
		main_share = 0.85,
		copses = 1,
		copse_reach = 6.0,
	},
}
# The quick battle builder (phase 7 Ruling 20, game/army_builder.gd): each side's gold budget to pick from (the default is about the
# `field` preset's armies), and what a ladder costs the besieger there (a wall and towers cost their BUILDINGS levels).
const QUICK_BUDGETS: Array[int] = [5000, 10000, 20000, 40000]
const QUICK_BUDGET_DEFAULT := 20000
const QUICK_LADDER_PRICE := 40
const GATE_REPAIR := 5000.0 # gate hit points a city repairs each round, up to its wall level's maximum
# A siege: the army stands on the city's node, rounds pass, the assault comes when it likes.
const FOOD := { "village": 4, "town": 6, "city": 8 } # rounds of food a city holds; a siege uses one per round, no siege refills one
const STARVE_SHARE := 0.15 # at food 0 the garrison loses this share of each troop type per round (at least one man each)
const SIEGE_ATTRITION := 0.03 # the besieger loses this share of each troop type per round (rounded: small groups lose none)
const LADDER_POINTS := 0.02 # ladder work per besieging soldier per round
const LADDER_COST := 10.0 # points per ladder
const LADDERS_TO_ASSAULT := 2 # ladders needed to assault (a unit with breaks_walls needs none)

## levels[n - 1] is the price of reaching level n, so levels.size() is the highest level; its `effect` is what level n
## gives, as shown in the town list (see effect_text). No building other than the keep may stand above the keep's level.
## income[n]: market gold per turn at level n. support[n]: troops a farm at level n supports besides SUPPORT_BASE. armour[n]: armour a smithy at level n adds to every troop of its faction in battle (Campaign.armour). gate_hp[n]: gate hit points at wall level n (0 = no wall).
## count[n]: towers standing at level n. requires: building key to the level it needs first. place = false: the building
## stands on no building place (the keep, the wall and gate, the towers have their own spots in CityLayouts); every other
## building holds one place of the city (CityLayouts places).
const BUILDINGS := {
	"keep": {
		name = "Keep",
		place = false,
		levels = [
			{ cost = 0, turns = 0, effect = "Other buildings up to level {level}" },
			{ cost = 300, turns = 3, effect = "Other buildings up to level {level}" },
			{ cost = 600, turns = 4, effect = "Other buildings up to level {level}" },
		],
	},
	"barracks": {
		name = "Barracks",
		promotes = true, # the building whose level is the tier a promotion needs (Campaign.promote reads this, not the key)
		levels = [
			{ cost = 150, turns = 2, effect = "Hires {troops}" },
			{ cost = 300, turns = 3, effect = "Promote troops to the next type" },
			{ cost = 500, turns = 4, effect = "Promote to veteran troops" },
		],
	},
	"range": {
		name = "Range",
		levels = [
			{ cost = 150, turns = 2, effect = "Hires {troops}" },
		],
	},
	"stable": {
		name = "Stable",
		levels = [
			{ cost = 150, turns = 2, effect = "Stalls and horses" },
			{ cost = 300, turns = 3, effect = "Hires {troops}" },
		],
	},
	"sanctum": {
		name = "Sanctum",
		levels = [
			{ cost = 250, turns = 3, effect = "Hires {troops}" },
			{ cost = 450, turns = 4, effect = "Hires {troops}" },
		],
	},
	"workshop": {
		name = "Siege workshop",
		levels = [
			{ cost = 200, turns = 3, effect = "Hires {troops}" },
			{ cost = 400, turns = 3, effect = "Hires {troops}" },
		],
	},
	"market": {
		name = "Market",
		income = [0, 40, 80],
		levels = [
			{ cost = 100, turns = 2, effect = "+{income} gold a turn" },
			{ cost = 250, turns = 3, effect = "+{income} gold a turn" },
		],
	},
	"farm": {
		name = "Farm",
		support = [0, 100, 250, 400],
		levels = [
			{ cost = 120, turns = 2, effect = "Supports {support} more troops" },
			{ cost = 200, turns = 3, effect = "Supports {support} more troops" },
			{ cost = 300, turns = 3, effect = "Supports {support} more troops" },
		],
	},
	"smithy": {
		name = "Smithy",
		armour = [0, 1, 2],
		levels = [
			{ cost = 200, turns = 3, effect = "+{armour} armour for all troops" },
			{ cost = 400, turns = 4, effect = "+{armour} armour for all troops" },
		],
	},
	"wall": {
		name = "Wall and gate",
		place = false,
		gate_hp = [0.0, 30000.0, 60000.0],
		section_hp = [0.0, 6000.0, 9000.0], # a wall section's hit points by the wall level (x GameData.GATE_HP_SCALE and the size in battle; only a Mangonel breaks one, phase 7 Task 14b)
		levels = [
			{ cost = 200, turns = 3, effect = "Gate with {gate_hp} hp" },
			{ cost = 400, turns = 4, effect = "Gate with {gate_hp} hp" },
		],
	},
	"towers": {
		name = "Towers",
		place = false,
		count = [0, 2, 4],
		tower_hp = [0.0, 9000.0, 13500.0], # a tower's hit points by the WALL's level (x GameData.GATE_HP_SCALE and the size in battle; phase 7 Ruling 13)
		requires = { wall = 1 },
		levels = [
			{ cost = 250, turns = 3, effect = "{count} towers shoot attackers" },
			{ cost = 400, turns = 3, effect = "{count} towers shoot attackers" },
		],
	},
}


## Per-faction building sets (phase 8 Part 1). `buildings_of` gives the base BUILDINGS laid over by the faction's own
## blocks. A block here replaces the base block of the same key; a new key adds a building; a block `{ removed = true }`
## takes one away. A faction's difference is this data, never a code branch. The Dead's keep and its graveyard carry the
## `binding` cap and the graveyard the `bones_income` (design C); the keep's block repeats the base one so the cap sits on
## the building that stands in every city.
static var FACTION_BUILDINGS := {
	"dead": {
		"keep": {
			name = "Keep",
			place = false,
			binding = [0, 600, 1500, 2000], # men bound by the keep: level 2 (the Dead home) holds the 1400 start men with room
			levels = [
				{ cost = 0, turns = 0, effect = "Other buildings up to level {level}; {binding} bound troops" },
				{ cost = 300, turns = 3, effect = "Other buildings up to level {level}; {binding} bound troops" },
				{ cost = 600, turns = 4, effect = "Other buildings up to level {level}; {binding} bound troops" },
			],
		},
		"graveyard": {
			name = "Graveyard",
			bones_income = [0, 20, 40, 70],
			binding = [0, 200, 400, 600],
			levels = [
				{ cost = 120, turns = 2, effect = "{bones_income} bones a turn, {binding} bound troops" },
				{ cost = 220, turns = 3, effect = "{bones_income} bones a turn, {binding} bound troops" },
				{ cost = 320, turns = 3, effect = "{bones_income} bones a turn, {binding} bound troops" },
			],
		},
		"farm": { removed = true }, # the Dead eat nothing: binding, not food, caps them
	},
	# The Sun-Forged Crown (note 72): the base set under its own names, and a mine for the coal its machines are built with and burn.
	"crown": {
		"barracks": {
			name = "Drill Yard",
			promotes = true,
			levels = [
				{ cost = 150, turns = 2, effect = "Hires {troops}" },
				{ cost = 300, turns = 3, effect = "Promote troops to the next type" },
			],
		},
		"range": {
			name = "Shooting Ground",
			levels = [
				{ cost = 150, turns = 2, effect = "Hires {troops}" },
			],
		},
		"stable": {
			name = "Riding School",
			levels = [
				{ cost = 200, turns = 3, effect = "Hires {troops}" },
			],
		},
		"sanctum": {
			name = "Engineers' Hall",
			levels = [
				{ cost = 250, turns = 3, effect = "Hires {troops}" },
				{ cost = 450, turns = 4, effect = "Hires {troops}" },
			],
		},
		"workshop": {
			name = "Foundry",
			levels = [
				{ cost = 250, turns = 3, effect = "Hires {troops}" },
				{ cost = 400, turns = 3, effect = "Hires {troops}" },
			],
		},
		"coal_mine": {
			name = "Coal Mine",
			coal_income = [0, 12, 24, 40],
			income = [0, 20, 35, 50], # what is not burnt is sold: Crown troops cost about twice a man of the others
			levels = [
				{ cost = 120, turns = 2, effect = "{coal_income} coal and +{income} gold a turn" },
				{ cost = 220, turns = 3, effect = "{coal_income} coal and +{income} gold a turn" },
				{ cost = 320, turns = 3, effect = "{coal_income} coal and +{income} gold a turn" },
			],
		},
	},
	# The Beasts hold no towns (design D): every army carries its own camp, and its buildings are the Beasts' own set,
	# laid over the base one. `den` is the camp's core (a Keep's role: it caps the others, its levels gated by the camp's
	# growth); `pens` hires and promotes the troops (a Barracks' role, the faction's `promotes` building); `run`, `stone_pit`
	# and `totem` are the stable, siege workshop and armour roles. Every base building a camp does not use is removed, so a
	# camp offers only these.
	"beasts": {
		"den": {
			name = "Den",
			place = false,
			core = true, # the camp's core building (the Keep's role): Campaign.can_build_camp
			levels = [
				{ cost = 0, turns = 0, effect = "Other camp buildings up to level {level}" },
				{ cost = 300, turns = 3, effect = "Other camp buildings up to level {level}" },
				{ cost = 600, turns = 4, effect = "Other camp buildings up to level {level}" },
			],
		},
		"pens": {
			name = "Pens",
			promotes = true, # the camp building whose level is the tier a promotion needs (Campaign.promote)
			levels = [
				{ cost = 150, turns = 2, effect = "Hires {troops}" },
				{ cost = 300, turns = 3, effect = "Promote troops to the next type" },
				{ cost = 500, turns = 4, effect = "Promote to veteran troops" },
			],
		},
		"run": {
			name = "Run",
			levels = [
				{ cost = 150, turns = 2, effect = "Stalls for the centaurs" },
				{ cost = 300, turns = 3, effect = "Hires {troops}" },
			],
		},
		"stone_pit": {
			name = "Stone Pit",
			levels = [
				{ cost = 200, turns = 3, effect = "Hires {troops}" },
			],
		},
		"totem": {
			name = "Totem",
			armour = [0, 1, 2],
			levels = [
				{ cost = 200, turns = 3, effect = "+{armour} armour for all troops" },
				{ cost = 400, turns = 4, effect = "+{armour} armour for all troops" },
			],
		},
		"keep": { removed = true },
		"barracks": { removed = true },
		"stable": { removed = true },
		"workshop": { removed = true },
		"smithy": { removed = true },
		"market": { removed = true },
		"farm": { removed = true },
		"wall": { removed = true },
		"towers": { removed = true },
		"range": { removed = true },
		"sanctum": { removed = true },
	},
	# The Cult's own building set (phase 8 Part 4, design E): the base roles under the faction's names, laid over the base
	# set. `pyre_yard` hires and promotes the troops (the Barracks' role, the `promotes` building), `penitent_hall` hires the
	# ranged (the Range), `temple` the priests and summoners (the Sanctum), `martyr_works` the rams (the Siege workshop). The
	# Cult has no cavalry, so no stable. The keep, market, farm, smithy, wall and towers are the base ones.
	"cult": {
		"pyre_yard": {
			name = "Pyre Yard",
			piece = "barracks", # the kit model that stands for it in a fought town (default: its own key)
			promotes = true,
			levels = [
				{ cost = 150, turns = 2, effect = "Hires {troops}" },
				{ cost = 300, turns = 3, effect = "Promote troops to the next type" },
				{ cost = 500, turns = 4, effect = "Promote to veteran troops" },
			],
		},
		"penitent_hall": {
			name = "Penitent Hall",
			piece = "range",
			levels = [
				{ cost = 150, turns = 2, effect = "Hires {troops}" },
			],
		},
		"temple": {
			name = "Temple",
			piece = "sanctum",
			levels = [
				{ cost = 250, turns = 3, effect = "Hires {troops}" },
				{ cost = 450, turns = 4, effect = "Hires {troops}" },
			],
		},
		"martyr_works": {
			name = "Martyr Works",
			piece = "workshop",
			levels = [
				{ cost = 200, turns = 3, effect = "Hires {troops}" },
			],
		},
		"barracks": { removed = true },
		"range": { removed = true },
		"sanctum": { removed = true },
		"workshop": { removed = true },
		"stable": { removed = true },
	},
}
static var _buildings_cache := { }


## The building set of faction `kind`: the base BUILDINGS with FACTION_BUILDINGS[kind] laid over it. "" is the base set
## (a neutral town). Cached per kind: clear_building_cache() after a change (a test that edits FACTION_BUILDINGS).
static func buildings_of(kind: String) -> Dictionary:
	if _buildings_cache.has(kind):
		return _buildings_cache[kind]
	var out := { }
	for k: String in BUILDINGS:
		out[k] = BUILDINGS[k]
	for k: String in FACTION_BUILDINGS.get(kind, { }):
		var block: Dictionary = FACTION_BUILDINGS[kind][k]
		if block.get("removed", false):
			out.erase(k)
		else:
			out[k] = block
	_buildings_cache[kind] = out
	return out


## The block of building `key` in faction `kind`'s set, { } when its set has no such building.
static func building(kind: String, key: String) -> Dictionary:
	return buildings_of(kind).get(key, { })


## The key in `kind`'s set whose block marks `promotes = true` (the building a promotion needs at its level; today the
## barracks), "" when its set has none. Campaign.promote reads this instead of the key "barracks".
static func promotes_key(kind: String) -> String:
	var set := buildings_of(kind)
	for k: String in set:
		if set[k].get("promotes", false):
			return k
	return ""


## The key in `kind`'s set whose block marks `core = true` (a horde camp's Den, the building its other buildings may not
## outgrow: Campaign.can_build_camp), "" when its set has none. Nothing names the key (data, phase 8 Part 3).
static func camp_core(kind: String) -> String:
	var set := buildings_of(kind)
	for k: String in set:
		if set[k].get("core", false):
			return k
	return ""


## Drops the cached building sets (after editing FACTION_BUILDINGS).
static func clear_building_cache() -> void:
	_buildings_cache.clear()


## Whether building `key` holds one of the city's building places in faction `kind`'s set.
static func needs_place(key: String, kind := "") -> bool:
	return building(kind, key).get("place", true)


## What `key` gives at `level` (1 to its highest) in one short line: the effect template with the numbers of that level
## from the building's own arrays, so the text cannot drift from the rules.
static func effect_text(key: String, level: int, kind := "") -> String:
	var b: Dictionary = building(kind, key)
	var troops: Array[String] = [] # what the faction may hire from this level on
	level = mini(level, b.levels.size()) # an older save may hold a level the data has dropped (the Stone Pit's second)
	for tier: Array in GameData.FACTIONS[kind if kind != "" else "humans"].recruits:
		for unit: String in tier:
			var need: Dictionary = GameData.UNITS[unit].get("recruit", { })
			if need.get("building", "") == key and int(need.level) == level:
				troops.append(GameData.UNITS[unit].name)
	var text: String = b.levels[level - 1].effect
	if not troops.is_empty() and not "{troops}" in text: # a level that also promotes
		text += "; hires {troops}"
	return text.format(
		{
			troops = ", ".join(troops),
			level = level,
			income = _at(b.get("income", []), level),
			bones_income = _at(b.get("bones_income", []), level),
			coal_income = _at(b.get("coal_income", []), level),
			binding = _at(b.get("binding", []), level),
			support = _at(b.get("support", []), level),
			armour = _at(b.get("armour", []), level),
			gate_hp = _at(b.get("gate_hp", []), level),
			count = _at(b.get("count", []), level),
		}
	)


static func _at(values: Array, level: int) -> int:
	return int(values[level]) if level < values.size() else 0


## Per-faction economy switches (phase 8 Part 1). `economy` gives the Humans' block (gold and food) for a kind with none.
## Each rule is one function any faction's block may name: `food` = the food-support rule (farms and upkeep), `upkeep` =
## troops pay gold upkeep and desert when it cannot be paid, `bones` = bones from the fallen and from graveyards (a troop's
## `bones` price, Campaign.bone_price), `binding` = the faction's men are capped by its buildings' `binding` lists,
## `horde` = the faction holds no towns and its armies carry a camp (phase 8 Part 3), `meat` = it raided and eats meat.
const ECONOMY := {
	"crown": {
		coal = true, # its machines cost coal (`coal` in GameData.UNITS) and burn it on the march (`burn`); a coal mine gives it
	},
	"dead": {
		food = false,
		upkeep = false,
		bones = true,
		binding = true,
	},
	"beasts": {
		upkeep = false, # no gold upkeep either (BUG-04: army_upkeep showed it while upkeep() was 0)
		food = false, # a horde eats free in foe land and from its meat elsewhere, never from a town (design D)
		horde = true, # no towns: every army carries its own camp (Campaign.is_horde, encamp, recruit_camp)
		meat = true, # its second store: taken by raiding and burning, spent on feeding the horde (phase 8 Part 3 Task 2)
	},
	"cult": {
		converts = true, # beaten living foes and taken towns give converts (Campaign.apply_result, place_converts)
		convert_unit = "zealot", # the troop a convert becomes, one full regiment at a time
	},
}


## The camp level a growth total has reached: CAMP_LEVELS[i] is the growth for level i + 1, so level 1 at 0. Phase 8
## Part 3 Task 1.
static func camp_level(growth: int) -> int:
	var lvl := 1
	for i in CAMP_LEVELS.size():
		if growth >= CAMP_LEVELS[i]:
			lvl = i + 1
	return lvl


## The bones a faction of `kind` starts a campaign with: START_BONES for a faction whose economy runs on bones, else 0.
static func start_bones(kind: String) -> int:
	return START_BONES if economy(kind).get("bones", false) else 0


## The coal a faction of `kind` starts a campaign with: START_COAL for one whose machines need it, else 0.
static func start_coal(kind: String) -> int:
	return START_COAL if economy(kind).get("coal", false) else 0


## The economy of faction `kind`, its rules as switches; a kind with no block is the Humans' (`{ food = true }`).
static func economy(kind: String) -> Dictionary:
	var e: Dictionary = ECONOMY.get(kind, { })
	if e.has("food"):
		return e
	var out := e.duplicate()
	out.food = true
	return out


## The fixed map, 1000 x 600 map units. A node with a city name is a city, "" is a road stop. `seed` places the
## map's drawn mountains and forests and its parchment stains (ui/map_screen.gd); a generated map brings its own.
## `ground` is what a field battle on the node is fought on (GROUND), chosen to match the drawing near the node:
## mountains -> hills, a wood -> forest, nothing near -> plain; the stops on the roads 1-6-7 and 10-11-9 are river fords (river). Saint Orrin's Ruin sits in the pale water stains: marsh.
## City names are the owner's (docs/decisions.md "Names and screens"); change them here only.
const MAP := {
	seed = 1307,
	nodes = [
		{ pos = Vector2(150, 420), city = "Harrowgate", ground = "plain" }, # 0
		{ pos = Vector2(480, 300), city = "Saint Orrin's Ruin", ground = "marsh" }, # 1
		{ pos = Vector2(860, 140), city = "Vellmoor", ground = "plain" }, # 2
		{ pos = Vector2(840, 470), city = "Duskhallow", ground = "plain" }, # 3
		{ pos = Vector2(280, 380), city = "", ground = "forest" }, # 4
		{ pos = Vector2(335, 345), city = "", ground = "hills" }, # 5
		{ pos = Vector2(600, 230), city = "", ground = "river" }, # 6
		{ pos = Vector2(730, 170), city = "", ground = "hills" }, # 7
		{ pos = Vector2(610, 400), city = "", ground = "forest" }, # 8
		{ pos = Vector2(720, 460), city = "", ground = "hills" }, # 9
		{ pos = Vector2(330, 520), city = "", ground = "plain" }, # 10
		{ pos = Vector2(560, 540), city = "", ground = "river" }, # 11
		{ pos = Vector2(900, 300), city = "", ground = "forest" }, # 12
	],
	roads = [
		[0, 4],
		[4, 5],
		[5, 1],
		[1, 6],
		[6, 7],
		[7, 2],
		[1, 8],
		[8, 9],
		[9, 3],
		[0, 10],
		[10, 11],
		[11, 9],
		[2, 12],
		[12, 3],
	],
}

## The land grid (campaign/map_grid.gd, phase D Task 1): map units per cell, the ground kinds with their move costs and
## what a field battle on them is fought on, and how many fords lie on each river besides the road bridges. Starting
## values: Task 8 tunes them. `battle` is a GROUND key; `sight` adds cells to sight from that cell.
const MAP_CELL := 10.0
const MAP_TERRAIN := {
	plain = { cost = 1.0, battle = "plain" },
	hills = { cost = 1.6, battle = "hills", sight = 2 },
	forest = { cost = 1.8, battle = "forest", sight = -1 },
	marsh = { cost = 2.5, battle = "marsh" },
	road = { cost = 0.6 },
	ford = { cost = 3.0 },
}
## Generated maps (campaign/map_gen.gd, phase 6 Ruling 8; phase D Task 1). Per size: `cities` (the towns, homes
## included), the map `rect` size, `city_gap` (no two towns closer; about two turns' march), `rivers` across the map and
## `factions` [min, max, default] (Ruling 9). The land itself comes from noise in MapGrid.
const MAP_SIZES := {
	"small": {
		name = "Small",
		cities = 7,
		rect = Vector2(1000, 600),
		city_gap = 200.0,
		rivers = 1,
		factions = [2, 3, 2],
	},
	"medium": {
		name = "Medium",
		cities = 9,
		rect = Vector2(1000, 600),
		city_gap = 180.0,
		rivers = 2,
		factions = [2, 4, 3],
	},
	"large": {
		name = "Large",
		cities = 14,
		rect = Vector2(1400, 840),
		city_gap = 210.0,
		rivers = 2,
		factions = [2, 6, 4],
	},
}
const MAP_FORDS := { small = 1, medium = 2, large = 3 } # fords per river besides the bridges where a road crosses
const MAP_MIN_GAP := 55.0 # no two towns closer; towns keep this far from a river too
const MAP_HOME_GAP := { small = 2, medium = 2, large = 2 } # road steps (town to town) at least between two factions' home cities
## Names for a generated map's cities, drawn by its seed (the first four are the owner's placeholders, see MAP).
const MAP_CITY_NAMES := [
	"Harrowgate", "Saint Orrin's Ruin", "Vellmoor", "Duskhallow", "Gallowmere", "Ashenford", "Mourncliff", "Thornwold",
	"Saltmarrow", "Wraithmoor", "Emberfall", "Cinderhold", "Rookhaven", "Bleakstone", "Hollowmere", "Weeping Cross",
	"Graveholm", "Sorrowgate", "Ironmarch", "Blackwater Keep", "Corvin's Rest", "Lanternfall", "Mirehollow",
	"Saint Vey's Hold",
]
## A neutral city's garrison by its size (Ruling 9: village near the homes, town mid, city far).
const NEUTRAL_GARRISON := {
	village = { recruit = 40, hunter = 20 },
	town = { recruit = 60, spearman = 20, hunter = 20 },
	city = { recruit = 20, spearman = 50, archer = 20, squire = 10 },
}

## A neutral city's buildings and the key its garrison fights under (a battle side's `faction`; not in GameData.FACTIONS, so it
## takes the plain side colour and the name "Neutral").
const NEUTRAL_BUILDINGS := { keep = 1, barracks = 0, market = 0, wall = 0 }
const NEUTRAL_KEY := "neutral"
const UNOWNED := Color("#6b6a5c") # the colour of a city and a side that no faction holds
## What a faction of each kind starts a generated campaign with (Ruling 9): gold, its home town's buildings and garrison, and
## its one army (with the kind's hero, else a captain from CAPTAIN_NAMES). Rivals of a kind start as the kind does. `town`
## false: the faction holds no town (the Beasts' horde, phase 8 Part 3): Campaign.setup gives it its army alone.
const HOME := {
	"humans": {
		gold = 400,
		buildings = { keep = 1, barracks = 1, range = 1, market = 1, wall = 1 },
		garrison = { recruit = 60, hunter = 40 },
		army = { spearman = 60, recruit = 60, archer = 40, hunter = 40, squire = 30 },
	},
	"dead": {
		gold = 300,
		buildings = { keep = 2, barracks = 2, range = 1, stable = 2, market = 1, wall = 1, graveyard = 1 },
		garrison = { swarm = 200, shooter = 20, charger = 15 }, # PLAY-12: was 300 / 30 / 20 each (700 men to the Humans' 330)
		army = { swarm = 200, shooter = 20, charger = 15 },
	},
	"beasts": {
		gold = 800, # no town income: the horde starts with its plunder chest (phase 8 Part 3 Task 4 tune)
		meat = 300, # its herds: the start host eats 4 a turn at home, so it can camp and grow before it must raid
		town = false, # a horde: no town, no garrison, one army that carries its camp (phase 8 Part 3)
		army = { brute = 120, centaur = 40, war_hound = 40 }, # its whole host: a town faction also has a garrison
	},
	"cult": {
		gold = 400,
		buildings = { keep = 1, pyre_yard = 1, penitent_hall = 1, market = 1, wall = 1 },
		garrison = { zealot = 60, slinger = 40 },
		army = { zealot = 120, slinger = 60, pyre_priest = 4 },
	},
	"crown": { # few, dear men and one steam cart
		gold = 400,
		buildings = { keep = 1, barracks = 1, range = 1, market = 1, wall = 1, coal_mine = 1 },
		garrison = { pikeman = 60, musketeer = 30 },
		army = { pikeman = 60, musketeer = 60, pistoleer = 20, ribauldequin = 1 },
	},
}

## A new campaign. factions[i].home and cities[].node are map node indices; cities[].owner is a factions index
## (-1 = nobody). A battle with the starting army is about 1000 units at battle size 1.
const START := {
	factions = [
		{ key = "humans", controller = "human", gold = 400, home = 0 },
		{ key = "dead", controller = "ai", gold = 300, home = 2 },
	],
	cities = [
		{
			node = 0,
			owner = 0,
			size = "town",
			buildings = { keep = 1, barracks = 1, range = 1, market = 1, wall = 1 },
			garrison = { recruit = 60, hunter = 40 },
		},
		{
			node = 1,
			owner = -1,
			size = "village",
			buildings = { keep = 1, barracks = 0, market = 0, wall = 0 },
			garrison = { },
		},
		{
			node = 2,
			owner = 1,
			size = "city",
			buildings = { keep = 2, barracks = 2, range = 1, stable = 2, market = 1, wall = 1 },
			garrison = { swarm = 600, shooter = 60, charger = 40 },
		},
		{
			node = 3,
			owner = 1,
			size = "town",
			buildings = { keep = 2, barracks = 2, range = 1, stable = 2, market = 1, wall = 1 },
			garrison = { swarm = 600, shooter = 60, charger = 40 },
		},
	],
	armies = [
		{
			faction = 0,
			hero = "hero",
			node = 0,
			units = { spearman = 60, recruit = 60, archer = 40, hunter = 40, squire = 30 },
		},
	],
}

## The computer's campaign turn: first attack on this turn, then every attack_every turns, keeping keep_home of
## each garrison at home. Every army plans each turn (CampaignAI.best_target, phase 6 Ruling 11): of the cities it does
## not own (neutral or any other faction's, the person's no more than a computer's) it attacks only one at attack_odds or
## better: odds are a ratio of Lanchester (squared) strengths (Campaign.odds), so 1.3 x the strength is 1.3 x 1.3. It
## picks the best score: city_value of the city's size x the odds (counted up to odds_cap: a sure win is a sure win) /
## (1 + road steps) ^ step_power, so a weak near city comes before a far strong one. A foe army within threat_steps road
## steps whose odds against a city (its defence as it stands) are threat_odds or better threatens it: the city keeps its
## garrison home, and an army of the city's faction that gets there no later than the foe marches back. Pressure: from
## turn pressure_turn a computer faction's income grows by pressure_rate of itself a turn (linear), up to the difficulty's pressure_cap
## times (design 8: waiting is not safe). A besieger (it has the ladders, or Chargers)
## assaults at assault_odds or better (the odds of the army against the city with its walls, gate, towers and hunger),
## else waits; it lifts the siege and marches home when its army is below give_up_share of what it began with. A
## besieged city's computer owner sallies at sally_odds or better (the odds of its men in the open field).
## Its economy (CampaignAI.economy): farm_near: it builds a farm (any building with `support`) once its troops weigh
## this share of the support (and then before a market); upkeep_share: it hires no troops that would put its upkeep above this share of its income; min_garrison:
## men a city needs to send an army out. mage_share: it hires no mage once its mages are this share of its men. rams:
## it hires siege troops (rams, sappers) while its muster city holds fewer than this many batches of them (a batch is
## one ram or ten sappers); a sortie takes them all. promote_keep: gold it keeps back from promotions (Ruling 7).
const AI := {
	farm_near = 0.8,
	upkeep_share = 0.6,
	min_garrison = 150,
	mage_share = 0.05,
	rams = 2,
	promote_keep = 300,
	first_attack_turn = 3,
	attack_every = 2,
	keep_home = 0.25,
	attack_odds = 1.3 * 1.3,
	threat_steps = 2,
	threat_odds = 0.5 * 0.5,
	odds_cap = 4.0,
	city_value = { village = 1.0, town = 2.0, city = 3.0 },
	step_power = 1.5,
	pressure_turn = 15,
	pressure_rate = 0.03,
	## PLAY-12: the cap of the income pressure is the difficulty's (AI_LEVELS pressure_cap: easy 1 = none, normal 1.5, hard 2).
	assault_odds = 1.3 * 1.3,
	sally_odds = 1.5 * 1.5,
	give_up_share = 0.5,
	## A besieger lifts the siege (and marches home, or storms if held ground blocks the retreat) once the siege has run
	## this many rounds: no war stalls (phase D Task 8).
	siege_max_turns = 4,
	## ... or this many while the besieger is supplied (an own town within LAND_REACH, or a horde with its camp): the city's
	## food runs out (FOOD: village 4, town 6, city 8 rounds) before the siege is given up (PLAY-12).
	siege_max_turns_supplied = 7,
	## Heroes and camps (phase D Part 2 Task 5). camp_worth: what each kind of loot a seen camp is known to guard is
	## worth to the computer (CampaignAI.best_camp), on the scale of city_value; hire_weights: what the computer wants
	## of a hero type's `start` effect (CampaignAI.pick_hire), an effect kind to its weight.
	camp_worth = { gold = 1.5, xp = 1.8, item = 2.5, recruits = 3.0 }, # PLAY-13: item was 4.5, above a city (3.0)
	hire_weights = {
		hero_dmg = 1.0,
		hero_hp = 1.0,
		army_dmg = 2.0,
		army_armour = 1.5,
		army_speed = 1.0,
		army_morale = 1.5,
		spell_power = 1.5,
		summon_max = 1.5,
		points = 1.0,
		sight = 1.0,
		upkeep = 1.0,
		loot = 1.0,
	},
}

## The difficulty levels (phase 8 Part 1, design B): `name` for the screen and the decision knobs each level runs
## (CampaignData.ai_level; the campaign AI, CampaignAI, and the battle AI, SideAI). Difficulty changes the computer's
## decisions, never its starting gold, troops, sight or knowledge (owner): no knob here names a resource, and a test
## keeps that true. The one exception is the late-game income pressure (AI.pressure_turn, Campaign.pressure): its cap
## is the level's `pressure_cap` (easy 1 = none, normal 1.5, hard 2; PLAY-12, BUG-55). Normal is the computer's today, its every knob read from the current AI constants so its code
## path is the one that ran before this table; a knob that is false or 0 at a level leaves today's code path untouched.
## `siege_fronts`: on how many sides of a town the battle AI attacks at once (SideAI.deploy_siege).
## `attack_odds`: odds the campaign AI needs to attack (easy attacks at 0.8 x normal, a lower bar: at worse odds).
## `camp_raids`: whether it raids seen camps (easy false). `flank`: the battle AI's flank plan (easy false).
## `gather`: wait for a second army before a target stronger than one army (hard). `defend`: send the nearest army home
## when a known foe can reach an own town next turn (hard). `reserve`: share of front bands held behind the line in a
## field battle (hard 0.15). `focus`: every band the battle AI aims at shares one target (hard). `fit_skills`: skill and
## item picks weighted by the army's needs, not only the hero type (hard). `retreat_hero`: a hero of level 3 or higher
## refuses an attack under these odds (hard 1.2; 0 keeps today's charge). Phase 8 Part 5 Task 3: `weak_bias`: the odds
## count to the power 1 + this in a town's score, so the weakest seen town wins over a richer, harder one (hard 0.5).
## `flank_engaged`: the share of the infantry in contact that sends the riders in (hard 0.1: earlier). `clump`: a mage
## casts an area spell at the foe group that covers the most foes, not the nearest (hard). `ability_bands`: the hero uses
## a ready ability when this many foe bands are near it (hard 3; 0 never, as before). `patient`: at even odds the side that
## would attack (not the holder) holds and shoots instead, until the stall rule closes (hard; measured on the mirror,
## the one knob that wins it). The ranged bands no longer follow `focus` into the melee: that lost the mirror.
const AI_LEVELS := {
	easy = {
		name = "Easy",
		siege_fronts = 1,
		attack_odds = AI.attack_odds * 0.8,
		camp_raids = false,
		flank = false,
		gather = false,
		defend = false,
		reserve = 0.0,
		focus = false,
		fit_skills = false,
		retreat_hero = 0.0,
		weak_bias = 0.0,
		flank_engaged = GameData.AI_FLANK_ENGAGED,
		clump = false,
		ability_bands = 0,
		patient = false,
		pressure_cap = 1.0, # PLAY-12: the most the computer's income pressure reaches (easy 1 = none; AI.pressure_turn and pressure_rate set when and how fast)
	},
	normal = {
		name = "Normal",
		siege_fronts = 2,
		attack_odds = AI.attack_odds,
		camp_raids = true,
		flank = true,
		gather = false,
		defend = false,
		reserve = 0.0,
		focus = false,
		fit_skills = false,
		retreat_hero = 0.0,
		weak_bias = 0.0,
		flank_engaged = GameData.AI_FLANK_ENGAGED,
		clump = false,
		ability_bands = 0,
		patient = false,
		pressure_cap = 1.5, # PLAY-12: the most the computer's income pressure reaches (easy 1 = none; AI.pressure_turn and pressure_rate set when and how fast)
	},
	hard = {
		name = "Hard",
		siege_fronts = 3,
		attack_odds = AI.attack_odds,
		camp_raids = true,
		flank = true,
		gather = true,
		defend = true,
		reserve = 0.15,
		focus = true,
		fit_skills = true,
		retreat_hero = 1.2,
		weak_bias = 0.5,
		flank_engaged = 0.1,
		clump = true,
		ability_bands = 3,
		patient = true,
		pressure_cap = 2.0, # PLAY-12: the most the computer's income pressure reaches (easy 1 = none; AI.pressure_turn and pressure_rate set when and how fast)
	},
}


## The decision knobs of a difficulty level (CampaignData.AI_LEVELS), for a CampaignState (its `difficulty`) or the
## level key itself. An unknown key (or a state with a stale one) reads as normal, so a battle or a turn always has knobs.
static func ai_level(state_or_level) -> Dictionary:
	var level := ""
	if state_or_level is String or state_or_level is StringName:
		level = String(state_or_level)
	elif state_or_level != null:
		level = String(state_or_level.difficulty)
	return AI_LEVELS.get(level, AI_LEVELS.normal)
