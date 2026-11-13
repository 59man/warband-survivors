class_name SimSide
extends RefCounted
## One side of a battle. controller is a setting ("human" or "ai"); every side works the same either way.
## orders / anchors / facings: per group of GameData.GROUPS. anchors and facings are used by HOLD;
## facing is the follow formation's heading (towards the hero's nearest enemy).

var index: int
var faction: String
var controller: String
var hero: SimUnit  # null for a side without a hero
var orders := {}  # group to BattleSim.Order
var anchors := {}
var facings := {}
var cav_flank := true  # flank groups split left and right in a hold given to all groups, and while following
var facing := Vector2.RIGHT
var hero_move := Vector2.ZERO  # length 0 to 1, times the hero's speed; used for a "human" side only
var ability_wait := 0.0  # seconds until the war cry is ready
