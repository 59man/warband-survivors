extends RefCounted
## BattleAudio: which events are heard, nearest first; every sound file has a recorded source.

const DIR := "res://assets/sounds/"

var tree: SceneTree


func needs_tree() -> bool:
	return true


func _sim_with_targets(distances: Array) -> BattleSim:
	var sim := BattleSim.new(Presets.make("skirmish", 1))
	for i in distances.size():
		sim.units[i].pos = Vector2(100, 100) + Vector2(distances[i], 0)
	return sim


func test_pick_caps_and_sorts_nearest_first() -> void:
	var focus := Vector2(100, 100)
	var ns: Array[Dictionary] = [{ clip = "bow", at = Vector2(161, 100) }]
	T.eq(BattleAudio.pick(ns, focus).size(), 0, "nothing past HEAR_RADIUS")
	for i in 500:
		ns.append({ clip = "bow", at = Vector2(100 + (i * 37) % 55, 100) })
	var got := BattleAudio.pick(ns, focus)
	T.eq(got.size(), BattleAudio.MAX_VOICES, "capped at MAX_VOICES")
	for i in range(1, got.size()):
		T.ok(got[i - 1].at.distance_to(focus) <= got[i].at.distance_to(focus), "nearest first")


## Owner 2026-12-23: a sword, a club, a bow each sound like themselves.
func test_every_weapon_has_its_sound() -> void:
	for pool: String in BattleAudio.CLIPS:
		for i in range(1, BattleAudio.CLIPS[pool] + 1):
			T.ok(ResourceLoader.exists(DIR + "%s_%d.ogg" % [pool, i]), "%s_%d.ogg" % [pool, i])
	for k: String in GameData.UNITS:
		if GameData.UNITS[k].cls != "structure":
			T.ok(BattleAudio.CLIPS.has(GameData.blow_of(k)), "the blow of %s" % k)
	for m: Dictionary in GameData.MISSILES.values():
		T.ok(BattleAudio.CLIPS.has(m.loose) and BattleAudio.CLIPS.has(m.lands), "a missile's two sounds")
	T.eq(BattleAudio.blow_pool("brute", "recruit", 0.5), "club", "a club")
	T.eq(BattleAudio.blow_pool("spearman", "recruit", 0.5), "spear", "a spear")
	T.eq(BattleAudio.blow_pool("colossus", "swordsman", 0.0), "smash", "no shield stops a giant")
	T.eq(BattleAudio.blow_pool("knight", "swordsman", 0.0), "shield", "some blows land on a shield")
	T.eq(BattleAudio.blow_pool("swordsman", "swarm", 1.0), "cut", "a blade in a man without armour")


func test_play_events_uses_pool_without_new_players() -> void:
	var sim := _sim_with_targets([1.0])
	var a := BattleAudio.new()
	var rig := CameraRig.new()
	tree.root.add_child(rig)
	tree.root.add_child(a)
	a.setup(rig)
	rig.focus = Vector2(100, 100)
	var before := a.get_child_count()
	var ev: Array[Dictionary] = []
	for i in 50:
		ev.append({ kind = "hit", attacker = 0, target = 0 })
	for k in 5:
		a.play_events(ev, sim)
	a.order_given()
	a.tick(0.5)
	T.eq(a.get_child_count(), before, "no players created while playing")
	T.ok(a.loop_volume_db() > -60.0, "battle loop audible with many hits")
	a.free()
	rig.free()
	await tree.create_timer(0.2).timeout # real time: the audio thread must drop the stopped playbacks, frames are not enough (they leaked at exit)


func test_play_events_survives_bad_targets() -> void:
	var sim := _sim_with_targets([1.0])
	var a := BattleAudio.new()
	var rig := CameraRig.new()
	tree.root.add_child(rig)
	tree.root.add_child(a)
	a.setup(rig)
	rig.focus = Vector2(100, 100)
	var ev: Array[Dictionary] = [
		{ kind = "hit", attacker = 0, target = 99999 },
		{ kind = "hit", attacker = 0, target = -1 },
		{ kind = "hit", attacker = 0 },
		{ kind = "hit", attacker = 0, pos = Vector2(101, 100) },
	]
	a.play_events(ev, sim) # a missing or out of range target is skipped, never indexed
	a.tick(0.5)
	a.free()
	rig.free()
	await tree.create_timer(0.2).timeout


func test_loop_floor_while_running_silent_otherwise() -> void:
	var a := BattleAudio.new()
	var rig := CameraRig.new()
	tree.root.add_child(rig)
	tree.root.add_child(a)
	a.setup(rig)
	for i in 50: # 5 s with no hits at all
		a.tick(0.1)
	T.near(a.loop_volume_db(), BattleAudio.LOOP_FLOOR_DB, 0.01, "quiet battle bed at the floor")
	a.running = false # deployment or pause
	a.tick(0.1) # a fade, not a jump (it may click): part of the way after 0.1 s
	var mid := a.loop_volume_db()
	T.ok(
		mid < BattleAudio.LOOP_FLOOR_DB and mid > BattleAudio.LOOP_SILENT_DB,
		"one tick after pausing is between the floor and silence: %.1f dB" % mid,
	)
	for i in 5:
		a.tick(0.1)
	T.eq(a.loop_volume_db(), BattleAudio.LOOP_SILENT_DB, "silent after LOOP_FADE")
	a.free()
	rig.free()
	await tree.create_timer(0.2).timeout # real time: the audio thread must drop the stopped playbacks, frames are not enough (they leaked at exit)


