extends RefCounted
## Phase 10 Part 2 Task 1: every unit model carries part tags for the shader's clips. UV0 = (part id, 0), UV1 = (pivot
## height, pivot depth) in Godot axes; ids are BODY 0, LEG_L 1, LEG_R 2, ARM_L 3, ARM_R 4, mount legs 5 to 8, mount neck 9,
## engine arm 10, wheel 11 (tools/blender/units.py). Same mesh as before the tags: tests/unit_part_baseline.json holds the
## vertex count of every _ss.glb (variants too) taken before they were added. UV0.y is 0, 0.25 or 0.4 on the
## two sets of arms of a shooter (Model.gear), or for a flame vertex 1 + the height
## of the flame's base (the shader flickers and lights it, view/unit_anim.gdshaderinc). Owner 2026-12-22: "the unit moves but its
## weapon stays on the same spot": a weapon or shield must be tagged with its arm, never BODY (test_weapons_move_with_the_arms). A weapon that
## leads its arms (units.py wield: spear, pole weapon, great sword, flail) is on BODY with a kind of its own, 5 to 8, and so are those arms.

const BASELINE := "res://tests/unit_part_baseline.json"
const MAN := [1, 2, 3, 4]
const MOUNT := [5, 6, 7, 8]

## Models that differ from the class default, with the exact part ids (besides body 0) they must have (reason beside each).
const EXACT := {
	# robed casters: the hem hides the legs, only the arms swing
	"pale_herald": [3, 4],
	"ash_prophet": [3, 4],
	"veil_mother": [3, 4],
	"shooter": [3, 4],
	"lamp_sister": [3, 4],
	"corpse_candle": [3, 4],
	"rot_cantor": [3, 4],
	"pyre_priest": [3, 4],
	"veiled_seer": [3, 4],
	"ember_mother": [3, 4],
	"fiend_caller": [3, 4],
	"horror_binder": [3, 4],
	"bone_reeve": [3, 4],
	# horned half-men: four horse legs and two arms, no human legs, no neck
	"centaur": [3, 4, 5, 6, 7, 8],
	"centaur_lancer": [3, 4, 5, 6, 7, 8],
	"centaur_bow": [3, 4, 5, 6, 7, 8],
	"stampede_lord": [3, 4, 5, 6, 7, 8],
	"brood_chief": [3, 4, 5, 6, 7, 8],
	"grand_lancer": [1, 2, 3, 4, 5, 6, 7, 8, 9], # a hero on a horse with a neck
	# riderless beasts: four legs only (the charger is a horse with a neck and no rider)
	"ghoul_hound": [5, 6, 7, 8],
	"war_hound": [5, 6, 7, 8],
	"charger": [5, 6, 7, 8, 9],
	# engines: the throwing arm or the wheels, and the crew's legs and arms where it has a crew
	"mangonel": [1, 2, 3, 4, 10, 11],
	"great_cannon": [1, 2, 3, 4, 10, 11],
	"ribauldequin": [1, 2, 3, 4, 10, 11], # the rack of barrels is the engine arm; the gunner walks, the stoker rides
	"bone_catapult": [1, 2, 3, 4, 10, 11],
	"ram": [1, 2, 3, 4, 10, 11],
	"martyr_ram": [1, 2, 3, 4, 10, 11], # the ram's beam on its chains is the engine arm
	# the rock thrower is a giant whose right arm is the engine arm (the boulder in its hand)
	"rock_thrower": [1, 2, 3, 10],
}
## Troops allowed BODY vertices far from the torso (more than WEAPON_REACH in front of it or above WEAPON_UP), with the reason.
## Every other foot troop, hero and mage must have its weapon, shield, staff and banner on an arm part.
const WEAPON_REACH := 0.62
const WEAPON_UP := 2.6
const FAR_BODY := {
	"grand_lancer": "a rider: the horse's cloth lies in front of the man and his plumes are 3 m up, the lance is tagged with the arm",
	"hero": "the banner on the Captain's back, a standard carried on the body, 4.3 m up",
	"bramblehide": "its horns and briars grow from the body, they are not carried",
	"gorehorn": "a bull-man's horns are part of the head",
	"horn_caller": "the war horn at the mouth is blown, not swung",
	"fiend_caller": "the ring of ash chains round its feet lies on the ground",
	"horror_binder": "the chains and the binding ring lie on the ground round it",
	"bound_horror": "a monster: horns, tentacles and bound chains are its body",
	"ash_fiend": "a demon: horns and claws are its body",
	"swarm": "a ghoul's jaw and claws are its body",
	"shooter": "the Hexer's hood front and bone charm hang on the head and chest",
	"brute": "a tusked brute's tusks and horns are its head",
	"colossus": "the giant is 2.4 times a man's size: its body passes both limits, the club is tagged (spiked_club is @held)",
	"brood_chief": "a centaur-bodied chief: the horse half's head and horns are body, the glaive is tagged (bone_spear is @held)",
}
const NOT_CHECKED_CLASSES := ["cav", "siege"] # mounts and engines: the horse's head and the engine's frame are body
const HORSES := ["squire", "rider", "outrider", "knight", "barrow_rider", "doom_rider", "pistoleer", "cuirassier", "grand_lancer"] # man on a horse: man parts + 5 to 9


