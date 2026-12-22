class_name SimSide
extends RefCounted
## One side of a battle. controller is a setting ("human" or "ai"); every side works the same either way.
## A band is a regiment (phase E): made once at spawn (or by a summon cast), never split or merged by an order; every
## troop is in exactly one (SimUnit.band), the hero and structures in none.
## facing is the follow formation's heading (towards the hero's nearest enemy).

var index: int
var faction: String
## Phase 8 Part 2: the troop this side's `raise` units turn the fallen into (BattleSetup side `raise_key`; "" none).
var raise_key := ""
var controller: String
## The difficulty knobs this side's computer decides at (BattleSetup side `ai_level`): CampaignData.ai_level. Empty reads
## as normal (SideAI.knobs), so a hand-made setup is the computer's today.
var ai_level := { }
var title := "" # the side's own name (BattleSetup side `name`); "" = name it by its faction kind
var colour := Color(0, 0, 0, 0) # the side's own colour (side `colour`); alpha 0 = none, colour it by its faction kind
var hungry := false # a starving side (a besieged city at food 0): every unit it spawns deals GameData.HUNGRY_DMG of its damage
var smithy := 0 # armour BattleSim.spawn adds to every troop and the hero of this side (BattleSetup side `smithy`)
## The hero's battle effects (BattleSetup side `bonus`): `hero_hp` / `hero_dmg` on the hero's stats, `army_dmg` /
## `army_speed` on every troop's stats, `army_armour` added like the smithy, `army_morale` as a share off the band's
## morale loss (`morale_keep`). Empty = today's battle.
var bonus := { }
var morale_keep := 1.0 # the share of a band's morale loss this side takes (1 - army_morale; BattleSim._shake_band)
## The hero's ability keys (BattleSetup side `abilities`: the type's plus its skills'); empty = the hero block's own list
## (BattleSim.use_ability).
var abilities: Array[String] = []
var hero: SimUnit # null for a side without a hero
## band id to {order: BattleSim.Order, key: its troop key, rid: the campaign regiment id (-1 none), anchor: Vector2 (the
## middle of its first rank, marching to goal), facing: Vector2 (wheeling to goal_facing), goal, goal_facing, point (the
## point of the HOLD order that set the goal; several bands share it), run: bool (marches at full speed), width: files,
## shape: GameData.SHAPES key, ranks: Array[int] (unit ids by index, rank = index / width, file = index % width), offs,
## pace, slack, dirty (Formations)}. Ids only grow, so the Dictionary's order is band id order.
var bands := { }
var next_band := 0
## Regiments past the battle cap, {key, men, id}, in the order they march in (BattleSim._reinforce); cap is this side's
## share of the men the field holds (BattleSetup.side_cap).
var waiting: Array[Dictionary] = []
var cap := 1 << 30
var facing := Vector2.RIGHT
var hero_move := Vector2.ZERO # length 0 to 1, times the hero's speed; used for a "human" side only
var hero_auto := false # a "human" side's hero fights by himself (BattleSim._auto_target) unless hero_move steers him
var ability_waits := [] # seconds until each of the hero's abilities (GameData.UNITS[hero].abilities) is ready; read BattleSim.ability_wait
var start := Vector2.ZERO # where the setup placed the side (its `at`); a field side deploys round it (BattleSim.deploy_zone)
## The computer's field plan (SideAI._field), empty until its first think. Keys: stance ("hold" | "advance" | "engage" |
## "charge"; with a river also "force", see SideAI._river_stance), anchor (Vector2, the infantry's hold point), axis
## (Vector2, from the side towards the foe), since (sim time the stance began), hill (true once a hill was chosen), wing
## (Vector2, where the riders wait, INF for none), flank (true once the riders may charge); the river plan adds posts
## (the infantry's share of each crossing, {k, ids}), bank (Vector2, where the archers stand), rest (Vector2, where the
## holder's riders wait) and cross (the forcing side's groups that cross, {groups}).
var plan := { }