func test_sources_file_matches_oggs() -> void:
	var named := { }
	var f := FileAccess.open(DIR + "SOURCES.txt", FileAccess.READ)
	T.ok(f != null, "SOURCES.txt exists")
	if f == null:
		return
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "":
			continue
		var parts := line.split("|")
		T.eq(parts.size(), 4, "four fields: " + line)
		named[parts[0].strip_edges()] = true
	for n in named:
		T.ok(FileAccess.file_exists(DIR + n), "listed file exists: " + n)
	for n in DirAccess.get_files_at(DIR):
		if n.ends_with(".ogg"):
			T.ok(named.has(n), "ogg named in SOURCES.txt: " + n)
	for n in [
		"gate_hit",
		"gate_break",
		"order_horn",
		"battle_loop",
		"ui_click",
		"turn_bell",
		"victory",
		"defeat",
	]:
		T.ok(named.has(n + ".ogg"), "clip present: " + n)


func test_buses_and_priority_voice() -> void:
	var sim := _sim_with_targets([1.0])
	var a := BattleAudio.new()
	var rig := CameraRig.new()
	tree.root.add_child(rig)
	tree.root.add_child(a)
	a.setup(rig)
	rig.focus = Vector2(100, 100)
	for n in ["SFX", "Music"]:
		T.ok(AudioServer.get_bus_index(n) >= 0, "bus %s exists" % n)
	T.eq(a._loop.bus, &"SFX", "the battle din is an effect, not music (owner 2026-12-22)")
	T.eq(a._wind.bus, &"SFX", "and so is the wind")
	T.eq(a._voices[0].bus, &"SFX", "effects play on SFX")
	# a gate break goes to a priority voice; a melee storm after it does not stop that player
	var gb: Array[Dictionary] = [{ kind = "gate_break" }]
	a.play_events(gb, sim)
	var p: AudioStreamPlayer = a._prio[(a._prio_next - 1 + a._prio.size()) % a._prio.size()]
	var storm: Array[Dictionary] = []
	for i in 50:
		storm.append({ kind = "hit", attacker = 0, target = 0 })
	for k in 5:
		a.play_events(storm, sim)
	T.ok(not a._voices.has(p), "the gate break has a voice of its own")
	a.order_given("run") # cues use the cue player at another pitch, the horn is untouched
	T.near(a._cue.pitch_scale, BattleAudio.CUE_PITCH.run, 0.001, "run cue pitch")
	a.free()
	rig.free()
	await tree.create_timer(0.2).timeout


func test_volumes_on_buses() -> void:
	Settings.reset_display()
	Settings.master_vol = 0.5
	Settings.sfx_vol = 0.0
	Settings.apply_audio()
	T.near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master")), linear_to_db(0.5), 0.01, "master gain")
	T.ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "zero mutes the bus")
	Settings.reset_display()
	Settings.apply_audio()


## Audit PLAY-05: every event kind of the sim that has a sound is played from the camera's reach, once per CALL_GAP.
func test_event_clips_exist_and_play_once_per_gap() -> void:
	for k in ["charge", "rout_horn", "rally_horn", "spell", "heal", "raise", "war_cry", "death", "crumble", "wind", "menu_music", "campaign_music", "campaign_music_2", "campaign_music_3", "battle_music", "battle_music_2", "battle_music_3"]:
		T.ok(ResourceLoader.exists("res://assets/sounds/%s.ogg" % k), k + " is in assets/sounds")
	var sim := _sim_with_targets([1.0])
	var a := BattleAudio.new()
	var rig := CameraRig.new()
	tree.root.add_child(rig)
	tree.root.add_child(a)
	a.setup(rig)
	rig.focus = sim.units[0].pos
	a.play_events([{ kind = "rout", id = 0 }] as Array[Dictionary], sim)
	T.ok(a._call.playing, "a rout sounds the rout horn")
	T.eq(a._last.size(), 1, "one clip noted")
	a.play_events([{ kind = "rally", id = 0 }] as Array[Dictionary], sim)
	T.ok(a._last.has("rally_horn"), "a rally has its own horn")
	var t: float = a._last.rout_horn
	a._clock += 0.5
	a.play_events([{ kind = "rout", id = 0 }] as Array[Dictionary], sim)
	T.eq(a._last.rout_horn, t, "a second rout inside the gap is silent")
	a.play_events([{ kind = "spell", spell = "mend", at = sim.units[0].pos }] as Array[Dictionary], sim)
	a.play_events([{ kind = "raise", id = 0, at = sim.units[0].pos }] as Array[Dictionary], sim)
	T.ok(a._last.has("heal") and a._last.has("raise"), "a mend is the heal chime, raise sounds too")
	sim.units[0].pos += Vector2(500, 0)
	a._clock += 10.0
	a.play_events([{ kind = "death", id = 0 }] as Array[Dictionary], sim)
	T.ok(not a._last.has("death"), "a death out of hearing is silent")
	a.free()
	rig.free()
	await tree.create_timer(0.2).timeout


