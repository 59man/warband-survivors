class_name BattleResult
extends RefCounted
## What comes out of a battle. survivors / losses: one Dictionary per side, unit key to count.

var winner := -1
var duration := 0.0
var survivors: Array[Dictionary] = []
var losses: Array[Dictionary] = []
var gate_hp := -1.0 # the siege gate's hit points left (0 = broken); -1 = the battle had no gate