## {count, ids, uv_ok, uv2_ok, integral, pivots_ok} of one single-surface model.
func _parts_of(path: String) -> Dictionary:
	var root: Node = (load(path) as PackedScene).instantiate()
	var stack: Array[Node] = [root]
	var mi: MeshInstance3D = null
	while not stack.is_empty() and mi == null:
		var c: Node = stack.pop_back()
		if c is MeshInstance3D:
			mi = c
		stack.append_array(c.get_children())
	var a: Array = mi.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var box := mi.mesh.get_aabb().grow(0.01)
	var ids := { }
	var kinds := { } # Model.loose: 1 a bowstring's middle, 2 what is shot, 3 and 4 the halves of an arm with an elbow
	var custom: Variant = a[Mesh.ARRAY_CUSTOM0]
	var elbow := [] # [shoulder, elbow] of that arm
	var left := [] # the same of a left arm that follows the weapon
	var far := 0
	var ahead := 0 # BODY vertices in front of a horse's chest
	var flames := 0
	var gear := Vector2i.ZERO # vertices of the bow set and of the side arm set (0.25, 0.4)
	var flame_ok := true
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var pivots_ok := true
	var integral := uv.size() > 0
	for i in uv.size():
		var tag := int(round(uv[i].x))
		var id := tag & 15
		ids[id] = true
		kinds[tag >> 4] = true
		if tag >> 4 == 4:
			elbow = [
				Vector3(custom[i * 4 + 3] - 10.0, uv2[i].x, uv2[i].y),
				Vector3(custom[i * 4], custom[i * 4 + 1], custom[i * 4 + 2]),
			]
		if tag >> 4 == 7:
			left = [
				Vector3(custom[i * 4 + 3] - 10.0, uv2[i].x, uv2[i].y),
				Vector3(custom[i * 4], custom[i * 4 + 1], custom[i * 4 + 2]),
			]
		if (
			absf(uv[i].x - tag) > 0.001
			or (uv[i].y < 1.0 and absf(uv[i].y) > 0.001
			and absf(uv[i].y - 0.25) > 0.002 and absf(uv[i].y - 0.4) > 0.002)
		):
			integral = false
		if absf(uv[i].y - 0.25) < 0.002:
			gear.x += 1
		elif absf(uv[i].y - 0.4) < 0.002:
			gear.y += 1
		if uv[i].y >= 1.0:
			flames += 1
			var base := uv[i].y - 1.0 # the flame's base height: inside the model's box, below its top
			if base < box.position.y or base > box.end.y:
				flame_ok = false
		if id == 0 and (tag == 0 or (tag < 48 and custom == null)) and (verts[i].z > WEAPON_REACH or verts[i].y > WEAPON_UP):
			far += 1
		if id == 0 and verts[i].z > 1.0:
			ahead += 1
		if id != 0 and uv2.size() > i:
			if (
				uv2[i].x < box.position.y or uv2[i].x > box.end.y
				or uv2[i].y < box.position.z or uv2[i].y > box.end.z
			):
				pivots_ok = false
	root.free()
	return {
		"count": n,
		"ids": ids,
		"kinds": kinds,
		"elbow": elbow,
		"left": left,
		"uv_ok": uv.size() == n,
		"uv2_ok": uv2.size() == n,
		"integral": integral,
		"pivots_ok": pivots_ok,
		"far": far,
		"ahead": ahead,
		"flames": flames,
		"gear": gear,
		"flame_ok": flame_ok,
	}


