class_name SideAI
extends RefCounted
## The computer playing a side. BattleSim.step() calls think() for every "ai" side at t = 0 and then once per second,
## and also at once when a unit spawns for it (_ai_due), so wave units get orders without waiting.


## First version: every group charges. Heroes are not steered; they keep the default behaviour.
static func think(sim: BattleSim, side: int) -> void:
	sim.give_order(side, "all", BattleSim.Order.CHARGE)