## Owner 2026-12-22: the campaign and battles play several tracks one after another, the menu one looping track.
func test_music_playlists() -> void:
	T.eq(UiSound.tracks("menu_music").size(), 1, "one menu track")
	T.eq(UiSound.tracks("campaign_music").size(), 3, "three campaign tracks")
	T.eq(UiSound.tracks("battle_music").size(), 3, "three battle tracks")
	T.eq(UiSound.tracks("no_such_music").size(), 0, "no files, no tracks")
	var host := Node.new()
	tree.root.add_child(host)
	var s := UiSound.ensure(host, "battle_music")
	await tree.process_frame
	var first := UiSound._music_key
	T.ok(first.begins_with("battle_music"), "a battle track plays: %s" % first)
	s._next_track()
	T.ok(UiSound._music_key != first and UiSound._music_key.begins_with("battle_music"), "the next track is another one")
	host.free()


func test_the_weather_loops_by_kind() -> void:
	var a := BattleAudio.new()
	var rig := CameraRig.new()
	tree.root.add_child(rig)
	tree.root.add_child(a)
	a.setup(rig)
	a.set_weather("clear")
	T.eq(a.weather_loops(), [], "clear: none")
	a.set_weather("rain")
	T.eq(a.weather_loops(), ["rain_loop"], "rain")
	a.set_weather("fog")
	T.eq(a.weather_loops(), [], "fog: none")
	a.set_weather("storm")
	T.eq(a.weather_loops(), ["wind_loop", "rain_loop"], "storm: wind and rain")
	for k: String in ["rain_loop", "wind_loop"]:
		var s: AudioStreamOggVorbis = load(DIR + k + ".ogg")
		T.ok(s != null, k + " loads")
		T.ok(a._weather.any(func(p: AudioStreamPlayer) -> bool: return p.stream.loop), "a loop loops")
	a.free()
	rig.free()
	await tree.create_timer(0.2).timeout


## Phase 10 Part 6: the crowd beds swell with the men fighting and the horses riding near the camera, and fall silent.
func test_the_crowd_beds_follow_the_fighting() -> void:
	var sim := _sim_with_targets([])
	for u in sim.units:
		u.pos = Vector2(100, 100)
		u.cooldown = 0.0
		u.speed_now = 0.0
	T.eq(BattleAudio.crowd(sim, Vector2(100, 100), 40.0), { melee = 0.0, hooves = 0.0 }, "nobody fights or rides")
	for u in sim.units:
		u.cooldown = 0.5
		u.cls = "cav"
		u.ranged = false
		u.speed_now = 8.0
	var near := BattleAudio.crowd(sim, Vector2(100, 100), 40.0)
	T.ok(near.melee > 1.0 and near.hooves > 1.0, "both heard: %s" % near)
	T.ok(BattleAudio.crowd(sim, Vector2(100, 100), 120.0).melee < near.melee, "fainter from high up")
	T.eq(BattleAudio.crowd(sim, Vector2(400, 100), 40.0).melee, 0.0, "not from far off")
	var a := BattleAudio.new()
	var rig := CameraRig.new()
	tree.root.add_child(rig)
	tree.root.add_child(a)
	a.setup(rig)
	rig.focus = Vector2(100, 100)
	a.hear_crowd(sim, 1.0)
	a.tick(5.0)
	T.ok(a._beds.melee.volume_db > -30.0, "the melee bed is up: %.1f" % a._beds.melee.volume_db)
	a.running = false
	a.tick(5.0)
	T.eq(a._beds.melee.volume_db, BattleAudio.LOOP_SILENT_DB, "silent in a pause")
	a.free()
	rig.free()
	await tree.create_timer(0.2).timeout


## Each faction has three campaign and three battle tracks; the Humans use the common ones.
func test_music_per_faction() -> void:
	for key in ["campaign_music", "battle_music"]:
		T.eq(UiSound.faction_music(key, "humans"), key, "Humans")
		T.eq(UiSound.faction_music(key, ""), key, "nobody")
		for kind in ["dead", "beasts", "cult"]:
			var own := UiSound.faction_music(key, kind)
			T.eq(own, "%s_%s" % [key, kind], "own music")
			T.eq(UiSound.tracks(own).size(), 3, "three tracks: %s" % own)
	var host := Node.new()
	tree.root.add_child(host)
	var s := UiSound.ensure(host, "campaign_music")
	await tree.process_frame
	UiSound.ensure(host, "campaign_music_dead")
	T.ok(UiSound._music_key.begins_with("campaign_music_dead"), "the next person's music: %s" % UiSound._music_key)
	var now := s._music
	UiSound.ensure(host, "campaign_music_dead")
	T.eq(s._music, now, "the same music plays on")
	host.free()
