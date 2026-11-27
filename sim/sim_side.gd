class_name SimSide
extends RefCounted
## One side of a battle. controller is a setting ("human" or "ai"); every side works the same either way.
## A band is the set of units last ordered together; every unit except the hero is in exactly one (SimUnit.band).
## facing is the follow formation's heading (towards the hero's nearest enemy).

var index: int
var faction: String
var controller: String
var title := "" # the side's own name (BattleSetup side `name`); "" = name it by its faction kind
var colour := Color(0, 0, 0, 0) # the side's own colour (side `colour`); alpha 0 = none, colour it by its faction kind
var smithy := 0 # armour BattleSim.spawn adds to every troop and the hero of this side (BattleSetup side `smithy`)
var hero: SimUnit # null for a side without a hero
## band id to {order: BattleSim.Order, anchor: Vector2 (HOLD), facing: Vector2 (HOLD), layout: "army" when it holds
## more than one class, else "block", width: units per rank, 0 = Formations.rank_width, shape: GameData.SHAPES key, absent
## = "line" (HOLD only; any other order makes a new band)}. Ids only grow, so the
## Dictionary's order is band id order.
var bands := { }
var next_band := 0
var class_band := { } # class to the band its new units join (recreated with FOLLOW if gone)
var facing := Vector2.RIGHT
var hero_move := Vector2.ZERO # length 0 to 1, times the hero's speed; used for a "human" side only
var ability_waits := [] # seconds until each of the hero's abilities (GameData.UNITS[hero].abilities) is ready; read BattleSim.ability_wait
var start := Vector2.ZERO # where the setup placed the side (its `at`); a field side deploys round it (BattleSim.deploy_zone)
## The computer's field plan (SideAI._field), empty until its first think. Keys: stance ("hold" | "advance" | "engage" |
## "charge"; with a river also "force", see SideAI._river_stance), anchor (Vector2, the infantry's hold point), axis
## (Vector2, from the side towards the foe), since (sim time the stance began), hill (true once a hill was chosen), wing
## (Vector2, where the riders wait, INF for none), flank (true once the riders may charge); the river plan adds posts
## (the infantry's share of each crossing, {k, ids}), bank (Vector2, where the archers stand), rest (Vector2, where the
## holder's riders wait) and cross (the forcing side's groups that cross, {groups}).
var plan := { }