## The part ids a unit's model must have: the class default unless EXACT names it.
func _required(key: String) -> Array:
	if EXACT.has(key):
		return EXACT[key]
	if GameData.UNITS[key].get("cls", "") == "cav":
		return MAN + MOUNT + ([9] if HORSES.has(key) else [])
	var hold := _hold(key)
	return MAN if hold.is_empty() or GameData.UNITS[key].get("side_arm", false) else [1, 2] if hold.has("left") else [1, 2, 3]


## The GameData.ARMS block of a troop whose weapon leads its arms, else {}.
func _hold(key: String) -> Dictionary:
	var arm: String = GameData.ANIM.get(GameData.clip_for(
		GameData.rig_of(key),
		GameData.attack_clip_of(key),
	), { }).get("arm", "")
	return GameData.ARMS[arm] if arm != "" and GameData.ARMS[arm].has("shaft") else { }


func test_every_model_has_its_parts():
	for key: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[key]
		if u.get("structure", false):
			continue
		var r := _parts_of("res://assets/models/%s_ss.glb" % GameData.model_of(key))
		var want := _required(key)
		for id: int in want:
			T.ok(r.ids.has(id), "%s has part %d" % [key, id])
		for id: int in r.ids:
			T.ok(id == 0 or want.has(id), "%s has no unexpected part %d" % [key, id])
		T.ok(r.ids.has(0), "%s keeps body vertices" % key)
		if u.get("engine", false) and u.get("missile", "") != "":
			T.ok(r.ids.has(10), "%s (engine with a missile) has the throwing arm part 10" % key)


func test_vertex_counts_and_tags_of_every_model_and_variant():
	var f := FileAccess.open(BASELINE, FileAccess.READ)
	T.ok(f != null, "baseline file exists")
	if f == null:
		return
	var base: Dictionary = JSON.parse_string(f.get_as_text())
	T.ok(base.size() >= 130, "baseline lists every model (%d)" % base.size())
	for name: String in base:
		var r := _parts_of("res://assets/models/%s_ss.glb" % name)
		T.eq(r.count, int(base[name]), "%s keeps its vertex count" % name)
		T.ok(r.uv_ok and r.uv2_ok, "%s has UV0 and UV2 for every vertex" % name)
		T.ok(r.integral, "%s part ids are whole numbers with v 0" % name)
		T.ok(r.pivots_ok, "%s pivots lie inside the model's box" % name)
		for id: int in r.ids:
			T.ok(id >= 0 and id <= 11, "%s part id %d is 0..11" % [name, id])
		for kind: int in r.kinds:
			T.ok(kind <= 9, "%s kind %d is known" % [name, kind])


## Owner 2026-12-23 (note 18): both hands stay on a pole weapon. The model holds it as GameData.ARMS says, or the arms would miss it.
func test_a_wielded_weapon_is_built_as_its_clips_expect():
	var seen := 0
	for key: String in GameData.UNITS:
		var hold := _hold(key)
		if hold.is_empty():
			continue
		seen += 1
		var r := _parts_of("res://assets/models/%s_ss.glb" % GameData.model_of(key))
		T.ok(
			r.kinds.has(5) and r.kinds.has(3) and r.kinds.has(4),
			"%s: the weapon and the right arm are parts of their own" % key,
		)
		T.eq(
			r.kinds.has(6) and r.kinds.has(7),
			hold.has("left"),
			"%s: so is the left arm if it holds the weapon" % key,
		)
		T.eq(r.kinds.has(8), hold == GameData.ARMS.flail, "%s: only a flail has a ball" % key)
		_same_arm(key, r.elbow, hold, hold.hand)
		if hold.has("left") and not r.left.is_empty():
			_same_arm(
				key,
				r.left,
				hold.left,
				hold.hand + UnitRenderer._pointing(hold.shaft.x, hold.shaft.y, 0).z * hold.apart,
			)
	T.ok(seen >= 10, "the wielders are found (%d)" % seen)


func _same_arm(key: String, built: Array, arm: Dictionary, hand: Vector3) -> void:
	var want: Vector3 = UnitRenderer._elbow(arm, hand)[0] - arm.shoulder
	var got: Vector3 = built[1] - built[0]
	T.ok(
		got.normalized().dot(want.normalized()) > 0.985 and absf(got.length() / want.length() - 1.0)
		< 0.2,
		"%s elbow %s, ARMS %s" % [key, got, want],
	) # heroes are up to 15 % taller, the shader scales with them


