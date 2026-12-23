extends RefCounted
## Gate battering: riders do cav_in of their damage to the gate, foot soldiers full, arrows ranged_in; every hit on the
## gate is a gate_hit event and the sound picks one per call.

var tree: SceneTree


func needs_tree() -> bool:
	return true


func _first_of(cls: String) -> String:
	for k in GameData.UNITS:
		if GameData.UNITS[k].get("cls", "") == cls and not GameData.UNITS[k].get("structure", false):
			return k
	return ""


func test_rider_does_cav_in_to_gate() -> void:
	var cav := _first_of("cav")
	T.ok(cav != "", "a cavalry unit exists")
	var g := SimUnit.from_data("gate", 1, Vector2.ZERO, 0)
	var a := SimUnit.from_data(cav, 0, Vector2.ZERO, 1)
	var plain: float = a.dmg * a.mods.get("cav_dmg", 1.0) * a.mods.get("high_dmg", 1.0)
	T.near(Combat.damage(a, g), plain * GameData.UNITS.gate.cav_in, 0.001, "rider 0.3x on the gate")
	T.near(GameData.UNITS.gate.cav_in, 0.3, 0.0001, "cav_in is 0.3")


func test_foot_full_and_arrows_unchanged() -> void:
	var inf := _first_of("inf")
	var g := SimUnit.from_data("gate", 1, Vector2.ZERO, 0)
	var a := SimUnit.from_data(inf, 0, Vector2.ZERO, 1)
	T.near(Combat.damage(a, g), a.dmg * a.mods.get("high_dmg", 1.0), 0.001, "infantry full damage")
	var ar := _first_of("rng")
	var b := SimUnit.from_data(ar, 0, Vector2.ZERO, 2)
	T.near(
		Combat.damage(b, g),
		b.dmg * b.mods.get("high_dmg", 1.0) * GameData.UNITS.gate.ranged_in,
		0.001,
		"arrow share",
	)


func test_one_gate_hit_event_per_hit() -> void:
	var st := BattleSetup.new()
	st.seed = 3
	st.sides = [
		{
			faction = "humans",
			controller = "ai",
			hero = "",
			units = { recruit = 10 },
			at = Vector2.ZERO,
		},
		{ faction = "dead", controller = "ai", hero = "", units = { }, at = Vector2.ZERO },
	]
	st.add_city(CityLayouts.TOWN, 1, 1, 3000.0)
	st.sides[0].at = st.keep.pos + Vector2(-60, 0)
	st.sides[1].at = st.keep.pos
	var s := BattleSim.new(st)
	var hits := 0
	var gate_hits := 0
	for i in 900:
		s.step()
		for e in s.events:
			if e.kind == "hit" and e.target == s.gate.id:
				hits += 1
			elif e.kind == "gate_hit":
				gate_hits += 1
				T.ok(e.has("attacker"), "gate_hit names the attacker")
	T.ok(hits > 0, "the gate was hit")
	T.eq(gate_hits, hits, "one gate_hit per hit on the gate")


func test_one_gate_hit_is_heard_from_anywhere() -> void:
	var s := BattleSim.new(Presets.make("last_stand", 1, 0.1))
	var a := BattleAudio.new()
	var rig := CameraRig.new()
	tree.root.add_child(rig)
	tree.root.add_child(a)
	a.setup(rig)
	rig.focus = Vector2(1e6, 1e6)
	var ev: Array[Dictionary] = []
	for i in 20:
		ev.append({ kind = "gate_hit", attacker = 0 })
	a.play_events(ev, s)
	var used := a._voices.filter(func(p: AudioStreamPlayer) -> bool: return p.stream != null)
	T.eq(used.size(), 1, "twenty blows on the gate are one sound, even far from the camera")
	a.free()
	rig.free()
	await tree.create_timer(0.2).timeout # real time: the audio thread must drop the stopped playbacks
