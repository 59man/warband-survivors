class_name SimSide
extends RefCounted
## One side of a battle. controller is a setting ("human" or "ai"); every side works the same either way.

var index: int
var faction: String
var controller: String
var hero: SimUnit  # null for a side without a hero
