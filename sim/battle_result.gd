class_name BattleResult
extends RefCounted
## What comes out of a battle. survivors / losses: one Dictionary per side, unit key to count.

var winner := -1
var duration := 0.0
var survivors: Array[Dictionary] = []
var losses: Array[Dictionary] = []
## Phase E: per side, campaign regiment id to men lost (BattleSetup side `regiments`' ids). Empty when the maker gives
## none: Campaign.apply_result then spreads the per-key losses (Regiments.losses_of).
var regiment_losses: Array[Dictionary] = []
var gate_hp := -1.0 # the siege gate's hit points left (0 = broken); -1 = the battle had no gate