## Owner 2026-12-23 (note 35): an arrow, bolt, javelin or stone is a part that leaves at the shot, a bowstring one that is drawn.
func test_shooters_have_something_to_shoot():
	for key: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[key]
		if not u.has("missile") or u.get("cls", "") == "structure" or key == "shooter" or u.get("powder", false): # the hex comes from the head of the staff, a ball out of the barrel
			continue
		var r := _parts_of("res://assets/models/%s_ss.glb" % GameData.model_of(key))
		var clip := GameData.clip_for(GameData.rig_of(key), GameData.attack_clip_of(key))
		T.ok(r.kinds.has(2), "%s has a load" % key)
		T.eq(
			r.kinds.has(1),
			clip in ["shoot", "rider_shoot", "crossbow"],
			"%s has a string if it is a bow" % key,
		)
		var a: Dictionary = GameData.ANIM[clip]
		T.eq(r.kinds.has(4), a.has("arm"), "%s has an elbow if its clip asks for one" % key)
		if a.has("arm"): # GameData.ARMS holds the same arm the model is built with
			var arm: Dictionary = GameData.ARMS[a.arm]
			var want: Vector3 = UnitRenderer._elbow(arm, arm.hand)[0] - arm.shoulder
			var got: Vector3 = r.elbow[1] - r.elbow[0]
			T.ok(
				got.normalized().dot(want.normalized()) > 0.985 and absf(
					got.length() / want.length() - 1.0
				)
				< 0.08,
				"%s elbow %s, ARMS %s" % [key, got, want],
			)


func test_weapons_move_with_the_arms():
	for key: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[key]
		if u.get("structure", false) or u.get("machine", false) or NOT_CHECKED_CLASSES.has(u.get("cls", "")):
			continue
		var r := _parts_of("res://assets/models/%s_ss.glb" % GameData.model_of(key))
		if FAR_BODY.has(key):
			continue
		T.eq(
			r.far,
			0,
			"%s has no weapon, shield or staff left on the body (BODY vertices beyond %.2f m forward or %.1f m up)"
			% [key, WEAPON_REACH, WEAPON_UP],
		)
	# the exception list names real models, with a reason
	for key: String in FAR_BODY:
		T.ok(
			GameData.UNITS.has(key) and FAR_BODY[key] != "",
			"%s is a unit and its exception has a reason" % key,
		)


## Owner 2026-12-23 (note 34): a dying horse threw its head up and left its face plate and horns hanging in the air.
func test_horse_armour_nods_with_the_neck():
	for key: String in HORSES:
		T.eq(
			_parts_of("res://assets/models/%s_ss.glb" % key).ahead,
			0,
			"%s: nothing a metre ahead of the rider is left on the body" % key,
		)


## Owner 2026-12-23: a shooter carries both sets of arms, the bow's and the side arm's, and nobody else has any.
func test_shooters_carry_a_side_arm():
	for key: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[key]
		if u.get("structure", false):
			continue
		var g: Vector2i = _parts_of("res://assets/models/%s_ss.glb" % GameData.model_of(key)).gear
		if u.get("side_arm", false):
			T.ok(g.x > 100 and g.y > 100, "%s has both sets %s" % [key, g])
		else:
			T.eq(g, Vector2i.ZERO, "%s has one set" % key)


## Models with a flame, one entry per model (the pyres of the Cult, the corpse candles of the Dead): their flame vertices carry
## UV0.y = 1 + base height and every other model carries none.
const FLAMES := [
	"corpse_candle",
	"pyre_warden",
	"pyre_priest",
	"ember_mother",
	"ash_prophet",
	"zealot",
	"ash_fiend",
	"martyr_ram",
]


func test_flames_are_tagged_and_nothing_else_is():
	for key: String in GameData.UNITS:
		var u: Dictionary = GameData.UNITS[key]
		if u.get("structure", false):
			continue
		var r := _parts_of("res://assets/models/%s_ss.glb" % GameData.model_of(key))
		if FLAMES.has(key):
			T.ok(r.flames > 20, "%s has flame vertices (%d)" % [key, r.flames])
			T.ok(r.flame_ok, "%s flame bases lie inside the model" % key)
		else:
			T.eq(r.flames, 0, "%s has no flame vertices" % key)
