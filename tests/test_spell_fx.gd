extends RefCounted
## SpellFx (phase 10 Part 1 Task 4): every spell names a look, a look starts one pooled effect and ends after its time,
## pools reuse their nodes, and a burst's fire waits for its missile to land.

var tree: SceneTree


func needs_tree() -> bool:
	return true


func _make() -> SpellFx:
	var fx := SpellFx.new()
	tree.root.add_child(fx)
	return fx


func _event(spell: String) -> Dictionary:
	return { kind = "spell", spell = spell, at = Vector2(20, 0), radius = GameData.SPELLS[spell].radius, side = 0, caster = 0, target = 1, amount = 1.0, harm = 0.0 }


func _spell_of(look: String) -> String:
	for k in GameData.SPELLS:
		if GameData.SPELLS[k].fx.look == look:
			return k
	return ""


func test_every_spell_has_a_known_look() -> void:
	for k in GameData.SPELLS:
		var d: Dictionary = GameData.SPELLS[k]
		T.ok(d.has("fx") and SpellFx.LOOKS.has(d.fx.look), "%s has a known look" % k)
		if d.fx.look == "burst":
			T.ok(d.fx.has("missile") and d.fx.missile.speed > 0.0, "%s flies a missile" % k)
	for look in SpellFx.LOOKS:
		T.ok(_spell_of(look) != "", "a spell uses look %s" % look)


func test_each_look_starts_its_pool_and_ends_after_its_time() -> void:
	for look in SpellFx.LOOKS:
		var fx := _make()
		var e := _event(_spell_of(look))
		fx.play(e, Vector3(0, 1.5, 0), Vector3(20, 0, 0))
		T.eq(fx.active(look), 1, "%s starts" % look)
		T.eq(fx.active(), 1, "%s is the only one" % look)
		fx.step(0.1)
		T.eq(fx.active(look), 1, "%s still runs" % look)
		fx.step(float(SpellFx.LOOKS[look].time) + 2.0)
		T.eq(fx.active(look), 0, "%s ends" % look)
		fx.free()


func test_pools_reuse_their_nodes() -> void:
	var fx := _make()
	for look in SpellFx.LOOKS:
		var e := _event(_spell_of(look))
		fx.play(e, Vector3.ZERO, Vector3(10, 0, 0))
		fx.play(e, Vector3.ZERO, Vector3(10, 0, 0))
		T.eq(fx.active(look), 2, "%s: two at once" % look)
	var nodes := fx.pooled_nodes()
	fx.step(10.0)
	T.eq(fx.active(), 0, "all ended")
	for round in 3:
		for look in SpellFx.LOOKS:
			var e := _event(_spell_of(look))
			fx.play(e, Vector3.ZERO, Vector3(10, 0, 0))
			fx.play(e, Vector3.ZERO, Vector3(10, 0, 0))
		fx.step(10.0)
	T.eq(fx.pooled_nodes(), nodes, "no new nodes after warm-up")
	fx.free()


func test_a_flood_of_casts_is_capped() -> void:
	var fx := _make()
	var e := _event("grave_fire")
	for i in SpellFx.MAX_PER_LOOK * 3:
		fx.play(e, Vector3.ZERO, Vector3(10, 0, 0))
	T.eq(fx.active("burst"), SpellFx.MAX_PER_LOOK, "capped, the oldest taken over")
	fx.free()


func test_a_bursts_fire_waits_for_its_missile() -> void:
	var fx := _make()
	var e := _event("grave_fire")
	var from := Vector3.ZERO
	var to := Vector3(30, 0, 0)
	fx.play(e, from, to)
	var flight := from.distance_to(to) / float(GameData.SPELLS.grave_fire.fx.missile.speed)
	T.eq(fx.landed("burst"), 0, "the fire has not started at launch")
	fx.step(flight * 0.5)
	T.eq(fx.landed("burst"), 0, "nor half way")
	fx.step(flight * 0.6)
	T.eq(fx.landed("burst"), 1, "it starts when the missile lands")
	T.eq(fx.active("burst"), 1, "and keeps burning")
	fx.free()
