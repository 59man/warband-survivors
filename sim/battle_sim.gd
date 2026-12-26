class_name BattleSim
extends RefCounted
## The battle rules: fixed-step loop, spawning, targeting, movement, hits, events. No drawing.
## Deterministic: randomness only from `rng` (seeded from the setup), fixed STEP, units processed in spawn order.
## A unit's id is its index in `units`; dead units stay in the array.

const STEP := 1.0 / 30.0
enum Order {
	FOLLOW,
	HOLD,
	CHARGE,
}
enum Mode {
	FREE,
	FORMATION,
	HERO,
} # how a unit moves: after its nearest enemy, to its slot, by its side's hero_move
## A band's morale state (phase E Task 5: bands[b].state, band_state). STEADY and WAVERING (morale under MORALE.waver_at
## of its max) fight; ROUTING runs and may rally once (_morale_bands); SHATTERED runs for good (it broke a second time or
## with under half the men it started with); CRUMBLING (a band that `breaks` "crumble", the Dead) fights on at 0 and loses
## hit points. ROUTING and above count as broken (red banner). A band without morale (an engine) stays STEADY.
enum Morale {
	STEADY,
	WAVERING,
	ROUTING,
	SHATTERED,
	CRUMBLING,
}

const ROUT_AHEAD := 30.0 # metres ahead a routed runner looks for blocked ground (nav waypoint)
const MARCH_SPEED := 0.4 # m/s: a man faster than this is on the move (band_banners)
const BAND_KEY := 100000 # BUG-56: a band key is side * BAND_KEY + band (more bands than this on one side never happen)
const THINK_EVERY := 6 # steps between re-thinks (0.2 s), staggered by unit id
const STILL_MOVE := 0.05 # hero_move at most this long, or a Captain moving at most this share of his speed, counts as standing still (_enter_door, set_hero_move)
const CELL := 2.4 # crowd grid cell, >= 2 x biggest unit radius
const TARGET_CELL := 8.0 # coarse per-side grid for the nearest-enemy search
const PUSH := 3.0 # metres per second per overlapping same-side neighbour
const STOP_AT := 0.9 # a unit stops at reach x this from its target
const FACE_KEEP := 0.3 # a charging band keeps squaring to the face of its target it squares to while that is this close to the best (_square_to)
const FOE_MARGIN := 0.3 # metres beyond touching at which a man in ranks no longer walks into a foe (_crowd_push, _update)
var _casting := "" # the spell _cast works on: a mage may have two (SPELLS `otherwise`)
const SALVO_SHIFT := 1.7 # seconds between the first ranks of two regiments that fire by ranks
const VOLLEY_AIM := 0.05 # radians: a machine that turns slowly (SimUnit.turn) shoots once it faces its target this closely
const ENGINE_GAP := 3.0 # metres between shooting engines standing side by side (a mangonel's model is 2.3 m wide)
const CAV_PREFERS_RANGED := 0.2 # cavalry scales squared distance to ranged units by this
const WAVE_TIME := 25.0 # a wave's groups arrive spread over this many seconds
const WAVE_DIST := 42.5
const WAVE_SPREAD := 0.35 # radians, standard deviation of a group's direction
const SPACING := 1.5
const DEPLOY_NEAR := 0.9 # metres between two men put somewhere else than their slot (_deploy_band)
const DEPLOY_RINGS := 40 # rings of SPACING searched for a free spot
const PLACE_JITTER := 0.2
const PLACE_EDGE := 0.7 # metres kept free along the walls when a siege garrison is laid out
const GATE_HOLD_OFF := 3.0 # metres inside the gate a hold ordered into its cells stands (so the band is not shoved back into them)
const MIN_PLACE_SPACING := 0.9 # closest a siege garrison is packed inside the walls, metres
const OWN_SPELLS: Array[String] = ["heal", "buff"] # spell kinds aimed at own troops: under Charge their mage follows the fight (_follow_fight)
const SPELL_EDGE := 1.0 # metres added to a spell's search round its centre, so a unit whose edge is in reach is found (no unit is wider)
const ENTRY_INSET := 6.0 # metres in from the back edge of its zone that a reinforcing regiment's front rank stands (entry_point)
const ENTRY_CLEAR := 8.0 # a foe this close to the entry point holds the next regiment back (_reinforce)
const SUMMON_GAP := 1.2 # metres between troops called side by side (_cast_summon)
const SACRIFICE_KEEP := 0.05 # health a sacrifice of a heal always keeps (_sacrifice: it never dies of it)

var units: Array[SimUnit] = []
var sides: Array[SimSide] = []
var arena: Rect2
var terrain: Array[Dictionary] = []
var time := 0.0
var rng := RandomNumberGenerator.new()
var weather_key := "clear" # its key (the view and the sound pick the weather's look by it)
var weather: Dictionary = GameData.WEATHER.clear # the battle's GameData.WEATHER block (BattleSetup.weather), read by spawn and the computer's stall time
var _size := 1.0 # BattleSetup.size: an engine's blow on a gate scales with it, its count does not (BattleSetup._scaled)
## Filled during a step, emptied at the start of the next. Spawn events from _init and from spawn() calls
## between steps are cleared by the next step() unseen, so a view builds its first picture from `units`.
var events: Array[Dictionary] = []
## Blocked ground and paths; null when the setup has no blocks, so a field battle costs nothing extra. Units move on
## nav_for(side), which is this grid for everyone except a siege's defender while its gate stands.
var nav: NavGrid
## The setup's blocked rects ({rect, piece}), for the view to draw; empty in a field battle without a river.
var blocks: Array[Dictionary] = []
## A river across the field (zero-size without one) and its gaps, {kind: "bridge" | "ford", rect}: see BattleSetup.add_river.
## The river is in `blocks` (piece "river"), so every unit finds a crossing with the siege's path finding.
var river := Rect2()
var crossings: Array[Dictionary] = []
## The side that waits on its ground for the other to come (-1: none); the computer's plan prefers a hill then (BattleSetup.holder).
var holder := -1
## Siege (see BattleSetup.add_city); kind is "field" without one. A gate is a structure on the defender's side: it is
## in `units` (after the starting ones) but in no count, group, grid or result. Its cells block until it dies or the
## attacker's climbers open it (_open_gate): either way it is `dead` for every rule from then on.
var kind := "field"
var defender := -1
var defender_kind := "" # the defender's faction kind (BattleSetup.defender_kind): its building set built the city
var gates: Array[SimUnit] = [] # the main gate first; empty without walls
var gate_rects: Array[Rect2] = [] # their blocks, same order
var gate_opened := PackedByteArray() # per gate, 1 when the attacker's climbers opened it from inside (not broken): drawn open, keeps its hit points
var gate: SimUnit: # the main gate, null without walls
	get:
		return null if gates.is_empty() else gates[0]
var gate_rect: Rect2: # its block
	get:
		return Rect2() if gate_rects.is_empty() else gate_rects[0]
var keep := { } # {pos, r}: the main square
var inner := Rect2() # the ground inside the walls
var keep_hold := 0.0 # seconds that attackers of one side alone have stood in the keep's yard
var keep_by := -1 # the attacking side with men on the square, -1 for none
var keep_contested := false # and others stand there against it: the clock does not run
var keep_taken_by := -1
## Wall places of a siege along the middle line of every wall block, WALL_SPACING apart, nearest the gate first; the
## defender's units posted on the walls stand on the first of them (see _take_posts). Empty without walls.
var wall_spots := PackedVector2Array()
## TOWER_SPOTS places on each tower's block, in a ring round its middle; only deploy_line fills them. Units there are
## on a wall (same rules, same mods).
var tower_spots := PackedVector2Array()
## The defender's towers (structure units, also in `units`): they shoot but are in no grid, so nobody targets them.
var towers: Array[SimUnit] = []
var _aimed := { } # engine unit id to the structure the person picked as its mark
## The wall's sections (phase 7 Task 14b; structure units like the towers, in no grid, only a Mangonel aims at one) and
## their rects (BattleSetup.sections, same order). A broken one is a breach (_breach): its rect is in `breaches`.
var sections: Array[SimUnit] = []
var section_rects: Array[Rect2] = []
var breaches: Array[Rect2] = []
## Per ladder of ladder_spots, 1 once a breach took it down (_breach): nobody climbs it, the view hides it.
var ladder_down := PackedByteArray()
enum Ladder { UP, GONE, LYING } # what ladder_down holds: against the wall, gone (its section broke or it fell LADDER_FALLS times), pushed over (_ladder_phase)
## The besieger's ladders (BattleSetup.ladders), on the wall's outer face: at the setup's ladder places nearest his climbers (_place_ladders). See
## GameData.CLIMB_TIME for the rules.
var ladder_spots := PackedVector2Array()
## Stair doors (BattleSetup.stair_spots): ground spots just inside the wall, where troops go up to the wall-top and come
## down (GameData.STAIR_TIME). A door's top is the town side of the wall-top (_door_top). Empty without walls.
var doors := PackedVector2Array()

## Dev aid: with `profile` on, step() adds the microseconds each phase took into `prof_us` (think is part of the
## unit update loop, move is the rest of it).
var profile := false
var prof_us := { grid = 0, orders = 0, think = 0, move = 0 }

## Field battles without waves only: units have morale and rout (see GameData.MORALE). Sieges and wave battles run none of it.
var morale_on := false
var last_death := 0.0 # sim time of the latest death (a gate's too)
var _deaths: Array[Vector2] = [] # (sim time, side) of every death of the last AI_HOLDER_STALL seconds (stalled)

var _step_index := 0
var _ai_steps := roundi(GameData.AI_THINK_EVERY / STEP)
var _fx_expired: Array[String] = [] # _fx_step's scratch
var _fx_units: Array[SimUnit] = [] # the units that carry a timed effect, in id order (apply_effect, _fx_step)
var _summons: Array[Dictionary] = [] # troops called this step, {key, side, pos, by, cast}: they arrive at the start of the next (_spawn_summons)
var _casts := 0 # summon casts so far: the troops of one cast are one band (_spawn_summons)
var _summon_band := { } # the caster's regiment (_caller) to the band its called troops join while one of them stands (_spawn_summons)
var _summoned_alive := 0 # living summoned troops; while any live, _vanish_summons looks every step
var _raises: Array[Dictionary] = [] # men rising this battle, {key, side, rk, pos, at}: they arrive at `at` s (_spawn_raises)
var _raise_band := { } # raiser key (_raiser_key) to the band its risen men join while one of them stands (_spawn_raised)
var _raised_count := { } # raiser key to the men it has raised this battle (GameData.UNITS raise.max)
var _raiser_ids: Array[int] = [] # ids of the units with a `raise`, in spawn order
var _has_fear := false # a unit with `fear` has been spawned
var _raisers := false # a unit with `raise` is on the field (set by spawn): no raiser, _die skips the search
var _orders_dirty := false # an order changed: slots are recomputed and every unit re-thinks in the next step
var _rethink := false
var _ai_due := { } # side index to true: a unit spawned for a computer side, which decides again this step
var _push := PackedVector2Array() # per unit id, crowd push from the last think
var _fpush := PackedVector2Array() # per unit id, a man in ranks: the way out of the foes he touched at his last think (_crowd_push)
var _via := PackedVector2Array() # per unit id, the waypoint round a wall from the last think; INF = straight
var _near_foes := 0 # the last _crowd_push: foes and friends (not itself) in the unit's 3x3 crowd cells
var _near_friends := 0
var _edge_dir: Array[Vector2] = [] # per side, the way a routed unit with no foe in sight runs: to the edge nearest its start
var _cut_off := false # _way found no path to the unit's target at all
# Per unit id copies of what the searches read, as packed arrays (much faster to scan than the SimUnit objects).
# pos and dead are copied at the start of every step and kept live during it; side, ranged class and radius are fixed.
var _pos := PackedVector2Array()
var _dead := PackedByteArray()
var _side := PackedInt32Array()
var _is_rng := PackedByteArray()
var _rad := PackedFloat64Array()
var _elbow := PackedFloat64Array() # as _rad, towards its own side (GameData.CLASSES elbow)
var _wall := PackedByteArray() # 1 = on a wall (SimUnit.on_wall), 2 = on a ladder (climbing), for the hot loops
var _ground := { } # unit id to where it stood before _put_on_wall, for _take_off_wall
# Per unit id, from its terrain mods, recomputed whenever they change (spawn, think): speed, reach, and the corners
# of the arena its centre stays between.
var _speed := PackedFloat64Array()
var _reach := PackedFloat64Array()
var _lo := PackedVector2Array()
var _hi := PackedVector2Array()
# Both grids are rebuilt at the start of every step as linked lists in flat arrays: head[cell] is the lowest living
# unit id in the cell, next[id] the next one, -1 ends a list. A list is in units order.
var _tw := 0 # coarse per-side target grid (TARGET_CELL), cells across and down
var _th := 0
var _thead := PackedInt32Array() # layer + side * _tw * _th + cell
var _tnext := PackedInt32Array() # layer + id
# The target grid's second layer (in a siege with units on the walls) leaves out the units on walls; a melee seeker
# searches it, so it never finds them and its search stays as short as without walls. _hl and _nl are where that
# layer starts in _thead and _tnext; _layer and _nlayer the layer the current search reads (0 = everyone).
var _walled := false
var _shooter: SimUnit # set while _reshoot searches: _scan skips enemies it cannot shoot
var _hl := 0
var _nl := 0
var _layer := 0
var _nlayer := 0
var _tbox := PackedInt32Array() # per side x0, y0, x1, y1 of its occupied target cells; x0 > x1 when it has none
var _gw := 0 # crowd grid (CELL), every side together
var _gh := 0
var _ghead := PackedInt32Array()
var _gnext := PackedInt32Array()
var _moved2 := 0.0 # longest squared distance a unit has moved in this step so far: how stale the grids are
var _found := PackedInt32Array() # _nearest's scratch, see there
var _found_d := PackedFloat64Array()
var _ring_at := PackedInt32Array()
var _cand := PackedInt64Array()
var _ring_buf := PackedInt32Array() # _ring's result, reused (callers loop over it before the next call)
var _f32 := PackedFloat32Array([0.0]) # rounds a float to 32 bits as the old search stored its cell distances
var _best := -1 # nearest-enemy search state (unit id, distance), see _nearest
var _best_d := INF
var _ter_pos := PackedVector2Array() # terrain, as packed arrays for terrain_at
var _ter_r2 := PackedFloat64Array()
var _ter_edge: Array[PackedFloat32Array] = [] # TerrainShape.outline of each
var _ter_kind := PackedStringArray()
var _waves: Array[Dictionary] = [] # {side, angle, next_t, gap, keys: Array of regiments (pop_back order)}
var _nav_own: NavGrid # the defender's grid while its gate stands: every block but the gate; null otherwise
var _ladder_places := PackedVector2Array() # every place a ladder can stand
var _ladder_count := 0
var _redeployed := false # a person's besieger moved troops before the first step: the computer's garrison takes its posts anew
var _ladder_load := PackedInt32Array() # per ladder, units on it now
var _ladder_next := PackedFloat64Array() # per ladder, when the next man may step on it
var _ladder_work := PackedFloat32Array() # per ladder, while it lies: the seconds men have lifted it
var _ladder_falls := PackedInt32Array() # per ladder, how often it was pushed over
var _ladder_want := PackedInt32Array() # per ladder, charging units on their way to its foot (SimUnit.ladder)
var _ladder_of := { } # climbing unit id to its ladder
var _open_hold := PackedFloat32Array() # per gate, seconds the attacker's climbers have stood unopposed at its inner point (_gate_phase)
var _top_only := false # set while a wall-top melee unit searches: _scan skips units on the ground
var _plain := false # set by _nearest_foe: _nearest does not prefer ranged foes for cavalry
var _band_men := { } # band_key to the ids of its living men, filed by _aim each think cycle while a band charges or one is `_marked`
var _marked := { } # id of a shooter on its own wall to the band_key it was sent at (attack)


func _init(setup: BattleSetup) -> void:
	rng.seed = setup.seed
	_size = setup.size
	weather = GameData.weather(setup.weather)
	weather_key = setup.weather if GameData.WEATHER.has(setup.weather) else "clear"
	var ats: Array[Vector2] = []
	arena = setup.arena
	blocks = setup.blocks
	if not setup.blocks.is_empty():
		nav = NavGrid.new(arena)
		for b: Dictionary in setup.blocks:
			nav.set_blocked(b.rect, true)
		if setup.gates.any(func(g: Dictionary) -> bool: return g.hp > 0.0):
			_nav_own = NavGrid.new(arena)
			for b: Dictionary in setup.blocks:
				if b.piece != "gate":
					_nav_own.set_blocked(b.rect, true)
	_tw = int(arena.size.x / TARGET_CELL) + 1 # positions stay inside the arena, so every cell index fits
	_th = int(arena.size.y / TARGET_CELL) + 1
	_gw = int(arena.size.x / CELL) + 1
	_gh = int(arena.size.y / CELL) + 1
	kind = setup.kind # _place needs the siege before the sides are laid out
	morale_on = kind == "field" and setup.waves.is_empty()
	defender = setup.defender
	defender_kind = setup.defender_kind
	holder = setup.holder
	inner = setup.inner
	_hl = setup.sides.size() * _tw * _th
	_thead.resize(_hl * 2)
	_tbox.resize(setup.sides.size() * 4)
	_ghead.resize(_gw * _gh)
	_ghead.fill(-1) # a death before the first step (tests) finds no one
	terrain = setup.terrain
	if not setup.rivers.is_empty():
		river = setup.rivers[0]
		crossings = setup.crossings
		terrain = _with_fords(terrain)
	for f in terrain:
		_ter_pos.append(f.pos)
		_ter_r2.append(f.r * f.r)
		_ter_edge.append(TerrainShape.outline(f))
		_ter_kind.append(f.kind)
	for i in setup.sides.size():
		var d: Dictionary = setup.sides[i]
		var s := SimSide.new()
		s.index = i
		s.faction = d.get("faction", "")
		s.raise_key = d.get("raise_key", "")
		s.controller = d.get("controller", "ai")
		s.ai_level = d.get("ai_level", { })
		s.title = d.get("name", "")
		s.colour = d.get("colour", Color(0, 0, 0, 0))
		s.smithy = d.get("smithy", 0)
		s.hungry = d.get("hungry", false)
		s.bonus = d.get("bonus", { })
		s.morale_keep = 1.0 - float(s.bonus.get("army_morale", 0.0))
		s.abilities.assign(d.get("abilities", []))
		sides.append(s)
		var at: Vector2 = d.get("at", arena.get_center())
		s.start = at
		_edge_dir.append(_nearest_edge(at))
		if d.get("hero", "") != "":
			s.hero = spawn(d.hero, i, at) # hero first: alive(i)[0] is the hero
		var to := Vector2.INF
		for j in setup.sides.size(): # it forms up facing the nearest other side
			var oat: Vector2 = setup.sides[j].get("at", arena.get_center())
			if j != i and oat != at and (to == Vector2.INF or at.distance_squared_to(oat) < at.distance_squared_to(to)):
				to = oat
		s.facing = at.direction_to(to) if to != Vector2.INF else Vector2.RIGHT
		var fw := setup.fit(i) # what starts on the field, and what waits past the cap
		var field: Array[Dictionary] = []
		field.assign(fw[0])
		s.waiting.assign(fw[1])
		s.cap = setup.side_cap(i)
		_place(i, field, at)
		ats.append(at)
	keep = setup.keep
	for d: Dictionary in setup.gates:
		var g := spawn("gate", defender, d.rect.get_center())
		g.hp = d.hp * GameData.GATE_HP_SCALE # the battle pace; r.gate_hp scales it back to the campaign's
		g.max_hp = d.max_hp * GameData.GATE_HP_SCALE
		if g.hp <= 0.0: # broken in an earlier battle: starts dead, cells open, no gate_break event
			g.dead = true
			_dead[g.id] = 1
			nav.set_blocked(d.rect, false)
		gates.append(g)
		gate_rects.append(d.rect)
	gate_opened.resize(gates.size())
	_open_hold.resize(gates.size())
	for p in setup.towers:
		var t := spawn("tower", defender, p)
		t.hp = setup.tower_hp * GameData.GATE_HP_SCALE * _size # as the gate's (scaled by the caller); a mangonel's blow scales too
		t.max_hp = t.hp
		towers.append(t)
	for r in setup.sections:
		var w := spawn("section", defender, r.get_center())
		w.hp = setup.section_hp * GameData.GATE_HP_SCALE * _size # as a tower's
		w.max_hp = w.hp
		sections.append(w)
		section_rects.append(r)
	doors = setup.stair_spots
	_ladder_places = setup.ladder_spots
	_ladder_count = mini(setup.ladders, setup.ladder_spots.size())
	ladder_down.resize(_ladder_count)
	_ladder_load.resize(_ladder_count)
	_ladder_next.resize(_ladder_count)
	_ladder_work.resize(_ladder_count)
	_ladder_want.resize(_ladder_count)
	_ladder_falls.resize(_ladder_count)
	if kind == "siege" and defender >= 0:
		if setup.fronts:
			for i in sides.size():
				if i != defender and sides[i].controller == "ai":
					SideAI.deploy_siege(self, i)
			_redeployed = false
		_place_ladders()
		_take_posts()
	for w: Dictionary in setup.waves: # a regiment at a time, the last first (pop_back), spread over WAVE_TIME
		var regs := BattleSetup.regiments_of(w)
		regs.reverse()
		if not regs.is_empty():
			_waves.append(
				{
					side = w.side,
					angle = w.from_angle,
					next_t = w.at_time,
					keys = regs,
					gap = WAVE_TIME / regs.size(),
				}
			)
	for i in sides.size(): # each side starts facing its nearest enemy
		var t := nearest_enemy(i, ats[i])
		if t != null:
			sides[i].facing = ats[i].direction_to(t.pos)


## Units targeting each other form RefCounted cycles; break them when the sim goes away.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for u in units:
			u.target = null


func step() -> void:
	events.clear()
	if _redeployed: # only before the first step (deploy_line)
		_redeployed = false
		if sides[defender].controller == "ai":
			_take_posts()
	_fx_step()
	_spawn_waves()
	_spawn_summons()
	_spawn_raises()
	_reinforce()
	var t0 := Time.get_ticks_usec() if profile else 0
	_build_grids()
	var t1 := Time.get_ticks_usec() if profile else 0
	_orders_phase()
	for s in sides:
		for b: int in s.bands:
			_march(s.index, b)
	var t2 := Time.get_ticks_usec() if profile else 0
	if nav != null:
		nav.begin_step()
	if _nav_own != null:
		_nav_own.begin_step()
	for u in units:
		if not u.dead and not u.structure:
			_update(u)
	for t in towers:
		if not t.dead: # a broken tower shoots no more (phase 7 Ruling 13); its men stay on its block
			_update_tower(t)
	if not keep.is_empty() and keep_taken_by < 0:
		_keep_phase()
	for k in gates.size():
		if not gates[k].dead:
			_gate_phase(k)
	for k in ladder_down.size():
		if _ladder_load[k] > 0 or ladder_down[k] == Ladder.LYING:
			_ladder_phase(k)
	if _summoned_alive > 0:
		_vanish_summons()
	if morale_on and _step_index % THINK_EVERY == THINK_EVERY - 1: # every man has thought once since the last (phase E Task 5)
		_morale_bands()
		_fear_step() # phase 8 Part 2: the Dead's aura, after the bands' own morale step
	if profile:
		var t3 := Time.get_ticks_usec()
		prof_us.grid += t1 - t0
		prof_us.orders += t2 - t1
		prof_us.move += t3 - t2
	_rethink = false
	time += STEP
	_step_index += 1


## Every blow of `u` (its dmg, a ranged unit's melee_dmg and a bursting shot's splash dmg) times `f` (BUG-26).
func _scale_dmg(u: SimUnit, f: float) -> void:
	u.dmg *= f
	u.melee_dmg *= f
	if not u.bow.is_empty():
		u.bow.dmg *= f
	if not u.splash.is_empty():
		u.splash = u.splash.duplicate() # the data's block is shared: never scale it in place
		u.splash.dmg = float(u.splash.dmg) * f


## A new unit `key` of `side` at `pos` (moved inside the arena and off blocked ground). A troop joins band `band` (its
## ranks too, while the band's order lets it, Formations.in_ranks), or with -1 a band of its own; the hero and
## structures are in none.
func spawn(key: String, side: int, pos: Vector2, band := -1) -> SimUnit:
	var r: float = GameData.UNITS[key].radius
	var p := pos.clamp(arena.position + Vector2(r, r), arena.end - Vector2(r, r))
	var u := SimUnit.from_data(key, side, p, units.size())
	if u.engine:
		u.gate_mult *= _size # the gate's hp is the campaign's times the size, so one ram takes as long at every size
	if not u.structure and side < sides.size(): # its side's smithy and hero bonus armours every troop and the Captain, not a gate or tower
		var bd: Dictionary = sides[side].bonus
		u.armour += sides[side].smithy + int(bd.get("army_armour", 0))
		if not bd.is_empty(): # the hero's effects, applied once at spawn (phase D Part 2 Task 3)
			if u.cls == "hero":
				u.max_hp *= 1.0 + float(bd.get("hero_hp", 0.0))
				u.hp = u.max_hp
				_scale_dmg(u, 1.0 + float(bd.get("hero_dmg", 0.0)))
			else:
				_scale_dmg(u, 1.0 + float(bd.get("army_dmg", 0.0)))
				if u.mage: # a mage's dmg is its spell's power (phase 8 Part 4 Task 2: the Ash Prophet)
					u.dmg *= 1.0 + float(bd.get("spell_power", 0.0))
				u.speed *= 1.0 + float(bd.get("army_speed", 0.0))
	if side < sides.size() and sides[side].hungry: # a starving side's whole damage is cut, every later spawn too (BUG-26)
		_scale_dmg(u, GameData.HUNGRY_DMG)
	apply_weather(u)
	if nav != null and not u.structure and nav_for(side).is_blocked(p): # a gate stands in blocked ground on purpose
		p = nav_for(side).nearest_free(p).clamp(
			arena.position + Vector2(r, r),
			arena.end - Vector2(r, r),
		)
		u.pos = p
		u.slot = p
	if side == defender: # a siege's defenders are stocked (PLAY-07)
		u.ammo = -1
	u.terrain = terrain_at(u.pos)
	if not u.structure:
		u.mods = GameData.TERRAIN.get(u.terrain, { })
	if not (GameData.UNITS[key].get("raise", { }) as Dictionary).is_empty(): # phase 8 Part 2: _die looks only while one is here
		_raisers = true
		_raiser_ids.append(u.id) # OPT-05: _raiser_at looks at these only
	if float(GameData.UNITS[key].get("fear", 0.0)) > 0.0:
		_has_fear = true # OPT-02: _fear_step does nothing until one is here
	units.append(u)
	_speed.append(0.0)
	_reach.append(0.0)
	_lo.append(Vector2.ZERO)
	_hi.append(Vector2.ZERO)
	_free_bounds(u)
	_set_mods(u)
	_push.append(Vector2.ZERO)
	_fpush.append(Vector2.ZERO)
	_via.append(Vector2.INF)
	_pos.append(u.pos)
	_dead.append(0)
	_side.append(side)
	_is_rng.append(1 if u.cls == "rng" or u.mage else 0) # cavalry hunts shooters and mages (CAV_PREFERS_RANGED)
	_rad.append(u.radius)
	_elbow.append(maxf(u.radius, GameData.CLASSES.get(u.cls, {}).get("elbow", 0.0)))
	_wall.append(0)
	if u.cls in GameData.GROUPS:
		if band < 0:
			band = _new_band(side, key, -1, Order.FOLLOW, u.pos, sides[side].facing, Formations.rank_width(1))
		u.band = band
		var bd: Dictionary = sides[side].bands[band]
		if bd.men0 == 0: # the band's morale is its troop's (phase E Task 5)
			bd.max_morale = u.max_morale
			bd.morale = u.max_morale
			bd.breaks = u.breaks
		bd.men0 += 1
		bd.men.append(u)
		if Formations.in_ranks(self, u, bd):
			bd.ranks.append(u.id)
			Formations._set_index(u, bd.ranks.size() - 1, bd.width)
			bd.dirty = true
	if u.summoned:
		_summoned_alive += 1
	events.append({ kind = "spawn", id = u.id })
	if sides[side].controller == "ai":
		_ai_due[side] = true
	return u

# ---------- orders ----------


## Give `order` to the whole bands (regiments) of the units `ids` of `side` (phase E: no band is split or merged): every
## man of those bands on the ground, and those of `ids` on a wall-top (a group order of the computer leaves its other wall
## posts alone, a person's selection is the whole band). Ids that are dead, routed, climbing, of another side or the hero
## are ignored; with none left this does nothing. A besieger's CHARGE first sends some of its infantry to the ladder
## columns (_ladder_columns). Repeating a band's own order (other than HOLD) does nothing (the computer repeats CHARGE every
## second). HOLD: the bands' goals at `point` (moved inside the arena), facing `facing` (the nearest enemy when zero),
## `width` files (0: each keeps its own), laid out side by side (Formations.lay_bands); they walk there (CHARGE and
## FOLLOW run). A band keeps its shape under HOLD; a Charge keeps only an `in_charge` shape (the wedge), Follow none.
func order_units(
	side: int,
	ids: Array[int],
	order: int,
	point := Vector2.ZERO,
	facing := Vector2.ZERO,
	width := 0,
) -> void:
	var s := sides[side]
	var own := _band_members(side, _own_ids(side, ids))
	if order == Order.CHARGE:
		own = _ladder_columns(side, own)
	if own.is_empty():
		return
	var men := { } # band id to its men in this order
	for id in own:
		men[units[id].band] = men.get(units[id].band, 0) + 1
	var bs: Array[int] = []
	bs.assign(men.keys())
	bs.sort()
	if order != Order.HOLD: # a repeat changes nothing, not even a man's errand (checked before the loop below clears it)
		var same := true
		for b in bs:
			same = same and s.bands[b].order == order
		for id in own:
			var u := units[id]
			same = same and u.column < 0 and not u.wall_post and u.up_to == Vector2.INF and (u.door < 0 or u.stair > 0.0)
		if same:
			return
	for id in own: # nobody of them waits in a ladder column any more, heads up the stairs or keeps a wall post
		var u: SimUnit = units[id]
		if u.column >= 0:
			_leave_ladder_place(u)
			u.column = -1
		u.wall_post = false
		_marked.erase(id)
		u.up_to = Vector2.INF # a new order ends a way up the stairs (wall_order sets it again)
		if u.stair <= 0.0: # one already on the stairs finishes them (_stair_end)
			u.door = -1
	var f := s.facing
	var p := Vector2.ZERO
	if order == Order.HOLD:
		var spot := _hold_spot(side, point, facing)
		p = spot[0]
		f = spot[1]
	for b in bs:
		var band: Dictionary = s.bands[b]
		band.route.clear() # a new order ends a route
		if order != Order.CHARGE or band.order != Order.CHARGE: # a charge already under way keeps its target band
			band.target = -1
			band.burst = -1
		band.order = order
		band.run = order != Order.HOLD
		if order != Order.HOLD and not (order == Order.CHARGE and GameData.SHAPES[band.shape].get("in_charge", false)):
			band.shape = "line"
	if order == Order.HOLD:
		Formations.lay_bands(self, s, bs, men, p, f, width)
	for id in own:
		units[id].shape = _unit_shape(units[id])
		_set_mods(units[id])
	for b in bs:
		s.bands[b].away = 0
		if order == Order.HOLD:
			_break_off(side, b, s.bands[b].goal)
	_orders_dirty = true


## Where a HOLD order at `point` puts its regiments and the way they face: [point, facing] (order_units; OrderPreview).
func _hold_spot(side: int, point: Vector2, facing: Vector2) -> Array[Vector2]:
	var f := sides[side].facing
	var m := Vector2(GameData.HOLD_MARGIN, GameData.HOLD_MARGIN)
	var p := point.clamp(arena.position + m, arena.end - m)
	var in_gate := gate_at(p)
	if side == defender and in_gate >= 0 and not gates[in_gate].dead:
		# the standing gate's cells are open ground to its own side, but a band held there cannot be hit by
		# melee or flat fire: hold just inside the town instead
		p = nav.nearest_free(gate_inside(GATE_HOLD_OFF, in_gate))
	elif river.has_area() and nav.is_blocked(p): # in the water: on the nearest bank
		p = nav.nearest_free(p)
	var t := nearest_enemy(side, p) if facing == Vector2.ZERO else null
	if facing != Vector2.ZERO:
		f = facing.normalized()
	elif t != null:
		f = p.direction_to(t.pos)
	return [p, f]


## Owner 2026-12-24: a regiment of riders in a melee that is sent off (its new place `to` is BREAK_OFF_R or more from it) breaks off: its men let
## go of the foe and ride out through him (`away`, _rank_target, _march, _update) until no foe is near them (_still_away).
func _break_off(side: int, b: int, to: Vector2) -> void:
	var band: Dictionary = sides[side].bands[b]
	if GameData.UNITS[band.key].cls != "cav":
		return
	var men: Array[SimUnit] = []
	var mid := Vector2.ZERO
	var fights := false
	for id: int in band.ranks:
		var u := units[id]
		men.append(u)
		mid += u.pos
		fights = fights or (u.target != null and not u.target.dead and _in_contact(u, u.target))
	if not fights or (mid / men.size()).distance_to(to) < GameData.BREAK_OFF_R:
		return
	band.away = _step_index + roundi(GameData.BREAK_OFF_TIME / STEP)
	for u in men:
		u.target = null
		u.brawl = false


## True while the riders of `band` still ride out of a melee: a foe is near one of them, and BREAK_OFF_TIME is not over (riders shut in fight on).
func _still_away(side: int, band: Dictionary) -> bool:
	if _step_index >= band.away or (band.target >= 0 and band.burst == band.target): # or they have met the regiment they are sent at
		return false
	for id: int in band.ranks:
		if not units[id].dead and _enemy_cell_within(side, units[id].pos, GameData.BREAK_OFF_CLEAR):
			return true
	return false


## `own` (own ids, sorted) and every other living, unrouted man on the ground (not on a wall or a ladder) of their bands,
## sorted, each once: the men a band order reaches.
func _band_members(side: int, own: Array[int]) -> Array[int]:
	if own.is_empty():
		return own
	var bs := { }
	var mine := { }
	for id in own:
		bs[units[id].band] = true
		mine[id] = true
	var out: Array[int] = []
	for u in units:
		if u.side == side and (mine.has(u.id) or (not u.dead and not u.routed and _wall[u.id] == 0 and bs.has(u.band))):
			out.append(u.id)
	return out


## Phase E Task 3: the whole bands of the units `ids` of `side` attack the foe band `foe_band_key` (a band_key): they
## CHARGE (order_units) with it as their `target`, march to CONTACT_GAP short of it (a shooting band to STOP_AT x its
## reach) and face it, following it as it moves (_aim); when it routs or dies they attack the nearest band, as a Charge
## does. Shooters posted on their own wall stay there and shoot it before any other (`_marked`): down in the yard none could.
## False, and nothing changes, when that band has no living, unrouted man left (or no id of `ids` takes orders).
func attack(side: int, ids: Array[int], foe_band_key: int) -> bool:
	@warning_ignore("integer_division")
	var fs := foe_band_key / BAND_KEY
	var fb := foe_band_key % BAND_KEY
	if foe_band_key < 0 or fs == side or fs >= sides.size() or not sides[fs].bands.has(fb):
		return false
	var own := _band_members(side, _own_ids(side, ids))
	if not _band_stands(fs, fb) or own.is_empty():
		return false
	var posted := own.filter(func(id: int) -> bool: return units[id].on_wall and units[id].ranged and _wants_wall(units[id]))
	if not posted.is_empty():
		own = own.filter(func(id: int) -> bool: return not id in posted)
		for id: int in posted:
			_marked[id] = foe_band_key
		if own.is_empty():
			return true
	order_units(side, own, Order.CHARGE)
	var there := Vector2.ZERO
	var men := 0
	for u in units:
		if not u.dead and band_key(u) == foe_band_key:
			there += u.pos
			men += 1
	for b: int in _bands_of(own):
		var band: Dictionary = sides[side].bands[b]
		if band.target != foe_band_key:
			band.target = foe_band_key
			band.away = 0
			_break_off(side, b, there / maxi(men, 1)) # from the regiment it fights to one farther off
	_orders_dirty = true
	return true


## The band ids of the units `ids`, each once.
func _bands_of(ids: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for id in ids:
		if not out.has(units[id].band):
			out.append(units[id].band)
	return out


## The band_key the shooter `id` on its own wall was sent at (attack); -1 for none.
func mark_of(id: int) -> int:
	return _marked.get(id, -1)


## The shooters of `ids` on their own wall shoot the nearest foe again: a person's Halt. (halt_units itself keeps the marks: with
## the hero dead it runs every think cycle for the bands that followed him.)
func unmark(ids: Array[int]) -> void:
	for id in ids:
		_marked.erase(id)


## A person's order on ladder `k` (playtest 2026-12): the climbers of the whole bands of `ids` all wait at that ladder and
## go up in turn, none of them batters the gate; the others of `ids` are not moved. False, and nothing changes, for the
## defender, with a way into the town open, with the ladder down or without a climber.
func climb(side: int, ids: Array[int], k: int) -> bool:
	if side == defender or not town_shut() or k < 0 or k >= ladder_spots.size() or ladder_down[k] == Ladder.GONE:
		return false
	var up: Array[int] = []
	for id in _band_members(side, _own_ids(side, ids)):
		var u := units[id]
		if u.cls in GameData.CLIMB_GROUPS and not u.no_climb and not u.went_down and _wall[id] == 0:
			up.append(id)
	if up.is_empty():
		return false
	order_units(side, up, Order.HOLD, _foot(k)) # ends whatever they were at
	for id in up:
		var band: Dictionary = sides[side].bands[units[id].band]
		band.order = Order.CHARGE # up there and in the town they fight on
		band.run = true
		band.target = -1
		units[id].column = k
		_take_ladder_place(units[id], k)
	_orders_dirty = true
	return true


## The ladder band `b` of `side` goes up when more than half its men are on that way: the one most of them still wait at, -2
## when nobody waits any more; -1 for a band that is not climbing. (Its `target` may be the gate all the while: a charge has one.)
func ladder_of(side: int, b: int) -> int:
	var waiting := { }
	var up := 0
	var men := 0
	for u in units:
		if u.dead or u.side != side or u.band != b:
			continue
		men += 1
		if u.column >= 0:
			waiting[u.column] = waiting.get(u.column, 0) + 1
		if u.column >= 0 or _wall[u.id] != 0 or u.went_down:
			up += 1
	if up * 2 <= men:
		return -1
	var best := -2
	for k: int in waiting:
		if best < 0 or waiting[k] > waiting[best]:
			best = k
	return best


## Phase D2 Task 9 (Shift / Alt / Ctrl + right button): the whole bands of `ids` walk `points` in order, each a HOLD at the
## last one. The first point is a plain HOLD order (the bands stand side by side there, or with `keep` each at its own place
## round it: their places to each other stay what they are now); the rest are queued per band (`route`, shifted by the
## band's place at the first point) and taken one by one as the band arrives (_march). Each leg faces along its way; a new
## order ends the route. False, and nothing changes, when `points` is empty or no id takes orders.
func move_route(side: int, ids: Array[int], points: PackedVector2Array, keep: bool) -> bool:
	var own := _band_members(side, _own_ids(side, ids))
	if points.is_empty() or own.is_empty():
		return false
	var s := sides[side]
	var bs: Array[int] = []
	var mid := Vector2.ZERO
	for id in own:
		var b := units[id].band
		if not bs.has(b):
			bs.append(b)
			mid += s.bands[b].anchor
	mid /= bs.size()
	var dir := mid.direction_to(points[0])
	if keep:
		for b in bs:
			var men: Array[int] = []
			men.assign(own.filter(func(id: int) -> bool: return units[id].band == b))
			order_units(side, men, Order.HOLD, points[0] + s.bands[b].anchor - mid, dir)
	else:
		order_units(side, own, Order.HOLD, points[0], dir)
	for b in bs:
		var band: Dictionary = s.bands[b]
		var off: Vector2 = band.goal - points[0]
		band.route = PackedVector2Array()
		for i in range(1, points.size()):
			band.route.append(points[i] + off)
	return true


## The points the first band of `ids` still walks, its goal first: [] when it is not on its way anywhere (move_route
## uses it to add a waypoint to a route).
func route_of(side: int, ids: Array[int]) -> PackedVector2Array:
	var own := _own_ids(side, ids)
	if own.is_empty():
		return PackedVector2Array()
	var band: Dictionary = sides[side].bands[units[own[0]].band]
	if band.order != Order.HOLD or (band.anchor == band.goal and band.route.is_empty()):
		return PackedVector2Array()
	return PackedVector2Array([band.goal]) + band.route


## Phase D2 Task 9 (Ctrl + right click on a foe regiment): the whole bands of `ids` walk up to the foe band `foe_band_key`
## (a band_key) and stand in line facing it, GameData.FACE_GAP metres from his man nearest them, a HOLD: no charge, no
## target. False, and nothing changes, when that band has nobody left standing (or no id takes orders).
func face(side: int, ids: Array[int], foe_band_key: int) -> bool:
	@warning_ignore("integer_division")
	var fs := foe_band_key / BAND_KEY
	var fb := foe_band_key % BAND_KEY
	if foe_band_key < 0 or fs == side or fs >= sides.size() or not sides[fs].bands.has(fb) or not _band_stands(fs, fb):
		return false
	var own := _band_members(side, _own_ids(side, ids))
	if own.is_empty():
		return false
	var from := Vector2.ZERO
	for id in own:
		from += units[id].pos / own.size()
	var foes: Array[SimUnit] = []
	var centre := Vector2.ZERO
	for u in units:
		if u.side == fs and u.band == fb and not u.dead and not u.routed:
			foes.append(u)
			centre += u.pos
	centre /= foes.size()
	var near := foes[0]
	for u in foes:
		if u.pos.distance_squared_to(from) < near.pos.distance_squared_to(from):
			near = u
	var dir := from.direction_to(centre)
	order_units(side, own, Order.HOLD, near.pos - dir * GameData.FACE_GAP, dir)
	return true


## True when the men of `band` (under CHARGE) stand in ranks while they charge (phase E Task 3; `rigid`, set by _aim):
## it has a target band on its own bank of a river with no blocked ground on the line to it, and is no mage or engine band
## (those stay loose, design 5.1), outside a siege (a siege's charges are loose: ladders, the gate, the town). Loose, its
## men cross a river or go round a wall one by one (a block wider than a gap would stand at it for good).
func charges_in_ranks(band: Dictionary) -> bool:
	return band.rigid


## Give `order` to a group (a GameData.CLASSES key or "all"): order_units on its living units.
func give_order(side: int, group: String, order: int, point := Vector2.ZERO) -> void:
	order_units(side, group_ids(side, group), order, point)


## Living units of class `group` (every class of GameData.GROUPS for "all"), in id order. Never the hero, never a unit
## on a wall unless `with_wall`: a person's selection has them (they take orders: wall_order, or down the stairs), the
## computer's group orders leave its wall posts alone.
func group_ids(side: int, group: String, with_wall := false) -> Array[int]:
	return _class_ids(side, _groups(group), with_wall)


## Living units of every class of `place` (GameData.class_of_place: "front", "back", "flank", "rear"), as group_ids.
func place_ids(side: int, place: String, with_wall := false) -> Array[int]:
	return _class_ids(side, GameData.class_of_place(place), with_wall)


func _class_ids(side: int, gs: Array, with_wall: bool) -> Array[int]:
	var out: Array[int] = []
	for u in units:
		if u.side == side and not u.dead and not u.routed and (with_wall or not _wall[u.id]) and u.cls in gs:
			out.append(u.id)
	return out


## The whole bands of the units `ids` (filtered as in order_units) march running (`on`: at their slowest man's full
## speed) or walking (x GameData.WALK_MULT) to their goals from now on.
func set_run(side: int, ids: Array[int], on: bool) -> void:
	for id in _own_ids(side, ids):
		sides[side].bands[units[id].band].run = on


## True if `u` can change between bow and blade (set_blades): a shooter on foot or mounted, no mage, machine or hero.
static func has_blade(u: SimUnit) -> bool:
	return (u.ranged or not u.bow.is_empty()) and u.melee_dmg > 0.0 and u.band >= 0 and not u.mage and not u.machine and u.cls != "hero"


## Bow or blade for the whole bands of `ids` (owner note 22): with blades a shooter is a melee man in everything (he closes in on
## an attack order, keeps ranks, meets a charge) until he is told to take the bow again. A band of other troops does nothing.
func set_blades(side: int, ids: Array[int], on: bool) -> void:
	for id in _own_ids(side, ids):
		var u := units[id]
		if not has_blade(u) or on != u.bow.is_empty():
			continue
		if on:
			u.bow = { dmg = u.dmg, reach = u.reach, min_reach = u.min_reach, attack_time = u.attack_time, kite = u.kite }
			u.dmg = u.melee_dmg
			u.reach = GameData.SHOOTER_MELEE_REACH
			u.min_reach = 0.0
			u.attack_time = GameData.BLADE_TIME
			u.kite = 0.0
		else:
			u.dmg = u.bow.dmg
			u.reach = u.bow.reach
			u.min_reach = u.bow.min_reach
			u.attack_time = u.bow.attack_time
			u.kite = u.bow.kite
			u.bow = { }
		u.ranged = not on
		u.brawl = false
		u.target = null
		u.cooldown = minf(u.cooldown, u.attack_time)
		_set_mods(u)
		_orders_dirty = true


## The whole bands of `ids` (filtered as in order_units) each hold where they stand, in a line: each forms up afresh round
## its men (Formations.sync), facing as it did if it held or stood in ranks, else the follow heading. Men of `ids` on a
## wall-top halt up there, on their places. No-op when none is left.
func halt_units(side: int, ids: Array[int]) -> void:
	var s := sides[side]
	var own := _own_ids(side, ids)
	var top: Array[int] = [] # units on a wall halt up there, where they stand
	for id in own:
		if units[id].on_wall:
			top.append(id)
			if units[id].door >= 0:
				units[id].slot = units[id].pos
	if not top.is_empty():
		_wall_band(side, top)
		own = own.filter(func(id: int) -> bool: return not units[id].on_wall)
	own = _band_members(side, own).filter(func(id: int) -> bool: return not units[id].on_wall)
	if own.is_empty():
		return
	var by := { } # band id to its men here
	for id in own:
		var u: SimUnit = units[id]
		if not by.has(u.band):
			by[u.band] = []
		by[u.band].append(u)
		if u.column >= 0:
			_leave_ladder_place(u)
			u.column = -1
		u.wall_post = false
		u.up_to = Vector2.INF
		if u.stair <= 0.0:
			u.door = -1
	var bs: Array = by.keys()
	bs.sort()
	for b: int in bs:
		var band: Dictionary = s.bands[b]
		var f: Vector2 = band.facing if band.order == Order.HOLD or not band.ranks.is_empty() else s.facing
		band.shape = "line" # Halt puts the band back in a line (help: Formations); set_shape sets one after it
		band.route.clear()
		band.dirty = true
		band.order = Order.HOLD
		band.run = false
		band.goal_facing = f
		var c := Vector2.ZERO # where its men stand (they may lag its anchor, or have been put elsewhere)
		for u: SimUnit in by[b]:
			c += u.pos / by[b].size()
		band.goal = c # a loose band (in a town) holds round it; one in ranks forms up afresh there
		for id: int in band.ranks:
			Formations._loose(units[id])
		band.ranks.clear()
		Formations.sync(self, s, b, by[b])
		band.goal = band.anchor if not band.ranks.is_empty() else c
		band.point = band.goal
	for id in own:
		units[id].shape = _unit_shape(units[id])
		_set_mods(units[id])
	_orders_dirty = true


func halt(side: int, group: String) -> void:
	halt_units(side, group_ids(side, group))


## The order every living unit of the group shares; -1 if they differ or the group is empty.
func order_of(side: int, group: String) -> int:
	var s := sides[side]
	var out := -1
	for id in group_ids(side, group):
		var o: int = s.bands[units[id].band].order
		if out != -1 and o != out:
			return -1
		out = o
	return out


## The HOLD point (the order's, BattleSim.order_units) of the band of the group's lowest living unit; Vector2.INF if that band does not hold or the
## group is empty.
func anchor_of(side: int, group: String) -> Vector2:
	var ids := group_ids(side, group)
	if ids.is_empty():
		return Vector2.INF
	var b: Dictionary = sides[side].bands[units[ids[0]].band]
	return b.point if b.order == Order.HOLD else Vector2.INF


## Living units in the band of `unit_id`, in id order; empty for the hero or a unit of another side.
func band_ids(side: int, unit_id: int) -> Array[int]:
	var out: Array[int] = []
	if (
		unit_id < 0 or unit_id >= units.size()
		or units[unit_id].side != side or units[unit_id].band == -1
	):
		return out
	var b := units[unit_id].band
	for u in units:
		if u.side == side and not u.dead and u.band == b:
			out.append(u.id)
	return out


## {anchor, facing} of every holding band with living units, by band id: where it goes and the way it will face.
func hold_marks(side: int) -> Array[Dictionary]:
	var s := sides[side]
	var living := { }
	for u in units:
		if u.side == side and not u.dead and u.band != -1:
			living[u.band] = true
	var out: Array[Dictionary] = []
	for b: int in s.bands:
		if living.has(b) and s.bands[b].order == Order.HOLD:
			out.append({ anchor = s.bands[b].goal, facing = s.bands[b].goal_facing })
	return out


## The whole bands of the units `ids` (own, living, not routed, filtered as in order_units) take formation shape `shape`
## (a key of GameData.SHAPES; unknown: nothing happens, as for an empty selection). Bands that do not hold are halted
## where they stand first. A band whose class the shape does not take (the wall is infantry only) stays in line. Routed
## men stay in their band, in no shape until they rally. No band is split (phase E).
func set_shape(side: int, ids: Array[int], shape: String) -> void:
	if not GameData.SHAPES.has(shape):
		return
	var s := sides[side]
	var own := _band_members(side, _own_ids(side, ids))
	if own.is_empty():
		return
	var loose: Array[int] = []
	var bs := { }
	for id in own:
		bs[units[id].band] = true
		if s.bands[units[id].band].order != Order.HOLD:
			loose.append(id)
	if not loose.is_empty():
		halt_units(side, loose)
	for b: int in bs:
		s.bands[b].shape = shape
		s.bands[b].dirty = true
	for id in own:
		units[id].shape = _unit_shape(units[id])
		_set_mods(units[id])
	_orders_dirty = true


## The shape every living unit of the group is in now ("line", "wall", ...); "" when they differ or there are none.
func shape_of(side: int, group: String) -> String:
	var out := ""
	for id in group_ids(side, group):
		var k := units[id].shape
		if out != "" and k != out:
			return ""
		out = k
	return out


## The shape `u` stands in: its band's when its class takes it, else "line" (always "line" on the wall-top).
func _unit_shape(u: SimUnit) -> String:
	if u.band == -1 or u.on_wall: # the wall-top has its own guard (WALL_TOP); shapes do not stack on it
		return "line"
	var k: String = sides[u.side].bands[u.band].get("shape", "line")
	if k == "line":
		return k # most units, most of the time: no further lookups
	var classes: Array = GameData.SHAPES[k].get("classes", [])
	return k if classes.is_empty() or u.cls in classes else "line"


## True when `u` wavers: a living, unrouted troop of a WAVERING band. One test for the marks and the order menu counts.
func wavers(u: SimUnit) -> bool:
	return not u.dead and not u.routed and u.band >= 0 and sides[u.side].bands[u.band].state == Morale.WAVERING


## The morale state (Morale) of band `b` of `side` (phase E Task 5).
func band_state(side: int, b: int) -> int:
	return sides[side].bands[b].state


## Wavering and routing marks as `viewer` sees them: one `{pos, state, side, n}` per band with a living troop, at the
## centre of its living troops (`n` their count), from the band's state (phase E Task 5): "rout" when it is broken
## (routing, shattered or crumbling), "waver" when it wavers. The viewer sees its own bands in either state, the other
## sides' broken ones only. Empty without morale.
func morale_marks(viewer: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not morale_on:
		return out
	var bands := { } # band key to [living troops, sum of their positions, side, band]
	for u in units:
		if u.dead or u.max_morale <= 0.0 or u.band == -1:
			continue
		var k := band_key(u)
		if not bands.has(k):
			bands[k] = [0, Vector2.ZERO, u.side, u.band]
		bands[k][0] += 1
		bands[k][1] += u.pos
	for k: int in bands:
		var b: Array = bands[k]
		var st := band_state(b[2], b[3])
		if st >= Morale.ROUTING:
			out.append({ pos = b[1] / b[0], state = "rout", side = b[2], n = b[0] })
		elif st == Morale.WAVERING and b[2] == viewer:
			out.append({ pos = b[1] / b[0], state = "waver", side = b[2], n = b[0] })
	return out


## The key of a band across both sides (band ids repeat from 0 on each side).
static func band_key(u: SimUnit) -> int:
	return u.side * BAND_KEY + u.band


## One banner per band with a living unit, both sides, for the view: {key (band_key), side, pos (centre of its living
## units on the ground, or of those up on the wall-top and ladders when they are more), icon (ink icon of its most common
## troop), troop (its key), state}. state from the band (phase E Task 5): 2 when it is broken (routing, shattered or crumbling), 1 when it
## wavers and is the viewer's (a foe's wavering is not shown), else 0 (also in battles without morale). For the bars: men (its
## living share) and morale (0 to 1; -1 for a foe's, which is not shown, and without morale). For the cards: hp (its hit points
## as a share of the full band's), doing ("fight", "shoot", "march" or "") and foe (the band_key most of its men strike at, -1
## none). The hero and structures are in no band.
func band_banners(viewer: int) -> Array[Dictionary]:
	var bands := { } # key to [n, band, sum of positions below, side, {unit key: count}, n up, sum up]
	for u in units:
		if u.dead or u.band == -1:
			continue
		var k := band_key(u)
		if not bands.has(k):
			bands[k] = [0, u.band, Vector2.ZERO, u.side, { }, 0, Vector2.ZERO, 0.0, 0, 0, 0, { }]
		var b: Array = bands[k]
		b[0] += 1
		b[7] += u.hp / u.max_hp
		if u.speed_now > MARCH_SPEED:
			b[10] += 1
		if u.cooldown > 0.0 and u.target != null and not u.target.dead: # he has just struck or shot
			if (u.ranged or u.mage) and not hits_melee(u, u.target):
				b[9] += 1
			else:
				b[8] += 1
				if u.target.band != -1:
					var fk := band_key(u.target)
					b[11][fk] = b[11].get(fk, 0) + 1
		if _wall[u.id]: # on a wall-top or a ladder
			b[5] += 1
			b[6] += u.pos
		else:
			b[2] += u.pos
		b[4][u.key] = b[4].get(u.key, 0) + 1
	var out: Array[Dictionary] = []
	for k: int in bands:
		var b: Array = bands[k]
		var top := ""
		for key: String in b[4]:
			if top == "" or b[4][key] > b[4][top]:
				top = key
		var state := 0
		if morale_on:
			var st := band_state(b[3], b[1])
			if st >= Morale.ROUTING:
				state = 2
			elif st == Morale.WAVERING and b[3] == viewer:
				state = 1
		var pos: Vector2 = b[6] / b[5] if b[5] * 2 > b[0] else b[2] / (b[0] - b[5]) # over the larger part (Review Focus 2)
		var foe := -1
		for fk: int in b[11]:
			if foe < 0 or b[11][fk] > b[11][foe]:
				foe = fk
		var band: Dictionary = sides[b[3]].bands[b[1]]
		var full := float(maxi(band.men0, b[0]))
		var few := maxi(1, b[0] / 12) # the front rank is enough: the others wait behind it
		out.append(
			{
				key = k,
				side = b[3],
				pos = pos,
				icon = GameData.UNITS[top].icon,
				troop = top,
				state = state,
				men = b[0] / full,
				count = int(b[0]),
				morale = clampf(band.morale / band.max_morale, 0.0, 1.0) if morale_on and b[3] == viewer and band.max_morale > 0.0 else -1.0,
				hp = b[7] / full,
				doing = "fight" if b[8] >= few else ("shoot" if b[9] >= few else ("march" if b[10] * 2 > b[0] else "")),
				foe = foe,
			}
		)
	return out


## Troops of class group `group` (not "all") of `side` in wavering bands and in broken ones (routing, shattered,
## crumbling), for the order menu rows: {waver, rout}.
func morale_counts(side: int, group: String) -> Dictionary:
	var out := { waver = 0, rout = 0 }
	if not morale_on:
		return out
	var gs := _groups(group)
	for u in units:
		if u.side != side or u.dead or u.band == -1 or not u.cls in gs:
			continue
		var st := band_state(side, u.band)
		if st >= Morale.ROUTING:
			out.rout += 1
		elif st == Morale.WAVERING:
			out.waver += 1
	return out


## `ids` that are living units of `side` in a band, sorted, each once.
func _own_ids(side: int, ids: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for id in ids:
		if id >= 0 and id < units.size():
			var u := units[id]
			if u.side == side and not u.dead and not u.routed and u.band != -1 and _wall[id] != 2: # a routed or climbing unit takes no order
				out.append(id)
	out.sort()
	for i in range(out.size() - 1, 0, -1):
		if out[i] == out[i - 1]:
			out.remove_at(i)
	return out


## A new band (regiment) of `side` for troop `key`, campaign regiment `rid` (-1 none), with no men yet: under `order`, its
## anchor and goal at `at`, facing `facing`, `width` files. Made only at spawn and by a summon cast (phase E). Returns its id.
func _new_band(side: int, key: String, rid: int, order: int, at: Vector2, facing: Vector2, width: int) -> int:
	var s := sides[side]
	var b := s.next_band
	s.next_band += 1
	s.bands[b] = {
		order = order,
		key = key,
		rid = rid,
		anchor = at,
		facing = facing,
		goal = at,
		goal_facing = facing,
		point = at,
		run = order != Order.HOLD,
		width = maxi(width, 1),
		shape = "line",
		ranks = [] as Array[int],
		offs = PackedVector2Array(),
		pace = 0.0,
		slack = false,
		dirty = true,
		via = Vector2.INF,
		route = PackedVector2Array(), # phase D2 Task 9: the points of a route still to walk after the goal (move_route)
		target = -1,
		rigid = false,
		mark = -1,
		burst = -1, # the target its cavalry charge has landed on: the riders break ranks (_brawl_target) ...
		over = Vector2.ZERO, # ... and this moves their slots onto the foe's block (_aim)
		away = 0, # the step until which its riders break off from a melee at most (_break_off); 0: they do not
		melee = -1, # the step one of its men last stood in contact with a foe: then the men with no foe come up (_join_target)
		near_at = -1, # _brawl_target: the step `near` was found at; near: a foe within reach of its block then
		near = false,
		ride = 0.0, # metres its landed charge still carries it on into the foe (GameData.RIDE_IN, _ride_in, _march)
		fight = Vector2.ZERO, # melee at contact: the sum of its fighting men's ways to their foes last step (_update); _march halts towards it
		# morale (phase E Task 5), set by the first man that joins (spawn): max_morale his, men0 the men it started with
		morale = 0.0,
		max_morale = 0.0,
		breaks = "rout",
		state = Morale.STEADY,
		men0 = 0,
		men = [] as Array[SimUnit], # OPT-06: every man spawned into the band, dead ones too (_spread_rout)
		rallied = false,
		calm_t = 0.0, # a ROUTING band: seconds with no foe within MORALE.rally_safe of any of its men
		# what its men's thinks saw since the last _morale_bands: thinks, outnumbered (x fx_morale), not calm, by the hero, unsafe runner
		seen = 0,
		hard = 0.0,
		hot = false,
		aura = 0,
		unsafe = false,
	}
	return b


## The band of `side` made from campaign regiment `rid`; -1 when there is none (or `rid` is -1).
func band_of_regiment(side: int, rid: int) -> int:
	if rid < 0:
		return -1
	for b: int in sides[side].bands:
		if sides[side].bands[b].rid == rid:
			return b
	return -1


## `dir` (length 0 to 1) times the hero's speed; read for a "human" side only.
func set_hero_move(side: int, dir: Vector2) -> void:
	sides[side].hero_move = dir.limit_length(1.0)
	var h := sides[side].hero
	if h != null and h.up_to != Vector2.INF and h.stair <= 0.0 and dir.length_squared() > STILL_MOVE * STILL_MOVE:
		h.up_to = Vector2.INF # steering ends a wall order's way up the stairs (a ride already begun finishes)
		h.door = -1


## The hero's ability `k` (GameData.ABILITIES, listed in its unit block's `abilities`): own units within its `radius` of the
## hero get its `effect` (the war cry: they attack twice as fast for 5 s). False if the side has no living hero, has no
## ability `k` or it is not ready (one wait per ability).
func use_ability(side: int, k := 0) -> bool:
	var s := sides[side]
	if s.hero == null or s.hero.dead or ability_wait(side, k) > 0.0:
		return false
	var keys: Array = s.abilities if not s.abilities.is_empty() else GameData.UNITS[s.hero.key].get("abilities", [])
	if k < 0 or k >= keys.size():
		return false
	var a: Dictionary = GameData.ABILITIES[keys[k]]
	while s.ability_waits.size() <= k: # a new ability starts ready; the others keep their waits
		s.ability_waits.append(0.0)
	s.ability_waits[k] = a.wait
	var r2: float = a.radius * a.radius
	for u in units:
		if u.side == side and not u.dead and u.pos.distance_squared_to(s.hero.pos) < r2:
			if u.powder or not a.get("guns", false):
				apply_effect(u, a.effect, a.get("guns", false))
	return true


## Seconds until ability `k` of `side`'s hero is ready (0 when ready or when there is no such ability).
func ability_wait(side: int, k: int) -> float:
	var w: Array = sides[side].ability_waits
	return w[k] if k >= 0 and k < w.size() else 0.0


## Puts effect `key` (GameData.EFFECTS) on `u`: a new kind is added, one it already carries gets its time refreshed (no
## stacking); different kinds multiply (SimUnit.refresh_fx). `_fx_units` keeps the carriers in id order.
func apply_effect(u: SimUnit, key: String, machines := false) -> void:
	if u.dead or (u.machine and not machines) or u.structure: # machines and gates are never buffed (the war cry, a mage's spell, a rot) but by the Powder Master
		return
	if u.fx.is_empty():
		_fx_units.append(u)
		if _fx_units.size() > 1 and _fx_units[-2].id > u.id:
			_fx_units.sort_custom(func(a: SimUnit, b: SimUnit) -> bool: return a.id < b.id)
	u.fx[key] = GameData.EFFECTS[key].time
	u.refresh_fx()
	_set_mods(u)


## One step of every live effect, in id order: time runs down, an effect whose time is up ends on this step (its
## multipliers are gone before the unit acts), the dead drop theirs. Only carriers are visited.
func _fx_step() -> void:
	if _fx_units.is_empty():
		return
	var live: Array[SimUnit] = []
	for u in _fx_units:
		if u.dead:
			u.fx.clear()
			continue
		var ended := false
		_fx_expired.clear() # OPT-08: one scratch list, not a keys() copy per carrier
		for k: String in u.fx:
			u.fx[k] -= STEP
			if u.fx[k] <= 0.0:
				_fx_expired.append(k)
		for k in _fx_expired:
			u.fx.erase(k)
			ended = true
		if ended:
			u.refresh_fx()
			_set_mods(u)
		if not u.fx.is_empty():
			live.append(u)
	_fx_units = live


func group_count(side: int, group: String) -> int:
	var n := 0
	var counts := _group_counts(side)
	for g: String in _groups(group):
		n += counts.get(g, 0)
	return n


## Nearest living unit not on `side`, plain distance. A linear scan: for orders, not for the per-unit search.
func nearest_enemy(side: int, p: Vector2) -> SimUnit:
	var best: SimUnit = null
	var bd := INF
	for u in units:
		if u.dead or u.side == side or u.structure:
			continue
		var d := p.distance_squared_to(u.pos)
		if d < bd:
			bd = d
			best = u
	return best


func _groups(group: String) -> Array:
	if group == "all":
		return GameData.GROUPS
	return [group] if group in GameData.GROUPS else []


func _group_counts(side: int) -> Dictionary:
	var counts := { }
	for u in units:
		if u.side == side and not u.dead:
			counts[u.cls] = counts.get(u.cls, 0) + 1
	return counts


## Computer sides decide once per AI_THINK_EVERY; slots are refreshed every think cycle and when an order changed.
func _orders_phase() -> void:
	for s in sides:
		for k in s.ability_waits.size():
			s.ability_waits[k] = maxf(s.ability_waits[k] - STEP, 0.0)
	var every := _step_index % _ai_steps == 0
	for s in sides:
		if s.controller == "ai" and (every or _ai_due.has(s.index)):
			SideAI.think(self, s.index) # a side with new units thinks at once, so they do not stand in FOLLOW
		elif s.controller == "human" and s.hero_auto and every:
			SideAI.use_abilities(self, s.index, 1)
	_ai_due.clear()
	if _orders_dirty or _step_index % THINK_EVERY == 0:
		_aim()
		for s in sides:
			Formations.assign(self, s)
		_rethink = _orders_dirty # also set by a hero's death turning FOLLOW into HOLD inside assign
		_orders_dirty = false


## Phase E Task 3, once per think cycle before Formations.assign: every charging band's target and goal. A target band
## that routs (no living, unrouted man) or dies is re-chosen: the standing foe band whose centre (of its living men) is
## nearest the band's, the first of equals in side and band id order; with none standing the nearest routing one (the
## chase); -1 with none. It faces the target's centre (_square_to), and marks the target's living man nearest its anchor
## (`mark`): its goal is CONTACT_GAP short of him (_close_in). Also files every band's living men (`_band_men`) for the shooters'
## search (_band_man).
func _aim() -> void:
	var any := not _marked.is_empty()
	for s in sides:
		for b: int in s.bands:
			var band: Dictionary = s.bands[b]
			if band.away > 0 and not _still_away(s.index, band):
				band.away = 0
			any = any or band.order == Order.CHARGE or band.burst >= 0
	if not any:
		return
	_band_men.clear()
	var sum := { }
	var stand := { } # band_key to its living, unrouted men
	for u in units:
		if u.dead or u.band == -1:
			continue
		var k := band_key(u)
		if not _band_men.has(k):
			_band_men[k] = []
			sum[k] = Vector2.ZERO
			stand[k] = 0
		_band_men[k].append(u.id)
		sum[k] += u.pos
		stand[k] += 0 if u.routed else 1
	for s in sides:
		for b: int in s.bands:
			var band: Dictionary = s.bands[b]
			var own := s.index * BAND_KEY + b
			if not _band_men.has(own):
				continue
			if band.order != Order.CHARGE:
				if band.burst >= 0: # riders who met a foe on a move, or were met: they fight him as after a charge, until he is gone
					if stand.get(band.burst, 0) == 0 or band.anchor.distance_to(sum[band.burst] / _band_men[band.burst].size()) > GameData.CAV_BURST_R:
						band.burst = -1
					else:
						_lay_over(band, own, sum[band.burst] / _band_men[band.burst].size())
				continue
			var c: Vector2 = sum[own] / _band_men[own].size()
			if stand.get(band.target, 0) == 0:
				band.target = -1
				var best := INF
				var standing := false
				for o in sides:
					if o.index == s.index:
						continue
					for fb: int in o.bands:
						var k := o.index * BAND_KEY + fb
						if not _band_men.has(k) or (standing and stand[k] == 0):
							continue
						var d := c.distance_squared_to(sum[k] / _band_men[k].size())
						if (stand[k] > 0 and not standing) or d < best:
							best = d
							band.target = k
							standing = stand[k] > 0
			band.rigid = false
			if band.target < 0:
				continue
			var a: Vector2 = c if band.ranks.is_empty() else band.anchor
			var q := Vector2.INF
			for id: int in _band_men[band.target]:
				if a.distance_squared_to(units[id].pos) < a.distance_squared_to(q):
					q = units[id].pos
					band.mark = id
			var d: Dictionary = GameData.UNITS[band.key]
			band.rigid = (
				kind != "siege" and d.get("spell", "") == "" and not d.get("engine", false)
				and (not river.has_area() or bank_of(c) == bank_of(q))
				and (nav_for(s.index) == null or nav_for(s.index).line_clear(c, q))
			)
			var tc: Vector2 = sum[band.target] / _band_men[band.target].size()
			if band.burst == band.target: # its charge has landed: its block laid over the foe's (_brawl_target)
				_lay_over(band, own, tc)
			if a != tc:
				band.goal_facing = _square_to(band.target, a.direction_to(tc), band.goal_facing)
			_close_in(band, a, _band_men[own])


## `over` of band `band` (band_key `own`): what moves the middle of its slots onto `at`, the middle of the foe's block.
func _lay_over(band: Dictionary, own: int, at: Vector2) -> void:
	var mid := Vector2.ZERO
	for id: int in _band_men[own]:
		mid += units[id].slot
	band.over = at - mid / _band_men[own].size()


## Phase E Ruling 4, once per step per band in id order: band `b` of `side` wheels its facing towards goal_facing at
## WHEEL_RATE x WHEEL_WIDTH / max(files, WHEEL_WIDTH) and walks its anchor towards its goal (round blocked ground by the
## nav path, Formations.via) at its pace (its slowest ranked man's speed, x WALK_MULT unless it runs), waiting while a man
## lags (slack); its men's slots follow
## (Formations.rank_slots). A band with nobody in ranks, or at rest with its slots fresh, costs nothing.
func _march(side: int, b: int) -> void:
	var band: Dictionary = sides[side].bands[b]
	var fight: Vector2 = band.fight # its men in reach of a foe last step: the block meets the foe's and stops there
	band.fight = Vector2.ZERO
	var r: Array[int] = band.ranks
	if r.is_empty():
		return
	if band.order == Order.CHARGE and band.target >= 0: # it follows the foe man it marked (_aim) step by step
		_close_in(band, band.anchor, _band_men.get(side * BAND_KEY + b, r))
	if not band.route.is_empty() and band.anchor == band.goal: # at a point of its route: on to the next
		var next: Vector2 = band.route[0]
		band.route.remove_at(0)
		if next != band.goal: # BUG-34: a repeated point must not zero the facing
			band.goal_facing = band.goal.direction_to(next)
		band.goal = next
		band.point = next
		band.via = Formations.via(self, side, band)
	var turn: bool = band.facing != band.goal_facing
	var walk: bool = band.anchor != band.goal
	if not (turn or walk or band.dirty or band.ride > 0.0):
		return
	if turn:
		var a: float = band.facing.angle_to(band.goal_facing)
		var files := maxi(mini(band.width, r.size()), GameData.WHEEL_WIDTH)
		var by := GameData.WHEEL_RATE * GameData.WHEEL_WIDTH / float(files) * STEP
		band.facing = band.goal_facing if absf(a) <= by else band.facing.rotated(signf(a) * by).normalized()
	if band.ride > 0.0: # its charge landed: on through the foe it fights, straight ahead
		var by: float = minf(band.pace * STEP, band.ride)
		band.ride -= by
		var on: Vector2 = band.anchor + band.facing * by
		if nav_for(side) == null or not nav_for(side).is_blocked(on):
			band.anchor = on
	elif walk and (band.away > 0 or (not band.slack and (band.goal - band.anchor).dot(fight) <= 0.0)): # any order: never on through a foe it fights
		var pace: float = band.pace if band.run or band.away > 0 else band.pace * GameData.WALK_MULT
		var dest: Vector2 = band.goal
		if band.via != Vector2.INF: # round blocked ground along the nav path; at a waypoint, the next one
			if band.anchor.distance_squared_to(band.via) < 0.0001:
				band.via = Formations.via(self, side, band)
			if band.via != Vector2.INF:
				dest = band.via
		band.anchor = band.anchor.move_toward(dest, pace * STEP)
	Formations.rank_slots(self, sides[side], b)


## `features` and the ford's terrain: circles of radius RIVER.width / 2 + 1 along each ford crossing, on the river's middle, at
## most 1.2 radii apart (made here, so a terrain set after the setup was made cannot drop them).
func _with_fords(features: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = features.duplicate()
	var r: float = GameData.RIVER.width / 2.0 + 1.0
	for c: Dictionary in crossings:
		if c.kind != "ford":
			continue
		var n := ceili(c.rect.size.y / (1.2 * r))
		for i in n:
			out.append({ kind = "ford", pos = Vector2(c.rect.get_center().x, c.rect.position.y + c.rect.size.y * (i + 0.5) / n), r = r })
	return out


## -1 west, +1 east of the river's middle.
func bank_of(p: Vector2) -> int:
	return -1 if p.x < river.get_center().x else 1


## The point `d` metres from crossing `k`'s edge on `bank`'s side, in the middle of the gap along y.
func crossing_mouth(k: int, bank: int, d: float) -> Vector2:
	var r: Rect2 = crossings[k].rect
	return Vector2(r.position.x - d if bank < 0 else r.end.x + d, r.get_center().y)


## `points` with the way over the river put in, for drawing: between two on different banks, both ends of the crossing on the
## shortest way. (Not asked of `nav`: its paths have a budget per step, and a look at the field must not spend it.)
func way_along(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points.size():
		var p := points[i]
		if i > 0 and river.has_area() and not crossings.is_empty() and bank_of(points[i - 1]) != bank_of(p):
			var from := points[i - 1]
			var b := bank_of(from)
			var best := PackedVector2Array()
			var least := INF
			for k in crossings.size():
				var ends := PackedVector2Array([crossing_mouth(k, b, 2.0), crossing_mouth(k, -b, 2.0)])
				var length := from.distance_to(ends[0]) + ends[0].distance_to(ends[1]) + ends[1].distance_to(p)
				if length < least:
					least = length
					best = ends
			out.append_array(best)
		out.append(p)
	return out


func terrain_at(p: Vector2) -> String:
	for i in _ter_r2.size():
		var d2 := p.distance_squared_to(_ter_pos[i])
		if d2 >= _ter_r2[i]:
			continue
		var e := TerrainShape.radius(_ter_edge[i], p - _ter_pos[i])
		if d2 < e * e:
			return _ter_kind[i]
	return ""


func alive(side: int) -> Array[SimUnit]:
	return units.filter(
		func(u: SimUnit) -> bool:
			return u.side == side and not u.dead and not u.structure,
	)


## Sides that still count: units still fighting (not dead, routed, a gate, an engine or summoned), wave units still to spawn
## or regiments waiting past the battle cap.
func _sides_in_play() -> Dictionary:
	var in_play := { }
	for u in units:
		if not u.dead and not u.structure and not u.routed and not u.engine and not u.summoned:
			in_play[u.side] = true
	for w in _waves:
		if not w.keys.is_empty():
			in_play[w.side] = true
	for s in sides:
		if not s.waiting.is_empty(): # a side with regiments still to march in is not beaten
			in_play[s.index] = true
	return in_play


## True when the battle cannot go on: at most one side has units still fighting or waves still to spawn (none = a draw), or
## attackers have taken the keep, or a siege has run out of time (SIEGE_TIME_LIMIT; the defender wins then).
func over() -> bool:
	return keep_taken_by >= 0 or _sides_in_play().size() <= 1 or _siege_time_up()


## The side left standing (or that took the keep), -1 while the battle goes on and also when nobody is left (use
## over() to tell them apart).
func winner() -> int:
	if keep_taken_by >= 0:
		return keep_taken_by
	var in_play := _sides_in_play()
	if in_play.size() == 1:
		return in_play.keys()[0]
	return defender if _siege_time_up() and not in_play.is_empty() else -1


func _siege_time_up() -> bool:
	return kind == "siege" and time >= GameData.SIEGE_TIME_LIMIT


## The grid `side` moves and paths on: while the gate stands the defender has its own, where the gate is open ground.
func nav_for(side: int) -> NavGrid:
	return _nav_own if side == defender and _nav_own != null else nav


## True once the attacker's climbers opened gate `k`, or while it stands and a living defender on the ground is within
## GATE_OPEN_R of its centre. For the view only (the gate is drawn open); no rule reads it. ponytail: scans every unit,
## the crowd grid if a frame ever feels it.
func gate_open(k := 0) -> bool:
	if k >= gates.size():
		return false
	if gate_opened[k] == 1:
		return true
	if gates[k].dead:
		return false
	var c := gate_rects[k].get_center()
	var r2 := GameData.GATE_OPEN_R * GameData.GATE_OPEN_R
	for u in units:
		if (
			u.side == defender and not u.dead and not u.structure
			and not u.on_wall and u.pos.distance_squared_to(c) <= r2
		):
			return true
	return false


## The gate whose block holds `p`, -1 for none.
func gate_at(p: Vector2) -> int:
	for k in gate_rects.size():
		if gate_rects[k].has_point(p):
			return k
	return -1


## The standing gate nearest `p`, -1 when none stands.
func gate_near(p: Vector2) -> int:
	var best := -1
	for k in gates.size():
		if not gates[k].dead and (best < 0 or p.distance_squared_to(gates[k].pos) < p.distance_squared_to(gates[best].pos)):
			best = k
	return best


## The gate siege troops at `p` go for: the nearest of all, -1 once it is down (they do not go round the town to another).
func _own_gate(p: Vector2) -> int:
	var best := -1
	for k in gates.size():
		if best < 0 or p.distance_squared_to(gates[k].pos) < p.distance_squared_to(gates[best].pos):
			best = k
	return best if best >= 0 and not gates[best].dead else -1


## The way out over the wall at `p` (the side of the town it is at); zero without walls.
func out_at(p: Vector2) -> Vector2:
	return Vector2.ZERO if gates.is_empty() else CityLayouts.OUT[CityLayouts.side_at(inner, p)]


## `d` metres outside gate `k`; the main square when the town has no gate.
func gate_outside(d: float, k := 0) -> Vector2:
	if k >= gates.size():
		return keep.get("pos", arena.get_center())
	return gates[k].pos + out_at(gates[k].pos) * (d + CityLayouts.WALL_T * 0.5)


func result() -> BattleResult:
	var r := BattleResult.new()
	r.winner = winner()
	r.duration = time
	for i in sides.size():
		r.survivors.append({ })
		r.losses.append({ })
		r.regiment_losses.append({ })
		r.raised.append(0)
	if not gates.is_empty(): # the campaign keeps one number for a town's gates: their mean (0 for a broken one, an opened one was not)
		r.gate_hp = 0.0
		for g in gates:
			r.gate_hp += maxf(g.hp, 0.0) / GameData.GATE_HP_SCALE / gates.size()
	for u in units:
		if u.structure or u.summoned: # summoned troops are never a loss and never join an army (phase 7 Ruling 1b)
			continue
		var lost := (u.dead and not u.fled) or (u.engine and r.winner != u.side) # fled and routed units survive; a beaten side's engines do not
		var d: Dictionary = r.losses[u.side] if lost else r.survivors[u.side]
		d[u.key] = d.get(u.key, 0) + 1
		var rid: int = sides[u.side].bands[u.band].rid if lost and u.band >= 0 else -1
		if rid >= 0:
			r.regiment_losses[u.side][rid] = r.regiment_losses[u.side].get(rid, 0) + 1
		if u.raised and not lost: # phase 8 Part 2: the raised still living (a fled one survived too)
			r.raised[u.side] += 1
	for s in sides: # regiments that never marched in are untouched survivors (a beaten side's engines are lost as above)
		for w in s.waiting:
			var lost: bool = GameData.UNITS[w.key].get("engine", false) and r.winner != s.index
			var d: Dictionary = r.losses[s.index] if lost else r.survivors[s.index]
			d[w.key] = d.get(w.key, 0) + w.men
			if lost and w.id >= 0:
				r.regiment_losses[s.index][w.id] = r.regiment_losses[s.index].get(w.id, 0) + w.men
	return r


## Units of `side` still fighting: not dead, routed, a structure, an engine or summoned (the hero counts).
func fighting(side: int) -> int:
	var n := 0
	for u in units:
		if u.side == side and not u.dead and not u.structure and not u.routed and not u.engine and not u.summoned:
			n += 1
	return n


## The routed share of `side`'s living troops (the hero and a gate are none); 0 with no troops.
func routed_share(side: int) -> float:
	var n := 0
	var r := 0
	for u in units:
		if u.side == side and not u.dead and u.max_morale > 0.0:
			n += 1
			r += 1 if u.routed else 0
	return r / float(n) if n > 0 else 0.0


func state_hash() -> int:
	var h := 0
	for u in units:
		h = hash([h, u.id, u.pos, u.hp, u.dead])
	return h

# ---------- one unit, one step ----------


func _update(u: SimUnit) -> void:
	u.cooldown -= STEP
	u.rest -= STEP
	var think := _rethink or (_step_index + u.id) % THINK_EVERY == 0
	if u.target != null and u.target.dead:
		u.target = null
		think = true
	if think:
		if profile:
			var t0 := Time.get_ticks_usec()
			_think(u)
			var dt := Time.get_ticks_usec() - t0
			prof_us.think += dt
			prof_us.move -= dt # step() adds the whole loop to move; think is taken out of it
		else:
			_think(u)
		if u.dead: # crumbled to death in its think
			return
	if u.stair > 0.0: # on the stairs: stands at the door (or its top) until they are done
		u.stair -= STEP
		if u.stair < STEP * 0.5: # 90 steps of 1/30 s add up to a hair over 0
			_stair_end(u)
		return
	if _steered(u) and _wall[u.id] != 2:
		_enter_door(u)

	var t := u.target
	if _wall[u.id]:
		_update_up(u, t)
		return
	var speed := _speed[u.id]
	var vel := Vector2.ZERO
	var via := _via[u.id]
	if u.routed:
		vel = u.flee_dir * speed * GameData.MORALE.rout_speed
	elif u.mode == Mode.HERO:
		vel = sides[u.side].hero_move * speed
	elif u.mode == Mode.FORMATION and (t == null or (u.ranged and not u.brawl) or (u.rank >= 0 and not u.brawl)): # shooters and men in ranks keep their slot
		var to_slot := (u.slot if via == Vector2.INF else via) - u.pos
		var d := to_slot.length()
		if d > GameData.SLOT_TOLERANCE and not (t != null and u.rank >= 0 and _in_contact(u, t)):
			vel = to_slot / d * minf(speed, d / STEP) # never overshoots the slot
	if t != null:
		var rch := GameData.SHOOTER_MELEE_REACH if u.brawl and u.ranged else _reach[u.id]
		var dist := u.pos.distance_to(t.pos)
		# an engine stops with the gate's edge in reach: no crowd presses it on, and a second one finds room beside it
		var stop := (rch + t.radius) * STOP_AT if u.engine else rch * STOP_AT
		if (
			(dist > stop or u.blocked)
			and (u.mode == Mode.FREE or (u.mode == Mode.FORMATION and (u.brawl or (not u.ranged and u.rank < 0))))
		):
			vel = u.pos.direction_to(t.pos if via == Vector2.INF else via) * speed
			if u.brawl and ((u.rank > 0 and u.cls != "cav") or not sides[u.side].bands[u.band].run):
				vel *= GameData.WALK_MULT # only a running band's front rank closes at a run: the men who come up behind walk in, no charge impact (riders of every rank ride in)
		if ( # a mounted shooter whose foe is inside half its reach rides away from him, shooting as it goes (PLAY-07)
			u.kite > 0.0 and dist < rch * u.kite and u.mode != Mode.HERO and not u.routed
			and sides[u.side].bands[u.band].order == Order.CHARGE
		):
			vel = u.pos.direction_to(t.pos) * -speed # ponytail: pinned at the arena edge it just stands; no flee-path search
		var slack := GameData.SLOT_SLACK if u.rank >= 0 and (not u.ranged or u.brawl) else 0.0 # a man in ranks strikes from his slot
		if u.rank >= 0 and not u.ranged and dist <= rch + t.radius + slack and not t.routed:
			var mine: Dictionary = sides[u.side].bands[u.band]
			mine.fight += t.pos - u.pos # its band halts towards the fight (_march)
			mine.melee = _step_index
			if u.cls == "cav" and u.brawl and t.band >= 0 and mine.burst != band_key(t) and (band_key(t) == mine.target or (mine.target < 0 and mine.burst < 0)):
				mine.burst = band_key(t)
				mine.over = Vector2.ZERO # until the next _aim
		if u.cooldown <= 0.0 and dist <= rch + t.radius + slack and not u.mage:
			if u.turn > 0.0 and u.pos != t.pos and absf(u.facing.angle_to(u.pos.direction_to(t.pos))) > VOLLEY_AIM:
				pass # still turning to it
			elif u.salvo and not hits_melee(u, t) and not _ranks_turn(u):
				pass # another rank fires now
			elif u.misfire > 0.0 and not hits_melee(u, t) and rng.randf() < u.misfire: # wet powder: the reload is spent, the ball is not
				u.cooldown = u.attack_time * u.fx_attack
				events.append({ kind = "misfire", attacker = u.id })
			elif not u.volley.is_empty() and not hits_melee(u, t): # its crew strikes at what stands beside it
				_volley(u, t)
			elif u.ranged and not u.splash.is_empty() and not t.structure and not hits_melee(u, t) and _own_near(u, t.pos, u.splash.radius):
				u.cooldown = GameData.RESHOOT_WAIT # his own men stand where the grenade would burst
			elif not u.ranged or can_shoot(u, t):
				_hit(u, t)
			else:
				_reshoot(u)
	if u.mage and u.cooldown <= 0.0:
		var cast := not u.routed and _cast(u) # a mage casts first; it stabs only when it has nothing to cast
		if not cast and t != null and hits_melee(u, t):
			_hit(u, t)
	var faced := u.facing
	if t != null and u.rank >= 0 and t.pos != u.pos: # in ranks he turns to his foe while he keeps his slot
		u.facing = u.pos.direction_to(t.pos)
	elif vel != Vector2.ZERO:
		u.facing = vel.normalized()
	elif t != null and t.pos != u.pos:
		u.facing = u.pos.direction_to(t.pos)
	if u.turn > 0.0: # a steam cart swings round slowly
		var by := deg_to_rad(u.turn) * STEP
		u.facing = faced.rotated(clampf(faced.angle_to(u.facing), -by, by))
	if vel == Vector2.ZERO and (u.rank < 0 or sides[u.side].bands[u.band].order != Order.CHARGE):
		u.run = 0.0 # a man in the ranks of a charging band stands at his slot or at contact: his run counts until his first blow (_hit). Task 4 replaces the run by speed.
	var mv := (vel + _push[u.id] * PUSH) * STEP
	if u.knock != Vector2.ZERO:
		mv = u.knock * STEP # thrown: his own steps do not count until it has faded
		u.knock *= GameData.KNOCK_FADE
		if u.knock.length_squared() < 1.0:
			u.knock = Vector2.ZERO
	if u.rank >= 0: # in ranks he does not walk into a foe he touches: only along him or away
		var out := _fpush[u.id]
		if mv.dot(out) < 0.0 and sides[u.side].bands[u.band].away == 0: # riders breaking off push their way out
			mv -= out * mv.dot(out)
		if t != null and (not u.ranged or u.brawl): # and never into the foe he fights, however his friends press (fresh every step)
			var e := u.pos - t.pos
			var em := u.radius + t.radius + FOE_MARGIN
			if e.length_squared() < em * em and e != Vector2.ZERO:
				e = e.normalized()
				if mv.dot(e) < 0.0:
					mv -= e * mv.dot(e)
	_moved2 = maxf(_moved2, mv.length_squared()) # clamping into the arena only shortens a move
	var np := (u.pos + mv).clamp(_lo[u.id], _hi[u.id])
	var g := nav_for(u.side)
	if g != null and g.is_blocked(np): # slide along the wall: x only, then y only, else stay
		if not g.is_blocked(Vector2(np.x, u.pos.y)):
			np = Vector2(np.x, u.pos.y)
		elif not g.is_blocked(Vector2(u.pos.x, np.y)):
			np = Vector2(u.pos.x, np.y)
		else:
			np = u.pos
	var before := u.pos # the ground it really covered this step, for the charge impact (phase E Ruling 7)
	u.pos = np
	_pos[u.id] = u.pos
	u.speed_now = before.distance_to(u.pos) / STEP
	if vel != Vector2.ZERO:
		u.run += before.distance_to(u.pos) # BUG-34: the ground really covered, none when pressed against a wall
	if u.routed and _at_edge(u):
		_flee_field(u)


## A unit on a ladder climbs; a shooter on a wall shoots from its place and walks only to a new one (or a stair door);
## a melee unit on the wall-top walks it (_walk_wall).
func _update_up(u: SimUnit, t: SimUnit) -> void:
	if t == null and u.side == defender and u.mode != Mode.HERO and not gates.is_empty():
		u.facing = out_at(u.pos) # no foe: he looks out over the wall (a walk turns him, _walk_wall)
	if _wall[u.id] == 2:
		_climb_step(u)
	elif not u.ranged or u.mode == Mode.HERO: # the Captain's long reach counts as ranged, but the person walks him
		_walk_wall(u, t)
	elif u.pos.distance_to(u.slot) > GameData.SLOT_TOLERANCE:
		_walk_wall(u, null)
	elif u.mage: # a mage casts from its wall place
		if t != null and t.pos != u.pos:
			u.facing = u.pos.direction_to(t.pos)
		if u.cooldown <= 0.0 and not u.routed:
			_cast(u)
	elif t != null:
		if t.pos != u.pos:
			u.facing = u.pos.direction_to(t.pos)
		if u.cooldown <= 0.0 and u.pos.distance_to(t.pos) <= _reach[u.id] + t.radius:
			_hit(u, t)


## A melee unit on the wall-top walks along it (never off it; pushed only by its own side's wall-top units) to its
## target and hits it (a climber only in the last GameData.CLIMB_EXPOSED seconds of its climb), or with none back to
## its post (`slot`).
func _walk_wall(u: SimUnit, t: SimUnit) -> void:
	var speed := _speed[u.id]
	var vel := Vector2.ZERO
	if u.mode == Mode.HERO: # the person's Captain walks where he is steered and hits what is in reach
		vel = sides[u.side].hero_move * speed
		if t != null and u.cooldown <= 0.0 and u.pos.distance_to(t.pos) <= _reach[u.id] + t.radius:
			_hit(u, t)
	elif t != null:
		var dist := u.pos.distance_to(t.pos)
		if dist > _reach[u.id] * STOP_AT:
			vel = u.pos.direction_to(_wall_way(u.pos, t.pos)) * speed
		if (
			u.cooldown <= 0.0 and dist <= _reach[u.id] + t.radius
			and t.climb <= GameData.CLIMB_EXPOSED
		):
			_hit(u, t)
	else:
		var d := u.pos.distance_to(u.slot)
		if d > GameData.SLOT_TOLERANCE:
			vel = u.pos.direction_to(_wall_way(u.pos, u.slot)) * minf(speed, d / STEP)
	if vel != Vector2.ZERO:
		u.facing = vel.normalized()
	elif t != null and t.pos != u.pos:
		u.facing = u.pos.direction_to(t.pos)
	u.run = u.run + speed * STEP if vel != Vector2.ZERO else 0.0
	var mv := (vel + _push[u.id] * PUSH) * STEP
	_moved2 = maxf(_moved2, mv.length_squared())
	var before := u.pos # the ground it really covered this step, for the charge impact (phase E Ruling 7)
	u.pos = _on_wall_top((u.pos + mv).clamp(_lo[u.id], _hi[u.id]), u.radius)
	_pos[u.id] = u.pos
	u.speed_now = before.distance_to(u.pos) / STEP


## The next point on the way along the wall-top from `from` to `to`: `to` itself on the same side of the town, else the corner
## on the shorter way round.
func _wall_way(from: Vector2, to: Vector2) -> Vector2:
	var mid := inner.grow(CityLayouts.WALL_T * 0.5) # the middle line of the wall
	var a := CityLayouts.side_at(inner, from)
	var b := CityLayouts.side_at(inner, to)
	if a == b:
		return to
	var corners: Array[Vector2] = [Vector2(mid.position.x, mid.end.y), mid.position, Vector2(mid.end.x, mid.position.y), mid.end] # corner k: where side k begins, clockwise
	var total := 2.0 * (mid.size.x + mid.size.y)
	var ahead := fposmod(_round(corners, b, to) - _round(corners, a, from), total)
	var clockwise := ahead <= total * 0.5
	var next := corners[(a + 1) % 4 if clockwise else a]
	if from.distance_to(next) > CityLayouts.WALL_T * 0.25:
		return next
	a = (a + (1 if clockwise else 3)) % 4 # he stands in the corner: on along the next side
	return to if a == b else corners[(a + 1) % 4 if clockwise else a]


## How far round the wall, clockwise from corner 0, `p` on side `s` is.
func _round(corners: Array[Vector2], s: int, p: Vector2) -> float:
	var d := 0.0
	for k in s:
		d += corners[k].distance_to(corners[k + 1])
	return d + (p - corners[s]).dot(corners[s].direction_to(corners[(s + 1) % 4]))


## `p` moved off the town side of the wall-top onto it, `r` metres in from its inner face.
func _on_wall_top(p: Vector2, r: float) -> Vector2:
	var hole := inner.grow(r)
	return _out_of(hole, p) if hole.has_point(p) else p


## The point on the nearest edge of `hole` to `p` inside it.
static func _out_of(hole: Rect2, p: Vector2) -> Vector2:
	match CityLayouts.side_at(hole, p):
		CityLayouts.WEST:
			return Vector2(hole.position.x, p.y)
		CityLayouts.EAST:
			return Vector2(hole.end.x, p.y)
		CityLayouts.NORTH:
			return Vector2(p.x, hole.position.y)
	return Vector2(p.x, hole.end.y)


## A tower shoots the nearest enemy within reach of its centre; it never moves and only a mangonel hits it (_engine_mark).
func _update_tower(t: SimUnit) -> void:
	t.cooldown -= STEP
	if t.target != null and t.target.dead:
		t.target = null
	if t.target == null or (_step_index + t.id) % THINK_EVERY == 0:
		t.target = _nearest(t, t.pos, _reach[t.id] + CELL)
	var e := t.target
	if e != null and t.cooldown <= 0.0 and t.pos.distance_to(e.pos) <= _reach[t.id] + e.radius:
		_hit(t, e)


## The battle's weather (GameData.WEATHER) on one unit's own numbers, once at spawn (the step cost does not grow): a shooter's
## reach and damage (a mage's spell power for a damaging spell; engines are left alone), a rider's and an
## engine's speed, every unit's charge impact. Also the Space card's way to show a troop as it fights (UnitStats).
func apply_weather(u: SimUnit) -> void:
	var w := weather
	if u.powder: # a gun shoots as far and as hard in the rain, but slower, and not always; fog hides its marks too
		if w.reach_cap > 0.0 and not u.engine:
			u.reach = minf(u.reach, w.reach_cap)
		u.misfire = w.misfire
		u.attack_time *= w.powder_reload
	elif u.ranged and not u.engine: # an engine keeps its reach and its blow in every weather
		u.reach = minf(u.reach * w.reach_mult, w.reach_cap) if w.reach_cap > 0.0 else u.reach * w.reach_mult
		if u.mage:
			if GameData.SPELLS[u.spell].kind == "area":
				u.dmg *= w.harm_mult
		else: # the shot (and a bursting shot's splash), not the melee blow at min_reach
			u.dmg *= w.ranged_dmg_mult
			if not u.splash.is_empty():
				u.splash = u.splash.duplicate()
				u.splash.dmg = float(u.splash.dmg) * w.ranged_dmg_mult
	if u.cls == "cav":
		u.speed *= w.mount_speed_mult
	if u.engine:
		u.speed *= w.engine_speed_mult
	u.impact_k = w.impact_mult


func _set_mods(u: SimUnit) -> void:
	var m := u.mods # locals and one write each: this runs at every think of every unit
	var sp: float = u.speed * m.get("speed", 1.0) * (m.get("cav_speed", 1.0) if u.cls == "cav" else 1.0)
	if u.shape != "line":
		sp *= GameData.SHAPES[u.shape].get("speed", 1.0)
	_speed[u.id] = sp * u.fx_speed
	_reach[u.id] = u.reach * (m.get("range", 1.0) if u.ranged else 1.0) * u.fx_reach
	if u.ammo == 0 and u.ranged: # out of arrows: only the blow of a man at min_reach is left (PLAY-07)
		_reach[u.id] = u.min_reach


## A shot is ready but its line is blocked by a wall: aim at the nearest enemy it can shoot instead (fires next step), or,
## with none in reach, try again after GameData.RESHOOT_WAIT and walk its path towards its target meanwhile, as a cut-off
## melee unit does (`blocked`, see _update).
func _reshoot(u: SimUnit) -> void:
	_shooter = u
	var t := _nearest(u, u.pos, _reach[u.id] + CELL)
	_shooter = null
	u.blocked = t == null
	if t != null:
		u.target = t
	else:
		u.cooldown = GameData.RESHOOT_WAIT


## True if the shot from `u` to `t` crosses wall ground (a tower, a unit posted on a wall and a target on one shoot
## over it freely). Tests the line on `u`'s own grid, so a defender may shoot out through its own standing gate.
## Always false in a battle without a siege defender (`defender < 0`): arrows cross a river.
func over_wall(u: SimUnit, t: SimUnit) -> bool:
	if defender < 0 or nav == null or u.structure or u.on_wall or t.on_wall or t.structure:
		return false
	return not nav_for(u.side).line_clear(u.pos, t.pos)


## May `u` shoot `t` now (reach apart): over no wall, or over one with arcing fire.
func can_shoot(u: SimUnit, t: SimUnit) -> bool:
	return (not over_wall(u, t) or (u.arc and u.pos.distance_to(t.pos) <= _reach[u.id] + t.radius))


## A ranged unit on the ground whose target stands inside its min_reach hits it as a weak melee unit. Not on a
## wall-top or a ladder, by or against (melee from the ground cannot reach the wall), and never at a structure (the
## gate keeps its arrow rules).
func hits_melee(u: SimUnit, t: SimUnit) -> bool:
	return (
		u.ranged and u.min_reach > 0.0 and not t.structure and _wall[u.id] == 0 and _wall[t.id] == 0
		and u.pos.distance_to(t.pos) <= u.min_reach + t.radius
	)


## The share of a shot of `u` at `t` lost to allies of `u` standing round `t` (GameData.FRIENDLY_FIRE): firing into a melee.
func _friendly_fire(u: SimUnit, t: SimUnit) -> float:
	var ff := GameData.FRIENDLY_FIRE
	var n := 0
	for i in _ids_near(t.pos, ff.radius):
		if _side[i] == u.side and i != u.id:
			n += 1
	return minf(n * ff.per_man, ff.max) * (ff.arc if u.arc else 1.0)


## Does a man of `u`'s side stand within `r` of `at`? (`u` himself does not count.)
func _own_near(u: SimUnit, at: Vector2, r: float) -> bool:
	for i in _ids_near(at, r + CELL):
		if _side[i] == u.side and i != u.id and _dead[i] == 0 and _pos[i].distance_to(at) <= r + _rad[i]:
			return true
	return false


## One blow or shot of `u` at `t`. A melee blow of a troop with `cleave` also sweeps up to cleave - 1 foes beside the
## target (_cleaved; `swept`: one of those, after the blow, so its charge bonus lands on the target only).
func _hit(u: SimUnit, t: SimUnit, swept := false) -> void:
	var melee := not swept and hits_melee(u, t)
	var side := Combat.hit_side(u, t, melee)
	var charged := Combat.charge_applies(u, t, side)
	var imp := 0.0
	if not swept: # read before u.run is reset below (charge_applies reads it): phase E Ruling 7
		imp = Combat.impact(u, t, side)
	var dmg := Combat.damage(u, t, side, melee)
	if u.ranged and not melee and over_wall(u, t):
		dmg *= GameData.ARC_DMG
	if u.ranged and not melee and not t.structure:
		dmg *= 1.0 - _friendly_fire(u, t)
		dmg *= 1.0 - u.falloff * minf(u.pos.distance_to(t.pos) / u.reach, 1.0)
		if u.ammo > 0:
			u.ammo -= 1
			if u.ammo == 0:
				_reach[u.id] = u.min_reach
	dmg += imp
	if not swept:
		u.blocked = false
		u.cooldown = u.attack_time * u.fx_attack
		u.run = 0.0
		u.rest = GameData.CHARGE_REST
	events.append(
		{
			kind = "hit",
			attacker = u.id,
			target = t.id,
			ranged = u.ranged and not melee,
			charged = charged,
			side = side,
			impact = imp,
		}
	)
	if t.key == "gate":
		events.append({ kind = "gate_hit", attacker = u.id, id = t.id })
	t.hp -= dmg
	if t.hp <= 0.0:
		_die(t)
	elif morale_on and t.max_morale > 0.0 and not u.summoned: # a called troop's blow shakes no regiment (phase E Task 11:
		# called troops come back every cast, so their flank and rear hits broke whole regiments; the impact below still shakes)
		var cost: float = GameData.MORALE.charged if charged else 0.0
		if side == Combat.FLANK: # a ranged attacker's hit is always front
			cost += GameData.MORALE.flank_hit / GameData.BATTLE_PACE
		elif side == Combat.REAR:
			cost += GameData.MORALE.rear_hit / GameData.BATTLE_PACE
		if cost > 0.0:
			_shake(t, cost)
	if imp > 0.0 and morale_on and not t.dead: # phase E Ruling 7: the impact shakes the hit band (its morale, Task 5), weighed as the blow; BUG-34: not after a killing blow (_death_shock did). A called troop's impact still shakes, on purpose
		_shake(t, GameData.MORALE.impact_shock * Combat.impact_weight(u) * Combat.impact_fraction(u))
	if imp > 0.0 and u.cls == "cav" and not t.structure and _wall[t.id] == 0:
		_ride_in(u, t, imp)
	if u.cleave > 1 and not swept and not u.ranged and not t.structure:
		for o in _cleaved(u, t):
			if not o.dead:
				_hit(u, o, true)
	if not swept and not melee and not u.splash.is_empty() and u.ranged and not t.structure:
		_splash(u, t.pos, u.splash, "burst") # a grenade
	elif not swept and not u.splash.is_empty() and t.structure:
		_splash(u, t.pos, u.splash) # phase 8 Part 3 Task 3: a boulder bursts where it lands on its mark (_engine_mark)


## Volley by ranks (note 72): the reload is shared out among the ranks of `u`'s band, the front rank first, and a rank fires only in
## its own share. So a deep block fires all the time and a thin one in bursts, and the ranks before the firing one are down reloading
## (the view draws them kneeling). Read off the clock alone: nothing to keep, and a man who steps up a rank falls in by himself.
func _ranks_turn(u: SimUnit) -> bool:
	if u.rank < 0:
		return true
	var band: Dictionary = sides[u.side].bands[u.band]
	var n := ceili(band.ranks.size() / float(maxi(band.width, 1)))
	if n <= 1:
		return true
	var cycle := u.attack_time * u.fx_attack
	return int(fposmod(time + u.band * SALVO_SHIFT, cycle) / cycle * n) == u.rank % n


## All barrels of `u` at once, towards `t`: a fan of `volley.barrels` balls over `volley.spread` degrees, each into the first man in
## its line within reach. So a deep block suffers and a thin line lets most of the fan by. One that meets an own man is lost, as an
## arrow into a melee is; with half of them lost, or none on a foe, `u` holds its fire and looks again GameData.RESHOOT_WAIT later. One `volley` event for the view.
func _volley(u: SimUnit, t: SimUnit) -> void:
	var aim_at := u.pos.direction_to(t.pos)
	var rch := _reach[u.id]
	var near: Array[SimUnit] = []
	for i in _ids_near(u.pos, rch + CELL):
		if i != u.id and _dead[i] == 0 and _wall[i] != 2 and aim_at.dot(_pos[i] - u.pos) > 0.0:
			near.append(units[i])
	var n: int = u.volley.barrels
	var spread := deg_to_rad(u.volley.spread)
	var struck: Array[SimUnit] = []
	var lost := 0
	for k in n:
		var dir := aim_at.rotated(spread * ((k + rng.randf()) / n - 0.5))
		var first: SimUnit = null
		var at := rch
		for o in near:
			var d := o.pos - u.pos
			var along := d.dot(dir)
			if along > 0.0 and along < at and absf(d.cross(dir)) <= o.radius:
				first = o
				at = along
		if first == null:
			continue
		if first.side == u.side:
			lost += 1
		elif can_shoot(u, first):
			struck.append(first)
	if lost * 2 > n or struck.is_empty():
		u.cooldown = GameData.RESHOOT_WAIT
		return
	if u.ammo > 0:
		u.ammo -= 1
		if u.ammo == 0:
			_reach[u.id] = u.min_reach
	u.blocked = false
	u.cooldown = u.attack_time * u.fx_attack
	events.append({ kind = "volley", attacker = u.id, dir = aim_at, targets = struck.map(func(o: SimUnit) -> int: return o.id) })
	for o in struck:
		if o.dead: # an earlier ball of this volley killed him
			continue
		o.hp -= Combat.damage(u, o, Combat.FRONT, false)
		if o.hp <= 0.0:
			_die(o)


## A landed cavalry charge breaks into the block: the man it hits and the foes round him are thrown back, away from the
## rider, and those round him take IMPACT_BOWL of the impact. The rider then closes on his foe through the gap.
## A `brace` troop is never thrown (and from the front Combat.impact is 0, so no charge gets here).
func _ride_in(u: SimUnit, t: SimUnit, imp: float) -> void:
	var v := GameData.IMPACT_KNOCK * Combat.impact_fraction(u)
	if u.rank == 0 and sides[u.side].bands[u.band].order == Order.CHARGE:
		sides[u.side].bands[u.band].ride = GameData.RIDE_IN
	for i in _ids_near(t.pos, GameData.IMPACT_KNOCK_R):
		var o := units[i]
		if o.side == u.side or o.dead or o.structure or o.brace or o.engine or _wall[i] != 0 or o.cls == "cav":
			continue
		o.knock = u.pos.direction_to(o.pos) * v
		if o != t:
			o.hp -= imp * GameData.IMPACT_BOWL
			if o.hp <= 0.0:
				_die(o)


## A shot with `splash` (the Rock Thrower) bursts where it lands on its structure mark: every living man of either side
## within splash.radius of `at`, on the ground or the wall-top (or a ladder), takes splash.dmg (as an area spell:
## Combat.spell_damage, so the ground and the live effects count, never armour). Own men near the mark are hit too:
## friendly fire is part of it, and the thrower's own band stands out of range (its mark is reach away). Never a structure
## (the mark itself took the blow in _hit). One event of `kind` for the view (a grenade's `burst` is drawn when it lands).
func _splash(u: SimUnit, at: Vector2, sp: Dictionary, kind := "rock") -> void:
	var r: float = sp.radius
	var power: float = sp.dmg
	for i in _ids_near(at, r + SPELL_EDGE):
		if _pos[i].distance_to(at) <= r + _rad[i]:
			var t := units[i]
			if t.dead: # a boiler that burst in this burst took him
				continue
			t.hp -= Combat.spell_damage(u, t, power)
			if t.hp <= 0.0:
				_die(t)
	events.append({ kind = kind, at = at, radius = r, by = u.id, side = u.side })


## Up to `u.cleave` - 1 more foes for a melee blow on `t`: living, on u's level (ground, wall-top or ladder), their edge
## within u's reach, in front of u (towards `t`, within the front arc GameData.FLANK_COS: never one behind), nearest first.
func _cleaved(u: SimUnit, t: SimUnit) -> Array[SimUnit]:
	var front := u.pos.direction_to(t.pos)
	var rch := _reach[u.id]
	var found: Array[SimUnit] = []
	for i in _ids_near(u.pos, rch + CELL * 0.5): # CELL is twice the largest radius
		if i == t.id or _side[i] == u.side or _wall[i] != _wall[u.id]:
			continue
		var d := _pos[i] - u.pos
		if d.length() <= rch + _rad[i] and front.dot(d.normalized()) > GameData.FLANK_COS:
			found.append(units[i])
	found.sort_custom(
		func(a: SimUnit, b: SimUnit) -> bool:
			var da := u.pos.distance_squared_to(a.pos)
			var db := u.pos.distance_squared_to(b.pos)
			return da < db or (da == db and a.id < b.id)
	)
	return found.slice(0, u.cleave - 1)


## True when the last `window` seconds were quiet for `side`: the battle has run that long and fewer than AI_STALL_SHARE of
## its living foes (troops, not gates) died in them, so waiting gains it nothing (both sides waiting, or it is outshot).
## With few foes that is "none of them died". window <= AI_HOLDER_STALL.
func stalled(window: float, side: int) -> bool:
	if time < window:
		return false
	var n := 0
	for d in _deaths:
		n += 1 if d.x > time - window and int(d.y) != side else 0
	var foes := 0
	for u in units:
		foes += 1 if u.side != side and not u.dead and not u.structure else 0
	return n < maxf(1.0, GameData.AI_STALL_SHARE * foes)


## `t` is out of hit points: dead for every loop and grid, and what its death does to the others.
func _die(t: SimUnit) -> void:
	t.dead = true
	_dead[t.id] = 1
	last_death = time
	if not t.structure:
		_deaths.append(Vector2(time, t.side))
	while not _deaths.is_empty() and _deaths[0].x < time - GameData.AI_HOLDER_STALL:
		_deaths.pop_front()
	events.append({ kind = "death", id = t.id })
	if t.rank >= 0:
		Formations.step_up(self, t.side, t.band)
	if t.summoned:
		_unsummoned(t)
	if morale_on:
		_death_shock(t)
	_leave_ladder_place(t)
	if _wall[t.id] == 2: # fell off its ladder: room for the next climber
		_ladder_load[_ladder_of[t.id]] -= 1
		_ladder_of.erase(t.id)
	if t.key == "gate":
		_open_gate(gates.find(t), "gate_break")
	elif t.key == "section":
		_breach(t)
	elif t.structure:
		events.append({ kind = "tower_break", id = t.id })
	if not t.boiler.is_empty():
		_splash(t, t.pos, t.boiler) # the boiler bursts: men of either side round it
	if _raisers and not t.structure and not t.summoned and not t.machine and t.cls != "hero": # BUG-27: no machine or hero rises
		_raise_fallen(t) # phase 8 Part 2: a raiser of either side near the spot may bring him back


## The way through gate `k` is open for good to everyone: battered down ("gate_break", from _die) or opened
## from inside by the attacker's climbers ("gate_opened", from _gate_phase). The gate is dead for every rule after.
func _open_gate(k: int, cause: String) -> void:
	gates[k].dead = true
	_dead[gates[k].id] = 1
	_columns_charge()
	nav.set_blocked(gate_rects[k], false)
	if gates.all(func(g: SimUnit) -> bool: return g.dead):
		_nav_own = null # one grid for all again
	events.append({ kind = cause, id = gates[k].id })


## The ladder columns charge through the way that just opened; nobody waiting at a foot climbs any more (_think).
func _columns_charge() -> void:
	for u in units:
		if not u.dead and u.column >= 0:
			_leave_ladder_place(u)
			u.column = -1
			_orders_dirty = true


## True when `p` is in a siege's town: inside the walls, in the gateway or in a breach. Men there stand loose (phase E,
## Formations.in_ranks).
func in_town(p: Vector2) -> bool:
	return kind == "siege" and (inner.has_point(p) or gate_at(p) >= 0 or (not breaches.is_empty() and _in_breach(p)))


## True while the town is shut: every gate stands and no wall section is broken. Without walls false.
func town_shut() -> bool:
	for g in gates:
		if g.dead:
			return false
	return breaches.is_empty() and not gates.is_empty()


## Wall section `w` broke (phase 7 Task 14b): a breach, open ground to everyone as an open gate. Its cells open on both
## grids (a cell it shares with the gate or a tower stays blocked: NavGrid counts blocks), the troops on its wall-top
## and on a ladder against it fall (_fall), that ladder is down for good, its wall places are gone and the ladder
## columns charge.
func _breach(w: SimUnit) -> void:
	var r := section_rects[sections.find(w)]
	breaches.append(r)
	nav.set_blocked(r, false)
	if _nav_own != null:
		_nav_own.set_blocked(r, false)
	for k in ladder_spots.size():
		if r.grow(0.1).has_point(ladder_spots[k]):
			ladder_down[k] = Ladder.GONE
	for u in units:
		if u.dead:
			continue
		if _wall[u.id] == 1 and r.has_point(u.pos):
			_fall(u)
		elif _wall[u.id] == 2 and ladder_down[_ladder_of[u.id]] == Ladder.GONE:
			_ladder_load[_ladder_of[u.id]] -= 1
			_ladder_of.erase(u.id)
			u.climb = 0.0
			_fall(u)
	var spots := PackedVector2Array()
	for p in wall_spots:
		if not r.has_point(p):
			spots.append(p)
	wall_spots = spots
	_columns_charge()
	events.append({ kind = "wall_break", id = w.id })


## `u` falls off the wall-top or its ladder (a breach, _breach; a ladder pushed over, _ladder_phase): it stands on the ground where it was (the nearest free
## spot), still in its band (a besieger off the wall-top is in the town, _go_down), and loses `share` of
## its hit points, never its last one.
func _fall(u: SimUnit, share := GameData.BREACH_FALL) -> void:
	var g := nav_for(u.side)
	var p := g.nearest_free(u.pos) if g.is_blocked(u.pos) else u.pos
	u.stair = 0.0
	u.ride_to = Vector2.INF
	u.door = -1
	u.up_to = Vector2.INF
	if _wall[u.id] == 1 and u.side != defender:
		_go_down(u, p)
	else:
		_land(u, p)
	u.hp = maxf(u.hp - share * u.max_hp, minf(u.hp, 1.0))


## True if `p` lies in a breach.
func _in_breach(p: Vector2) -> bool:
	for r in breaches:
		if r.has_point(p):
			return true
	return false


# ---------- morale ----------
# Phase E Task 5: morale lives on the band (bands[b].morale, .state, Morale); a man's max_morale only says he has some.


## `u`'s band loses `by` x u's fx_morale (through _shake_band). Nothing for the hero, structures and engines (no band or
## no morale).
func _shake(u: SimUnit, by: float) -> void:
	if u.band >= 0 and u.max_morale > 0.0:
		_shake_band(u.side, u.band, by * u.fx_morale)


## Band `b` of `side` loses `by` x MORALE.loss_scale; at 0 it breaks (_set_morale). Nothing for a band that runs (it
## only rallies) or has no morale.
func _shake_band(side: int, b: int, by: float) -> void:
	var bd: Dictionary = sides[side].bands[b]
	if bd.max_morale <= 0.0 or bd.state == Morale.ROUTING or bd.state == Morale.SHATTERED:
		return
	_set_morale(side, b, bd.morale - by * GameData.MORALE.loss_scale * sides[side].morale_keep)


## Band `b`'s morale becomes `v` (clamped to 0 to its max) and its state follows: a fighting band breaks at 0
## (_break_band) and wavers under waver_at of its max; a crumbling band stops crumbling above waver_at.
func _set_morale(side: int, b: int, v: float) -> void:
	var bd: Dictionary = sides[side].bands[b]
	bd.morale = clampf(v, 0.0, bd.max_morale)
	var low: bool = bd.morale < GameData.MORALE.waver_at * bd.max_morale
	if bd.state == Morale.STEADY or bd.state == Morale.WAVERING:
		if bd.morale <= 0.0:
			_break_band(side, b)
		else:
			bd.state = Morale.WAVERING if low else Morale.STEADY
	elif bd.state == Morale.CRUMBLING and not low and bd.morale > 0.0:
		bd.state = Morale.STEADY
		for u in units:
			if u.side == side and u.band == b:
				u.crumbling = false


## A troop died (`t.dead` is set): its band loses MORALE.casualty x its max / the men it started with, so losing every
## man costs casualty x its max; a dead hero shakes every band of his side by hero_fall.
func _death_shock(t: SimUnit) -> void:
	if t.max_morale <= 0.0:
		if t == sides[t.side].hero:
			for b: int in sides[t.side].bands:
				_shake_band(t.side, b, GameData.MORALE.hero_fall)
		return
	if t.band >= 0:
		var bd: Dictionary = sides[t.side].bands[t.band]
		_shake(t, GameData.MORALE.casualty * bd.max_morale / maxi(bd.men0, 1))


## Band `b` of `side` has no morale left. One that `breaks` "crumble" fights on: every living man crumbles. Else every
## living man routs at once; the band is SHATTERED when it has rallied before or has under half the men it started with,
## else ROUTING. Its rout spreads (_spread_rout).
func _break_band(side: int, b: int) -> void:
	var bd: Dictionary = sides[side].bands[b]
	bd.morale = 0.0
	if bd.breaks == "crumble":
		bd.state = Morale.CRUMBLING
		for u in units:
			if u.side == side and u.band == b and not u.dead and not u.crumbling:
				u.crumbling = true
				events.append({ kind = "crumble", id = u.id })
		return
	var alive := 0
	for u in units:
		if u.side == side and u.band == b and not u.dead:
			alive += 1
			if not u.routed:
				_rout(u)
	bd.state = Morale.SHATTERED if bd.rallied or alive * 2 < bd.men0 else Morale.ROUTING
	bd.calm_t = 0.0
	bd.unsafe = false
	Formations.step_up(self, side, b) # out of the ranks at once (rank_face off)
	_spread_rout(side, b)


## Band `b` of `side` has just broken: every other band of its side that does not crumble, with a living man within
## MORALE.ally_rout_r of one of b's, loses ally_rout, once, in band id order. A band it breaks spreads it on (the chain).
func _spread_rout(side: int, b: int) -> void:
	var r: float = GameData.MORALE.ally_rout_r
	var near := { }
	for m: SimUnit in sides[side].bands[b].men:
		if m.dead:
			continue
		var lo := _cell(m.pos - Vector2(r, r), CELL)
		var hi := _cell(m.pos + Vector2(r, r), CELL)
		for x in range(maxi(lo.x, 0), mini(hi.x + 1, _gw)):
			for y in range(maxi(lo.y, 0), mini(hi.y + 1, _gh)):
				var i := _ghead[y * _gw + x]
				while i != -1:
					var o := i
					i = _gnext[i]
					var ob := units[o].band
					if (
						_side[o] == side and not _dead[o] and ob >= 0 and ob != b and not near.has(ob)
						and _pos[o].distance_squared_to(m.pos) <= r * r
					):
						near[ob] = true
	var ks := near.keys()
	ks.sort()
	for k: int in ks:
		if sides[side].bands[k].breaks != "crumble":
			_shake_band(side, k, GameData.MORALE.ally_rout)


## What a fighting troop's think (every 0.2 s) adds to its band's morale step (_morale_bands): outnumbered (at least
## outnumber_min foes in its 3x3 crowd cells, outnumber_ratio times its friends there; the counts _crowd_push has just
## made), a foe within calm_r, near its living hero. A crumbling troop loses its hit points (_crumble).
func _morale_step(u: SimUnit) -> void:
	if u.band < 0:
		return
	var bd: Dictionary = sides[u.side].bands[u.band]
	bd.seen += 1
	if _near_foes >= GameData.MORALE.outnumber_min and _near_foes >= GameData.MORALE.outnumber_ratio * _near_friends:
		bd.hard += u.fx_morale
	if bd.morale < bd.max_morale:
		if not bd.hot and not _calm(u):
			bd.hot = true
		var h := sides[u.side].hero
		var ar: float = GameData.MORALE.hero_aura_radius
		if h != null and not h.dead and u.pos.distance_squared_to(h.pos) <= ar * ar:
			bd.aura += 1
	if u.crumbling:
		_crumble(u)


## Every band's morale step, once every THINK_EVERY steps (each man has thought once since the last): a fighting band
## drains outnumber_rate per second times the share of its men outnumbered, recovers recover_rate when none of its men
## has a foe within calm_r, plus hero_aura_rate times the share of its men near its hero. A routing band rallies after
## rally_time seconds with no foe within rally_safe of any of its men (_rally_band).
func _morale_bands() -> void:
	var dt := THINK_EVERY * STEP
	var m: Dictionary = GameData.MORALE
	for s in sides:
		for b: int in s.bands:
			var bd: Dictionary = s.bands[b]
			if bd.max_morale <= 0.0:
				continue
			if bd.state == Morale.ROUTING:
				bd.calm_t = 0.0 if bd.unsafe else bd.calm_t + dt
				bd.unsafe = false
				if bd.calm_t >= m.rally_time - 0.001:
					_rally_band(s.index, b)
			elif bd.state != Morale.SHATTERED and bd.seen > 0:
				var rate: float = -m.outnumber_rate * m.loss_scale / GameData.BATTLE_PACE * bd.hard / bd.seen
				if bd.morale < bd.max_morale:
					if not bd.hot:
						rate += m.recover_rate
					rate += m.hero_aura_rate / GameData.BATTLE_PACE * bd.aura / bd.seen
				if rate != 0.0:
					_set_morale(s.index, b, bd.morale + rate * dt)
			bd.seen = 0
			bd.hard = 0.0
			bd.hot = false
			bd.aura = 0


## One think (0.2 s) of a crumbling troop: loses crumble_rate of its max hp per second (its band stops crumbling once
## its morale is back above waver_at, _set_morale). With foes always near it never recovers, so it dies in max_hp /
## (crumble_rate x max_hp) s.
func _crumble(u: SimUnit) -> void:
	u.hp -= GameData.MORALE.crumble_rate / GameData.BATTLE_PACE * u.max_hp * THINK_EVERY * STEP
	if u.hp <= 0.0:
		_die(u)


## No foe within calm_r of `u`.
func _calm(u: SimUnit) -> bool:
	var r: float = GameData.MORALE.calm_r
	var t := u.target
	if t != null and u.pos.distance_squared_to(t.pos) <= r * r:
		return false
	var f := _nearest_foe(u, u.pos, r)
	return f == null or u.pos.distance_squared_to(f.pos) > r * r


## `u` starts to run (its band broke, _break_band): no target, no shape, no order.
func _rout(u: SimUnit) -> void:
	u.routed = true
	u.shape = "line" # a runner has no formation: no wall's slow walk or arrow guard; _think gives it back its band's shape on rally
	u.target = null
	_push[u.id] = Vector2.ZERO # the crush it routed in must not carry it: only the think of a fighting unit refreshes it
	events.append({ kind = "rout", id = u.id })
	_run_from_foe(u)


## A routed unit thinks (every 0.2 s): picks where to run; a foe within rally_safe keeps its band from rallying.
func _rout_think(u: SimUnit) -> void:
	if not _run_from_foe(u) and u.band >= 0:
		sides[u.side].bands[u.band].unsafe = true


## A ROUTING band rallies (at most once a battle, Amendment 1) when it still has at least half the men it started with:
## its morale is rally_at of its max and every living runner stops; with fewer it is SHATTERED and runs on.
func _rally_band(side: int, b: int) -> void:
	var bd: Dictionary = sides[side].bands[b]
	var alive := 0
	for u in units:
		if u.side == side and u.band == b and not u.dead:
			alive += 1
	if alive * 2 < bd.men0:
		bd.state = Morale.SHATTERED
		return
	bd.rallied = true
	bd.state = Morale.STEADY
	_set_morale(side, b, GameData.MORALE.rally_at * bd.max_morale)
	for u in units:
		if u.side == side and u.band == b and not u.dead and u.routed:
			_rally(u)


## `u` stops running. It stays in its band (its regiment) and takes its place in its ranks again (Formations.sync).
func _rally(u: SimUnit) -> void:
	u.routed = false
	u.run = 0.0
	events.append({ kind = "rally", id = u.id })


## Sets where a routed unit runs: away from the nearest foe within rout_look, else the way to its side's edge. True when
## no foe is within rally_safe (it is out of reach and may rally). PLAY-11: a straight run, but blocked ground ahead is rounded by the nav waypoint (ROUT_AHEAD);
## a unit boxed in with no path stays where it is, routed, until it is cut down or rallies; it never blocks the end
## (only fighting units count) and never loops.
func _run_from_foe(u: SimUnit) -> bool:
	u.terrain = terrain_at(u.pos) # the ground's slowing counts for a runner too
	u.mods = GameData.TERRAIN.get(u.terrain, { })
	_set_mods(u)
	var look: float = GameData.MORALE.rout_look
	var safe: float = GameData.MORALE.rally_safe
	var foe := _nearest_foe(u, u.pos, maxf(look, safe))
	var d2 := INF if foe == null else u.pos.distance_squared_to(foe.pos)
	var away := u.pos - foe.pos if foe != null and d2 <= look * look else Vector2.ZERO
	u.flee_dir = away.normalized() if away != Vector2.ZERO else _edge_dir[u.side]
	var g := nav_for(u.side)
	if g != null: # PLAY-11: round blocked ground (a wall, a building, a river) instead of pressing against it
		var goal := u.pos + u.flee_dir * ROUT_AHEAD
		var w := g.waypoint(u.pos, goal)
		if w != Vector2.INF and w != goal and w != u.pos:
			u.flee_dir = u.pos.direction_to(w)
	return d2 > safe * safe


## `p`'s nearest arena edge as a unit vector (left, right, top, bottom: the first on a tie).
func _nearest_edge(p: Vector2) -> Vector2:
	var d := [p.x - arena.position.x, arena.end.x - p.x, p.y - arena.position.y, arena.end.y - p.y]
	var dirs := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
	var best := 0
	for i in 4:
		if d[i] < d[best]:
			best = i
	return dirs[best]


## A routed unit within a metre of where its centre may stand at the arena's edge.
func _at_edge(u: SimUnit) -> bool:
	var p := u.pos
	return (
		p.x - _lo[u.id].x <= 1.0 or _hi[u.id].x - p.x <= 1.0
		or p.y - _lo[u.id].y <= 1.0 or _hi[u.id].y - p.y <= 1.0
	)


## A routed unit has left the field: dead for every loop, grid and search, a survivor in the result.
func _flee_field(u: SimUnit) -> void:
	u.fled = true
	u.dead = true
	_dead[u.id] = 1
	events.append({ kind = "fled", id = u.id })


## `d` metres inside gate `k`; the main square when the town has no gate.
func gate_inside(d: float, k := 0) -> Vector2:
	if k >= gates.size():
		return keep.get("pos", arena.get_center())
	return gates[k].pos - out_at(gates[k].pos) * (d + CityLayouts.WALL_T * 0.5)


## Before the first step: the ladders stand where the besieger's climbers are: each side of the town gets its share by the
## climbers before it, at that side's places nearest its gate first.
func _place_ladders() -> void:
	var men := PackedInt32Array([0, 0, 0, 0])
	for u in units:
		if u.side != defender and not u.dead and u.cls in GameData.CLIMB_GROUPS and not u.no_climb:
			men[CityLayouts.side_at(inner, u.pos)] += 1
	var free := [[], [], [], []] # per side of the town, its places
	for p in _ladder_places:
		free[CityLayouts.side_at(inner, p)].append(p)
	var given := PackedInt32Array([0, 0, 0, 0])
	ladder_spots = PackedVector2Array()
	while ladder_spots.size() < _ladder_count:
		var best := -1
		for s in 4:
			if not free[s].is_empty() and (best < 0 or men[s] * (given[best] + 1) > men[best] * (given[s] + 1)):
				best = s
		given[best] += 1
		ladder_spots.append(free[best].pop_front())


## Siege, at the start: the defender's groups take GameData.DEFAULT_POSTS. Units of a WALL_GROUPS group posted on
## the walls fill wall_spots in id order and stand there for the whole battle; the rest of them, and every other group
## posted on the walls, take the gate post. The gate post holds just inside the gate (the keep's yard without one), the
## keep post holds the keep's yard. A person's defender moves them with deploy_line before the first step.
func _take_posts() -> void:
	for u in units: # taken anew (_redeployed)
		if u.side == defender and u.on_wall:
			_take_off_wall(u)
	tower_spots = PackedVector2Array()
	wall_spots = _wall_spots()
	for b: Dictionary in blocks:
		if b.piece == "tower":
			for k in GameData.TOWER_SPOTS:
				tower_spots.append(
					b.rect.get_center()
					+ Vector2.from_angle(TAU * k / GameData.TOWER_SPOTS)
					* minf(b.rect.size.x, b.rect.size.y) * 0.3,
				)
	var guard_at := _guard_spots()
	var taken := { }
	for c: String in guard_at:
		for p: Vector2 in guard_at[c]:
			taken[p] = true
	var spots: Array[Vector2] = []
	for p in wall_spots:
		if not taken.has(p):
			spots.append(p)
	var at_gate: Array[int] = []
	var at_keep: Array[int] = []
	var up: Array[int] = []
	var next := 0
	for u in units:
		if u.side != defender or u.dead or not (u.cls in GameData.GROUPS):
			continue
		var post: String = GameData.DEFAULT_POSTS.get(u.cls, "gate")
		if guard_at.has(u.cls) and not guard_at[u.cls].is_empty():
			_put_on_wall(u, guard_at[u.cls].pop_front())
			up.append(u.id)
		elif post == "walls" and u.cls in GameData.WALL_GROUPS and not u.no_climb and next < spots.size():
			_put_on_wall(u, spots[next])
			up.append(u.id)
			next += 1
		elif post == "keep":
			at_keep.append(u.id)
		else:
			at_gate.append(u.id)
	_wall_bands(defender, up)
	order_units(defender, at_keep, Order.HOLD, keep.pos)
	if gates.size() < 2 or not SideAI.garrison_posts(self, defender, at_gate): # several gates: the regiments share them
		order_units(defender, at_gate, Order.HOLD, gate_inside(SideAI.GATE_INFANTRY))


## Per class of GameData.LADDER_GUARDS, the wall places its guards take: for each ladder in turn, that many of the
## places nearest the ladder's top that no guard has yet. Empty without ladders.
func _guard_spots() -> Dictionary:
	var out := { }
	if ladder_spots.is_empty():
		return out
	var left: Array[Vector2] = []
	for p in wall_spots:
		left.append(p)
	for c: String in GameData.LADDER_GUARDS:
		out[c] = []
		for k in ladder_spots.size():
			var top := _top(k)
			left.sort_custom(
				func(a: Vector2, b: Vector2) -> bool:
					var da := a.distance_squared_to(top)
					var db := b.distance_squared_to(top)
					return da < db or (da == db and a.y < b.y),
			)
			for i in mini(GameData.LADDER_GUARDS[c], left.size()):
				out[c].append(left.pop_front())
	return out

# ---------- ladders ----------


## Where ladder `k` stands on the ground (GameData.LADDER_FOOT out from the wall) and where it reaches the wall-top
## (the wall's middle line).
func _foot(k: int) -> Vector2:
	return ladder_spots[k] + out_at(ladder_spots[k]) * GameData.LADDER_FOOT


func _top(k: int) -> Vector2:
	return ladder_spots[k] - out_at(ladder_spots[k]) * CityLayouts.WALL_T * 0.5


## The ladder a stuck melee unit of a besieger (its target walled off, or none) goes to: the nearest with a free place
## (fewer than LADDER_CLIMBERS on it or on their way to its foot), unless the standing gate is nearer (then -1: it
## batters the gate). A unit on its way keeps its place until it thinks again (_think gives it up and takes it anew).
## -1 too without ladders, with every ladder full, for a unit of no CLIMB_GROUPS class and for one already in the town.
## (Phase B kept the computer off the ladders until the gate fell, because men queueing at a foot were missing from the
## gate; the owner wants Charge to use them, so only the nearer way and a free place decide now.)
func _ladder_for(u: SimUnit) -> int:
	if ladder_spots.is_empty() or not (u.cls in GameData.CLIMB_GROUPS) or u.no_climb or u.went_down:
		return -1
	var best := -1
	var bd := INF
	for k in ladder_spots.size():
		var d := u.pos.distance_squared_to(_foot(k))
		if _ladder_load[k] + _ladder_want[k] < GameData.LADDER_CLIMBERS and ladder_down[k] == 0 and d < bd:
			best = k
			bd = d
	var g := gate_near(u.pos)
	if g >= 0 and u.pos.distance_squared_to(gate_outside(0.0, g)) < bd:
		return -1
	return best


## `u` gives up the place it took at a ladder's foot (_ladder_for, or its column), if any.
func _leave_ladder_place(u: SimUnit) -> void:
	if u.ladder >= 0:
		_ladder_want[u.ladder] -= 1
		u.ladder = -1


## `u` holds a place at ladder `k`'s foot (charging men cut off pass a ladder with no free place by, _ladder_for).
func _take_ladder_place(u: SimUnit, k: int) -> void:
	u.ladder = k
	_ladder_want[k] += 1


## The ladder whose column `u` waits in (its band's `ladder`), -1 for none.
## BUG-34: a shooting engine's lane across the line of fire: its place among its side's living shooting engines, by id,
## in 5 lanes (the old `id % 5` put two engines whose ids collide on one spot).
func _engine_lane(u: SimUnit) -> int:
	var n := 0
	for o in units:
		if o.id >= u.id:
			break
		if o.side == u.side and o.engine and o.ranged and not o.dead:
			n += 1
	return n % 5


func _column(u: SimUnit) -> int:
	return u.column


## A besieger's CHARGE of `ids` (own, living, sorted; a person's order or the computer's, SideAI._attack) while the
## town is shut (town_shut) and it has ladders: SideAI.column_men of its CLIMB_GROUPS men on the ground (with the side's column men and its
## other charging men) wait in the ladder columns, evenly over the ladders (the first ones one more). Column men stay,
## from any earlier Charge (the farthest from the foot leave a column too long and charge with `ids`, only those of
## `ids` themselves, and only while `ids` holds a free climber; with none the columns are left as they are), the free men of
## `ids` nearest the foot fill a column too short; a man in column k has `column` = k (he stays in his band, phase E), and
## Formations lays each column out as a file out from the foot. The front men climb (_think) and the file
## steps up; a man who routs or dies frees his place; when the gate falls or a breach opens the columns charge
## (_columns_charge). Returns the rest of `ids` (with the `ids` men cut from a column too long), who charge (the gate
## while it stands). `ids` itself without ladders, with a way in open or for the defender.
func _ladder_columns(side: int, ids: Array[int]) -> Array[int]:
	if ladder_spots.is_empty() or side == defender or not town_shut():
		return ids
	var n := ladder_spots.size()
	var by: Array = [] # per ladder, the men of `ids` already in its column
	for k in n:
		by.append([] as Array[int])
	var asked := { }
	for id in ids:
		asked[id] = true
	var want := 0 # the side's men on the ground already charging, outside `ids`, count towards the share
	for u in units: # every column man, from any earlier Charge: one column a ladder
		if (
			u.side != side or u.dead or u.routed or u.band == -1 or u.went_down or _wall[u.id] != 0
			or not (u.cls in GameData.CLIMB_GROUPS) or u.no_climb
		):
			continue
		if _column(u) >= 0:
			by[_column(u)].append(u.id)
		elif not asked.has(u.id) and sides[side].bands[u.band].order == Order.CHARGE:
			want += 1
	var free: Array[int] = []
	var rest: Array[int] = []
	for id in ids:
		var u: SimUnit = units[id]
		if not (u.cls in GameData.CLIMB_GROUPS) or u.no_climb or u.went_down or u.on_wall:
			rest.append(id)
		elif _column(u) < 0:
			free.append(id)
	if free.is_empty():
		return rest # no free climber to place: the columns stay as they are, whatever else is charging
	want += free.size()
	for k in n:
		want += by[k].size()
	var live := 0 # ladders not broken: only they get a file
	for k in n:
		live += 1 if ladder_down[k] != Ladder.GONE else 0
	if live == 0:
		return ids
	want = SideAI.column_men(live, want)
	var nth := 0 # of the live ones
	var ways := PackedByteArray([0, 0, 0, 0]) # per side of the town, 1 with a ladder up or a gate: its men go in there
	for g in gates:
		ways[CityLayouts.side_at(inner, g.pos)] = 1
	for k in n:
		if ladder_down[k] == 0:
			ways[CityLayouts.side_at(inner, ladder_spots[k])] = 1
	for k in n:
		var at := CityLayouts.side_at(inner, ladder_spots[k])
		if ladder_down[k] == Ladder.GONE:
			continue # its file was let go when it broke (_ladder_phase)
		var cap := want / live + (1 if nth < want % live else 0)
		nth += 1
		var foot := _foot(k)
		var col: Array[int] = by[k]
		if col.size() > cap: # only men of `ids` leave a column; the others of an earlier Charge stay
			var mine := col.filter(func(id: int) -> bool: return asked.has(id))
			mine.sort_custom(
				func(a: int, b: int) -> bool:
					var da := units[a].pos.distance_squared_to(foot)
					var db := units[b].pos.distance_squared_to(foot)
					return da < db or (da == db and a < b)
			)
			for id: int in mine.slice(maxi(cap - (col.size() - mine.size()), 0)):
				_leave_ladder_place(units[id])
				units[id].column = -1 # BUG-34
				rest.append(id)
		elif col.size() < cap and not free.is_empty():
			# the nearest free men to the foot, one linear scan a man (take is 1 or 2 a second); `free` is sorted by id,
			# so the first of equal distances is the lowest id
			var d := PackedFloat32Array()
			for id in free:
				var s := CityLayouts.side_at(inner, units[id].pos)
				d.append(units[id].pos.distance_squared_to(foot) if s == at or ways[s] == 0 else INF)
			for i in mini(cap - col.size(), free.size()):
				var best := 0
				for j in range(1, d.size()):
					if d[j] < d[best]:
						best = j
				if d[best] == INF: # the others have a way in on their own side
					break
				col.append(free[best])
				free.remove_at(best)
				d.remove_at(best)
			col.sort()
			for id in col:
				_leave_ladder_place(units[id])
				_take_ladder_place(units[id], k)
				units[id].column = k
				_orders_dirty = true
	rest.append_array(free)
	rest.sort()
	return rest


## Ladder `k` with men on it is pushed over by the defenders at its top, and raised again by the men at its foot
## (GameData.LADDER_PUSH_R and below).
func _ladder_phase(k: int) -> void:
	if ladder_down[k] == Ladder.LYING:
		var men := 0
		for o in _ids_near(_foot(k), GameData.LADDER_RAISE_R):
			var u := units[o]
			men += 1 if _side[o] != defender and _wall[o] == 0 and not u.routed and not u.no_climb and u.cls in GameData.CLIMB_GROUPS else 0
		if men < GameData.LADDER_RAISERS:
			return
		_ladder_work[k] += STEP
		if _ladder_work[k] >= GameData.LADDER_RAISE_TIME:
			_ladder_work[k] = 0.0
			ladder_down[k] = Ladder.UP
			_orders_dirty = true
			events.append({ kind = "ladder_up", ladder = k })
		return
	var pushers := 0
	for o in _ids_near(ladder_spots[k], GameData.LADDER_PUSH_R):
		if _wall[o] != 1:
			continue
		var u := units[o]
		pushers += 1 if _side[o] == defender and not u.ranged and not u.routed and u.stair <= 0.0 else 0
	if pushers == 0 or rng.randf() >= mini(pushers, GameData.LADDER_PUSH_MEN) * STEP / GameData.LADDER_PUSH_WORK:
		return
	ladder_down[k] = Ladder.LYING
	for id: int in _ladder_of.keys():
		if _ladder_of[id] == k:
			_ladder_of.erase(id)
			units[id].climb = 0.0
			units[id].pos = _foot(k)
			_fall(units[id], GameData.LADDER_FALL)
	_ladder_load[k] = 0
	_ladder_falls[k] += 1
	if _ladder_falls[k] >= GameData.LADDER_FALLS: # broken: its file is free again and goes where the others go
		ladder_down[k] = Ladder.GONE
		for u in units:
			if u.column == k:
				_leave_ladder_place(u)
				u.column = -1
	_orders_dirty = true
	events.append({ kind = "ladder_fall", ladder = k })


## `u` steps onto ladder `k`: loose in its band (orders and selections pass it by, _own_ids) until it is on the wall-top.
func _start_climb(u: SimUnit, k: int) -> void:
	_leave_ladder_place(u)
	_ladder_of[u.id] = k
	_ladder_load[k] += 1
	_ladder_next[k] = time + GameData.CLIMB_TIME / GameData.LADDER_CLIMBERS # the next man waits for a free rung
	_wall[u.id] = 2
	_walled = true
	u.climb = GameData.CLIMB_TIME
	u.column = -1 # out of the column: the next man steps up
	u.target = null
	u.mode = Mode.FREE
	u.terrain = ""
	u.mods = { }
	_set_mods(u)
	_push[u.id] = Vector2.ZERO
	_via[u.id] = Vector2.INF
	_climb_place(u)


## A climber goes up its ladder from the foot to the wall's face; at the top it stands on the wall-top.
func _climb_step(u: SimUnit) -> void:
	u.climb -= STEP
	if u.climb > 0.0:
		_climb_place(u)
		return
	var k: int = _ladder_of[u.id]
	_ladder_of.erase(u.id)
	_ladder_load[k] -= 1
	u.climb = 0.0
	_moved2 = maxf(_moved2, u.pos.distance_squared_to(_top(k)))
	_put_on_wall(u, _top(k))


func _climb_place(u: SimUnit) -> void:
	var k: int = _ladder_of[u.id]
	var out := out_at(ladder_spots[k])
	var p := ladder_spots[k] + out * (u.radius + GameData.LADDER_FOOT * u.climb / GameData.CLIMB_TIME)
	_moved2 = maxf(_moved2, u.pos.distance_squared_to(p))
	u.pos = p
	u.facing = -out
	_pos[u.id] = p


## A besieger off the wall-top (down the stairs, _stair_end) stands at `p` in the town, loose in its band (Formations).
## It is `went_down` from then on (see _gate_phase).
func _go_down(u: SimUnit, p: Vector2) -> void:
	u.went_down = true
	_land(u, p)


## `u` leaves the wall-top and stands on the ground at `p`.
func _land(u: SimUnit, p: Vector2) -> void:
	u.on_wall = false
	u.wall_post = false
	_wall[u.id] = 0
	_moved2 = maxf(_moved2, u.pos.distance_squared_to(p))
	_free_bounds(u)
	_teleport(u, p)
	u.target = null

# ---------- stair doors ----------


## Siege defender, in battle: its STAIR_GROUPS units of `ids` take the free wall and tower places nearest the segment
## a-b (a point when a == b), in order along it; those on the ground walk to the door
## nearest their place and climb (_think), those up there walk the wall-top to it; each stays in its band (phase E: a
## wall order splits nothing, it marks `wall_post`). The rest of `ids` (other classes, or no place left) hold on the
## ground at the door nearest `a`, with their whole bands. False, and nothing changes, unless `a` is on a wall or
## tower block of this side's town and some of `ids` take orders (see order_units). The Captain (never in a band, so
## order_units leaves him out) goes up by a door too when `ids` has him and he is on the ground: he takes the place
## after the others', stays in no band, and the person walks him on the wall-top (_think).
func wall_order(side: int, ids: Array[int], a: Vector2, b: Vector2) -> bool:
	var plan := _wall_plan(side, ids, a, b)
	if plan.is_empty():
		return false
	var up: Array[int] = plan.up
	var rest: Array[int] = plan.rest
	var places: Array[Vector2] = plan.places
	for id in plan.own:
		_marked.erase(id)
	if plan.hero_up and places.size() > up.size():
		sides[side].hero.up_to = places[up.size()] # _think walks him to a door
	for i in range(mini(places.size(), up.size()), up.size()):
		rest.append(up[i])
	up.resize(mini(places.size(), up.size()))
	if not rest.is_empty(): # first, as its band order reaches their band's men below (phase E) and ends their way up
		rest.sort()
		order_units(side, rest, Order.HOLD, doors[_door_for(a, side)])
	if not up.is_empty():
		_wall_band(side, up)
		for i in up.size():
			var u := units[up[i]]
			if u.on_wall and u.stair <= 0.0:
				u.slot = places[i]
				_wall_bounds(u)
			else:
				u.up_to = places[i] # its slot is the door until it is up (_think, _stair_end)
	return true


## What a wall order at a-b would do: {own, up (who may take the stairs), rest (to the door), hero_up, places (on the
## wall-top, along a-b)}; empty when it is no wall order. wall_order and OrderPreview.
func _wall_plan(side: int, ids: Array[int], a: Vector2, b: Vector2) -> Dictionary:
	if kind != "siege" or side != defender or doors.is_empty() or not _on_wall_block(a):
		return { }
	var own := _own_ids(side, ids)
	var hero := sides[side].hero
	var hero_up := (
		hero != null and hero.id in ids and not hero.dead and not hero.on_wall and hero.stair <= 0.0
		and hero.cls in GameData.STAIR_GROUPS
	)
	if own.is_empty() and not hero_up:
		return { }
	var up: Array[int] = []
	var rest: Array[int] = []
	for id in own:
		(up if units[id].cls in GameData.STAIR_GROUPS and not units[id].no_climb else rest).append(id)
	var places := _free_places(up.size() + (1 if hero_up else 0), a, b, up)
	return { own = own, up = up, rest = rest, hero_up = hero_up, places = places }


## `ids` (own, living) keep a place on the wall-top (`wall_post`: _wants_wall); their bands stay as they are.
func _wall_band(_side: int, ids: Array[int]) -> void:
	for id in ids:
		units[id].wall_post = true


## `ids` (own, living, on a wall) keep their wall places.
func _wall_bands(side: int, ids: Array[int]) -> void:
	_wall_band(side, ids)


## True when `u` keeps a place on the wall-top (`wall_post`): a defender belongs up there.
func _wants_wall(u: SimUnit) -> bool:
	return u.wall_post


## The door nearest `from` with no foe of `side` standing at it (_door_free); the nearest of all when every one has.
func _door_for(from: Vector2, side: int) -> int:
	var best := -1
	var near := 0
	for k in doors.size():
		var d := from.distance_squared_to(doors[k])
		if d < from.distance_squared_to(doors[near]):
			near = k
		if (best < 0 or d < from.distance_squared_to(doors[best])) and _door_free(k, side):
			best = k
	return best if best >= 0 else near


## No living foe of `side` on the ground within GameData.STAIR_R of door `k`'s spot (`on_wall`: nor on the wall-top
## within it of the door's top), and its top is not in a breach.
func _door_free(k: int, side: int, on_wall := false) -> bool:
	if not breaches.is_empty() and _in_breach(_door_top(k)): # its stairs end on the rubble
		return false
	for o in _ids_near(doors[k], GameData.STAIR_R):
		if _side[o] != side and not _wall[o]:
			return false
	if on_wall: # going down: a foe on the wall-top at the door's top stops him too
		for o in _ids_near(_door_top(k), GameData.STAIR_R):
			if _side[o] != side and _wall[o] == 1:
				return false
	return true


## Where door `k`'s stairs come out on the wall-top: at its town side, behind the ranks.
func _door_top(k: int) -> Vector2:
	return doors[k] + out_at(doors[k]) * (CityLayouts.DOOR_IN + CityLayouts.WALL_T * 0.5 - GameData.WALL_RANK_GAP)


## `u` on the wall-top heads down: it walks to the top of the nearest clear door (_door_for) and, there with the door
## clear, takes the stairs.
func _to_door(u: SimUnit) -> void:
	var k := _door_for(u.pos, u.side)
	u.door = k
	u.slot = _door_top(k)
	if u.pos.distance_squared_to(u.slot) <= GameData.STAIR_R * GameData.STAIR_R:
		# PLAY-02: a door held by foes would freeze the man for good: after STAIR_BLOCK_WAIT s he fights his way down
		u.door_block = 0.0 if _door_free(k, u.side) else u.door_block + THINK_EVERY * STEP
		if u.door_block == 0.0 or u.door_block >= GameData.STAIR_BLOCK_WAIT:
			u.door_block = 0.0
			_start_stair(u)
			return
	_push[u.id] = _crowd_push(u)


## `u` takes the stairs of its door: STAIR_TIME seconds where it stands, fighting nobody.
func _start_stair(u: SimUnit) -> void:
	u.stair = GameData.STAIR_TIME
	u.ride_to = doors[u.door] if u.on_wall else _door_top(u.door) # he stays put in the sim, the view carries him there
	u.target = null
	_push[u.id] = Vector2.ZERO
	_via[u.id] = Vector2.INF


## True for a person's Captain whom the person walks (not one on his way up a wall order's stairs, nor one who fights by
## himself, SimSide.hero_auto, while no steering is given).
func _steered(u: SimUnit) -> bool:
	var s := sides[u.side]
	return u == s.hero and s.controller == "human" and u.up_to == Vector2.INF and (not s.hero_auto or s.hero_move != Vector2.ZERO)


## The foe a Captain who fights by himself goes for: the nearest within HERO_AUTO_R, else the one his nearest fighting
## melee man fights, so he never runs at the foe alone. Null while neither is there.
func _auto_target(u: SimUnit) -> SimUnit:
	var t := _nearest(u, u.pos, GameData.HERO_AUTO_R)
	if t != null and u.pos.distance_to(t.pos) <= GameData.HERO_AUTO_R:
		return t
	t = null
	var best := INF
	for o in units:
		if o.side != u.side or o.dead or o.routed or o.ranged or o.engine or o.target == null or o.target.dead or o.target.structure:
			continue
		var d := u.pos.distance_squared_to(o.pos)
		if d < best and o.pos.distance_to(o.target.pos) <= GameData.HERO_AUTO_R:
			best = d
			t = o.target
	return t


## Captain mode: a steered Captain who stands still (he does not move, so a key held against the wall counts; walking resets the count) within STAIR_R of a
## door's spot (on the ground) or its top (on the wall-top) for STAIR_ENTER seconds, with no foe on the door
## (_door_free), takes the stairs. Every step; after a ride he has to leave the spot first (`door_wait` is negative
## till then).
## PLAY-06: how far a Captain who waits at a stair door is on his way in, 0 to 1 (0 when he is not waiting; the view draws a ring).
func door_progress(u: SimUnit) -> float:
	return clampf(u.door_wait / GameData.STAIR_ENTER, 0.0, 1.0) if u.stair <= 0.0 else 0.0


func _enter_door(u: SimUnit) -> void:
	var k := -1
	for i in doors.size():
		if u.pos.distance_squared_to(_door_top(i) if u.on_wall else doors[i]) <= GameData.STAIR_R * GameData.STAIR_R:
			k = i
			break
	if k < 0:
		u.door_wait = 0.0
	elif u.door_wait >= 0.0:
		var still := u.speed_now <= STILL_MOVE * _speed[u.id] # he does not move: standing, or pressed against the wall with the key held
		u.door_wait = u.door_wait + STEP if still and _door_free(k, u.side, u.on_wall) else 0.0
		if u.door_wait >= GameData.STAIR_ENTER - STEP * 0.5:
			u.door = k
			if not u.on_wall:
				u.up_to = _door_top(k) # where _stair_end puts him
			_start_stair(u)


## Off the stairs: a unit that went up stands on the wall-top at the door's top and walks to its place (`up_to`); one
## that went down stands at the door's spot (a besieger is then `went_down`). One that was ordered back meanwhile stays
## where it is (an order that ends a way up clears `up_to`, a wall order on the way down gives it a `wall_post`).
func _stair_end(u: SimUnit) -> void:
	var k := u.door
	u.door = -1
	u.stair = 0.0
	u.ride_to = Vector2.INF
	u.door_wait = -1.0 # a Captain steps out of the spot before the next ride
	if u.on_wall and u.side != defender:
		_go_down(u, doors[k])
	elif u.on_wall and not _wants_wall(u):
		_land(u, doors[k])
	elif u.up_to != Vector2.INF:
		if not u.on_wall:
			_put_on_wall(u, _door_top(k))
		u.slot = u.up_to
		u.up_to = Vector2.INF
		_wall_bounds(u)

# ---------- deployment ----------


## Where `side` may deploy: in a field battle the strip DEPLOY_DEPTH deep (east-west) across the whole arena, centred
## on the side's start; in a siege the defender's is `inner`, an attacker's the whole arena but deploy_hole. Always cut to the arena.
func deploy_zone(side: int) -> Rect2:
	if kind == "siege" and defender >= 0:
		return inner if side == defender else arena
	return BattleSetup.field_zone(arena, sides[side].start)


## The town and DEPLOY_WALL_GAP metres round it, where no besieger may deploy; empty for anyone else.
func deploy_hole(side: int) -> Rect2:
	if kind != "siege" or defender < 0 or side == defender:
		return Rect2()
	return inner.grow(GameData.DEPLOY_WALL_GAP + (0.0 if gates.is_empty() else CityLayouts.TOWER_SIZE))


## Before the first step: the whole bands of `side`'s units `ids` (living, of a class group; units on a wall come down
## first) stand along the line from `a` to `b`, side by side (Formations.lay_bands), as many files in all as fit its length
## at SPACING (a point: each band its own width), the first rank on the line, facing away from it towards the nearest
## enemy, holding. Both ends and every unit are kept in deploy_zone and on free ground. A siege defender's line that
## starts on a wall or tower block puts its WALL_GROUPS units on the free wall and tower spots nearest the line, in order
## along it; the rest stand on the ground just inside the wall behind that stretch. False, and nothing moves, once the
## battle has stepped or when none of `ids` is such a unit. Draws no random numbers.
func deploy_line(side: int, ids: Array[int], a: Vector2, b: Vector2) -> bool:
	if time > 0.0:
		return false
	var own := _deploy_own(side, ids)
	if own.is_empty():
		return false
	for id in own:
		if units[id].on_wall:
			_take_off_wall(units[id])
	_walled = _wall.has(1)
	own = _own_ids(side, own)
	if kind == "siege" and side == defender and _on_wall_block(a):
		own = _deploy_on_wall(own, a, b)
	if not own.is_empty():
		_deploy_ground(side, own, a, b)
	if kind == "siege" and side != defender and defender >= 0:
		_place_ladders()
		_redeployed = true
	return true


## Every living man of the bands of `ids` of `side`: who deploy_line moves (OrderPreview too).
func _deploy_own(side: int, ids: Array[int]) -> Array[int]:
	var bs := { }
	for id in ids:
		if id >= 0 and id < units.size():
			var u := units[id]
			if u.side == side and not u.dead and u.cls in GameData.GROUPS:
				bs[u.band] = true
	var own: Array[int] = [] # whole bands (phase E), their men on a wall too
	for u in units:
		if u.side == side and not u.dead and bs.has(u.band):
			own.append(u.id)
	return own


## `ids` split into [those who may stand on the wall-top, the others].
func _deploy_split(ids: Array[int]) -> Array[Array]:
	var up: Array[int] = []
	var rest: Array[int] = []
	for id in ids:
		if units[id].cls in GameData.WALL_GROUPS and not units[id].no_climb:
			up.append(id)
		else:
			rest.append(id)
	return [up, rest]


## Before the first step: the whole bands of `side`'s units `ids` take formation shape `shape` as set_shape and stand in
## it at once (each band laid out at its goal, every unit kept in deploy_zone and on free ground, as deploy_line).
## Units on a wall stay on their spots. False, and nothing changes, once the battle has stepped, for an unknown shape or
## when none of `ids` is the side's. Draws no random numbers.
func deploy_shape(side: int, ids: Array[int], shape: String) -> bool:
	var own := _own_ids(side, ids)
	if time > 0.0 or not GameData.SHAPES.has(shape) or own.is_empty():
		return false
	set_shape(side, own, shape)
	var zone := deploy_zone(side)
	var bs := { }
	for id in own:
		bs[units[id].band] = true
	for b: int in bs:
		_deploy_band(side, b, zone)
	return true


## Before the first step: band `b` of `side` stands at its goal at once, its ground men in ranks in id order, or as a
## block there when they stand loose (in a town), kept in `zone` and on free ground.
func _deploy_band(side: int, b: int, zone: Rect2, taken := { }) -> void:
	var band: Dictionary = sides[side].bands[b]
	band.anchor = band.goal
	band.facing = band.goal_facing
	var list := []
	for u in units:
		if u.side == side and not u.dead and u.band == b:
			list.append(u)
	Formations.form(self, sides[side], b, list) # loose men (in a town) get a block at the goal
	if not band.ranks.is_empty():
		Formations.rank_slots(self, sides[side], b)
	var ground := list.filter(func(u: SimUnit) -> bool: return not u.on_wall)
	var want := PackedVector2Array()
	for u: SimUnit in ground:
		u.facing = band.facing
		want.append(u.slot)
	var spots := _deploy_spots(want, zone, deploy_hole(side), taken)
	for i in ground.size():
		_teleport(ground[i], spots[i])


## Where men with the slots `want` are put at deployment, in the same order: the slot itself, or for one that lies in a
## house, out of `zone` or too near a man of `taken`, the nearest free spot. Adds them to `taken`. _deploy_band and
## OrderPreview.
func _deploy_spots(want: PackedVector2Array, zone: Rect2, hole: Rect2, taken: Dictionary) -> PackedVector2Array:
	var spots := want.duplicate()
	var moved: Array[int] = []
	for i in want.size():
		var p := _deploy_point(want[i], zone, hole)
		if p.distance_squared_to(want[i]) > 0.01 or not _clear_of(taken, p, DEPLOY_NEAR):
			moved.append(i)
		else:
			spots[i] = p
			taken.get_or_add(Vector2i(p.floor()), []).append(p)
	for i in moved: # his place is in a house, out of the zone or taken
		var p := _deploy_point(want[i], zone, hole)
		var at := p
		var ring := 0
		while not _clear_of(taken, at, DEPLOY_NEAR) and ring < DEPLOY_RINGS:
			ring += 1
			var best := INF
			for x in range(-ring, ring + 1):
				for y in [-ring, ring] if absi(x) < ring else range(-ring, ring + 1):
					var q: Vector2 = p + Vector2(x, y) * SPACING
					var d := q.distance_squared_to(p)
					if d < best and zone.has_point(q) and not hole.has_point(q) and (nav == null or not nav.is_blocked(q)) and _clear_of(taken, q, DEPLOY_NEAR):
						best = d
						at = q
		spots[i] = at
		taken.get_or_add(Vector2i(at.floor()), []).append(at)
	return spots


## No man in `taken` (1 m squares to places) stands within `r` (1 m at most) of `p`.
func _clear_of(taken: Dictionary, p: Vector2, r: float) -> bool:
	var c := Vector2i(p.floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for q: Vector2 in taken.get(c + Vector2i(x, y), []):
				if q.distance_squared_to(p) < r * r:
					return false
	return true


## The ground a gate, tower or wall section `t` stands on (no area for null).
func block_of(t: SimUnit) -> Rect2:
	if t == null:
		return Rect2()
	if t in gates:
		return gate_rects[gates.find(t)]
	if t in sections:
		return section_rects[sections.find(t)]
	for b: Dictionary in blocks:
		if b.piece == "tower" and b.rect.has_point(t.pos):
			return b.rect
	return Rect2()


func _on_wall_block(p: Vector2) -> bool:
	return wall_block_at(p).has_area()


## The ladders with men on them now.
func ladders_climbed() -> Array[int]:
	var out: Array[int] = []
	for k in _ladder_load.size():
		if _ladder_load[k] > 0:
			out.append(k)
	return out


## The wall or tower block at `p` (no area for none).
func wall_block_at(p: Vector2) -> Rect2:
	for b: Dictionary in blocks:
		if (b.piece == "wall" or b.piece == "tower") and b.rect.has_point(p):
			return b.rect
	return Rect2()


## The WALL_GROUPS units of `ids` onto the free wall and tower spots nearest the segment a-b, in order along it.
## Returns the ids left for the ground.
func _deploy_on_wall(ids: Array[int], a: Vector2, b: Vector2) -> Array[int]:
	var split := _deploy_split(ids)
	var up: Array[int] = split[0]
	var rest: Array[int] = split[1]
	var free := _free_places(up.size(), a, b, up)
	for i in up.size():
		if i < free.size():
			_put_on_wall(units[up[i]], free[i])
		else:
			rest.append(up[i])
	up.resize(free.size())
	if not up.is_empty():
		_wall_bands(units[up[0]].side, up)
	rest.sort()
	return rest


## At most `n` wall and tower places nearest the segment a-b, in order along it, that no living unit (but those of
## `skip`) stands on or is on its way up to.
func _free_places(n: int, a: Vector2, b: Vector2, skip: Array[int]) -> Array[Vector2]:
	var mine := { }
	for id in skip:
		mine[id] = true
	var taken := { }
	for u in units:
		if not u.dead and not mine.has(u.id):
			if u.on_wall:
				taken[u.slot] = true
			elif u.up_to != Vector2.INF:
				taken[u.up_to] = true
	var free: Array[Vector2] = []
	for p in wall_spots + tower_spots:
		if not taken.has(p):
			free.append(p)
	free.sort_custom(
		func(p: Vector2, q: Vector2) -> bool:
			var dp := p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, a, b))
			var dq := q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q, a, b))
			return dp < dq or (dp == dq and (p.x < q.x or (p.x == q.x and p.y < q.y))),
	)
	free.resize(mini(free.size(), n))
	var along := b - a
	free.sort_custom(
		func(p: Vector2, q: Vector2) -> bool:
			var tp := along.dot(p - a)
			var tq := along.dot(q - a)
			return tp < tq or (tp == tq and a.distance_squared_to(p) < a.distance_squared_to(q)),
	)
	return free


## The line a-b of `n` men as it fits the deploy zone: {mid, facing, width (files; 0: each band keeps its own), ranks (the
## deepest a band may stand)}. _deploy_ground and OrderPreview.
func _deploy_fit(side: int, n: int, a: Vector2, b: Vector2) -> Dictionary:
	var zone := deploy_zone(side)
	var hole := deploy_hole(side)
	a = _deploy_point(a, zone, hole)
	b = _deploy_point(b, zone, hole)
	var mid := (a + b) / 2.0
	var width := floori(a.distance_to(b) / SPACING) # 0 for a point: each band keeps its width
	var f := line_facing(side, a, b)
	# The ranks stand FORMATION_ROW apart behind the line: widen it until ceil(n / width) ranks fit the zone.
	# (one block's depth; class offsets and a zone narrower than the widened line are not counted: the men too many, and
	# those whose place a house takes, go to the nearest free spots, _deploy_band.)
	# PLAY-10: a line dragged against the back of the zone moves forward until its ranks fit, instead of the overflow
	# ranks being clamped onto the edge and stacked.
	var rows := ceili(n / float(width)) if width > 0 else 1
	var deficit := (rows - 1) * GameData.FORMATION_ROW - _depth_behind(mid, f, zone)
	if deficit > 0.0 and deficit <= _depth_behind(mid, -f, zone): # only when the ranks then fit; a zone too shallow keeps the widening below
		a = _deploy_point(a + f * deficit, zone, hole)
		b = _deploy_point(b + f * deficit, zone, hole)
		mid = (a + b) / 2.0
	var ranks := maxi(floori(_depth_behind(mid, f, zone) / GameData.FORMATION_ROW) + 1, 1)
	var need := ceili(n / float(ranks))
	if width > 0 and need > width:
		width = need
	return { mid = mid, facing = f, width = width, ranks = ranks }


## `ids` (own, living, sorted, on the ground) hold along a-b, their bands side by side, and stand there at once (see
## deploy_line).
func _deploy_ground(side: int, ids: Array[int], a: Vector2, b: Vector2) -> void:
	var zone := deploy_zone(side)
	var fit := _deploy_fit(side, ids.size(), a, b)
	var mid: Vector2 = fit.mid
	var f: Vector2 = fit.facing
	var ranks: int = fit.ranks
	order_units(side, ids, Order.HOLD, mid, f, fit.width)
	var men := { }
	for id in ids:
		men[units[id].band] = men.get(units[id].band, 0) + 1
	var bs: Array[int] = []
	bs.assign(men.keys())
	bs.sort()
	_widen(sides[side], bs, men, ranks, mid, f)
	var taken := { } # 1 m squares to the men deployed there
	for bid in bs:
		_deploy_band(side, bid, zone, taken)


## A band of `bs` too deep for `ranks` ranks stands wider, and the row is laid out again (`s`: the side, or
## OrderPreview's copy of it).
func _widen(s: SimSide, bs: Array[int], men: Dictionary, ranks: int, mid: Vector2, f: Vector2) -> void:
	var wider := false
	for bid in bs:
		var band: Dictionary = s.bands[bid]
		if band.width * ranks < men[bid]:
			Formations.set_width(self, band, ceili(men[bid] / float(ranks)))
			wider = true
	if wider:
		Formations.lay_bands(self, s, bs, men, mid, f)


## The way a line from `a` to `b` of `side` faces: away from the line, towards the nearest enemy; a point faces the
## nearest enemy, else the side's facing. Used by deploy_line and the right-drag line order.
func line_facing(side: int, a: Vector2, b: Vector2) -> Vector2:
	var mid := (a + b) / 2.0
	var t := nearest_enemy(side, mid)
	var f: Vector2 = sides[side].facing
	if floori(a.distance_to(b) / SPACING) > 0:
		f = (b - a).orthogonal().normalized()
		if t != null and f.dot(t.pos - mid) < 0.0:
			f = -f
	elif t != null and t.pos != mid:
		f = mid.direction_to(t.pos)
	return f


## Metres from `p` back (against `f`) to the edge of `zone`.
func _depth_behind(p: Vector2, f: Vector2, zone: Rect2) -> float:
	var d := INF
	if f.x > 0.001:
		d = minf(d, (p.x - zone.position.x) / f.x)
	elif f.x < -0.001:
		d = minf(d, (zone.end.x - p.x) / -f.x)
	if f.y > 0.001:
		d = minf(d, (p.y - zone.position.y) / f.y)
	elif f.y < -0.001:
		d = minf(d, (zone.end.y - p.y) / -f.y)
	return maxf(d, 0.0)


## `p` inside `zone`, outside `hole` and on free ground (`nav`, not nav_for: nobody starts in the gateway).
func _deploy_point(p: Vector2, zone: Rect2, hole := Rect2()) -> Vector2:
	p = p.clamp(zone.position, zone.end)
	if hole.has_point(p):
		p = _out_of(hole, p)
	if nav != null and nav.is_blocked(p):
		p = nav.nearest_free(p)
	return p


## `u` stands at `p` at once (its slot too), with the terrain there.
func _teleport(u: SimUnit, p: Vector2) -> void:
	u.pos = p
	u.slot = p
	u.terrain = terrain_at(p)
	u.mods = GameData.TERRAIN.get(u.terrain, { })
	_set_mods(u)
	_pos[u.id] = p


func _take_off_wall(u: SimUnit) -> void:
	_land(u, _ground[u.id])


## `u`'s centre stays inside the arena (on the ground; see _put_on_wall for the wall-top).
func _free_bounds(u: SimUnit) -> void:
	var r := Vector2(u.radius, u.radius)
	_lo[u.id] = arena.position + r
	_hi[u.id] = arena.end - r


## `u` stands on the wall-top at `p` (its slot too); Formations pass it by (it stands loose up there, in its band).
func _put_on_wall(u: SimUnit, p: Vector2) -> void:
	_ground[u.id] = u.pos
	u.on_wall = true
	u.pos = p
	u.slot = p
	u.terrain = ""
	u.mods = GameData.WALL_TOP
	u.shape = "line"
	_set_mods(u)
	_pos[u.id] = p
	_push[u.id] = Vector2.ZERO
	_wall[u.id] = 1
	_walled = true
	_wall_bounds(u)


## A unit walks the wall-top: its centre stays inside the wall's outer face, or as far out as its place on a tower (and off the
## town side: _on_wall_top).
func _wall_bounds(u: SimUnit) -> void:
	var top := inner.grow(CityLayouts.WALL_T - u.radius).expand(u.slot)
	_lo[u.id] = top.position
	_hi[u.id] = top.end


## Places along every wall block, WALL_SPACING apart, in GameData.WALL_RANKS lines side by side across its thickness
## (a place inside a tower's block is left out), sorted by distance to the nearest gate.
func _wall_spots() -> PackedVector2Array:
	var spots: Array[Vector2] = []
	var tower_rects: Array[Rect2] = []
	for b: Dictionary in blocks:
		if b.piece == "tower":
			tower_rects.append(b.rect)
	for b: Dictionary in blocks:
		if b.piece != "wall":
			continue
		var r: Rect2 = b.rect
		var along := Vector2.RIGHT if r.size.x >= r.size.y else Vector2.DOWN
		var across := along.orthogonal()
		if across.dot(out_at(r.get_center())) < 0.0: # towards the besiegers
			across = -across
		var length := maxf(r.size.x, r.size.y)
		var thick := minf(r.size.x, r.size.y)
		var n := maxi(floori(length / GameData.WALL_SPACING), 1)
		var start := r.get_center() - along * length * 0.5
		for k in n:
			for rank in GameData.WALL_RANKS:
				var p := start + along * (k + 0.5) * length / n
				p += across * (thick * 0.25 - rank * GameData.WALL_RANK_GAP)
				var free := not tower_rects.any(
					func(tr: Rect2) -> bool:
						return tr.has_point(p),
				)
				if free:
					spots.append(p)
	var far := { } # place to its distance from the nearest gate
	for p in spots:
		far[p] = INF
		for r in gate_rects:
			far[p] = minf(far[p], p.distance_squared_to(r.get_center()))
	spots.sort_custom(
		func(a: Vector2, b: Vector2) -> bool:
			var da: float = far[a]
			var db: float = far[b]
			return da < db or (da == db and (a.y < b.y or (a.y == b.y and a.x < b.x))),
	)
	return PackedVector2Array(spots)


## The keep clock: attackers of one side alone in the keep's yard (no defender in it) for KEEP_TAKE_TIME take the keep.
## Looks only at the crowd grid cells around the yard.
func _keep_phase() -> void:
	var alone := -1
	var contested := false
	for o in _ids_near(keep.pos, keep.r):
		if units[o].routed or units[o].engine: # BUG-40: a man who runs or an unescorted engine neither holds nor takes the keep
			continue
		if _side[o] == defender:
			contested = true
		elif alone == -1:
			alone = _side[o]
		elif alone != _side[o]:
			contested = true
	keep_by = alone
	keep_contested = contested and alone != -1
	if alone == -1 or contested:
		keep_hold = 0.0
		return
	keep_hold += STEP
	if keep_hold >= GameData.KEEP_TAKE_TIME - STEP * 0.5: # 300 steps of 1/30 s add up to a hair under 10
		keep_taken_by = alone


## Climbers open the standing gate `k` from inside (GameData.GATE_OPENERS): that many attackers who came down off the
## wall-top (SimUnit.went_down) on the ground within GATE_OPEN_R of the inner gate point, with no defender on the ground
## there, for GATE_OPEN_TIME seconds in a row.
func _gate_phase(k: int) -> void:
	var openers := 0
	for o in _ids_near(gate_inside(GATE_HOLD_OFF, k), GameData.GATE_OPEN_R):
		if _wall[o] or units[o].routed: # BUG-40: a routed man contests nothing
			continue
		if _side[o] == defender:
			openers = -1
			break
		if units[o].went_down:
			openers += 1
	if openers < GameData.GATE_OPENERS:
		_open_hold[k] = 0.0
		return
	_open_hold[k] += STEP
	if _open_hold[k] >= GameData.GATE_OPEN_TIME - STEP * 0.5: # 150 steps of 1/30 s add up to a hair under 5
		gate_opened[k] = 1
		_open_gate(k, "gate_opened")


## Ids of the living units within `r` of `c`, in crowd grid order; looks only at the grid cells around it.
func _ids_near(c: Vector2, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var a := _cell(c - Vector2(r + CELL, r + CELL), CELL)
	var b := _cell(c + Vector2(r + CELL, r + CELL), CELL)
	for x in range(maxi(a.x, 0), mini(b.x + 1, _gw)):
		for y in range(maxi(a.y, 0), mini(b.y + 1, _gh)):
			var i := _ghead[y * _gw + x]
			while i != -1:
				if not _dead[i] and _pos[i].distance_to(c) <= r:
					out.append(i)
				i = _gnext[i]
	return out


## PLAY-03: the computer's siege defender Captain goes up the stairs to meet wall-top climbers while the yard is quiet (no
## foe in `inner`), follows them along the wall-top, and comes down again once none is left up there.
func _captain_wall_duty(u: SimUnit) -> void:
	if kind != "siege" or u.side != defender or sides[u.side].controller == "human" or doors.is_empty() or u.stair > 0.0:
		return
	var best: SimUnit = null
	var yard_quiet := true
	for o in units:
		if o.side == u.side or o.dead or o.routed or o.structure:
			continue
		if o.on_wall:
			if best == null or u.pos.distance_squared_to(o.pos) < u.pos.distance_squared_to(best.pos):
				best = o
		elif inner.has_point(o.pos):
			yard_quiet = false
	if best == null:
		u.wall_post = false # none left up there: down the stairs
	elif u.on_wall:
		u.slot = best.pos
	elif yard_quiet and u.cls in GameData.STAIR_GROUPS and u.up_to == Vector2.INF:
		u.wall_post = true
		u.up_to = best.pos


## Terrain under the unit, target, push away from overlapping same-side units.
## Target by mode: a human side's hero hits the nearest enemy in reach and never walks to it; a unit in formation
## (FOLLOW or HOLD) only fights enemies near its slot; everyone else takes the nearest enemy anywhere.
func _think(u: SimUnit) -> void:
	var was := u.ladder # the ladder it was heading for (its column's, or _ladder_for's)
	u.brawl = false
	_leave_ladder_place(u)
	if u.routed: # runs: no target, no order; looks again for the foe and a way to rally every 0.2 s
		if (_step_index + u.id) % THINK_EVERY == 0:
			_rout_think(u)
		return
	if _wall[u.id] == 2 or u.stair > 0.0: # on a ladder or the stairs: climbs, looks for nobody
		return
	if u == sides[u.side].hero and (_step_index + u.id) % THINK_EVERY == 0:
		_captain_wall_duty(u)
	if _wall[u.id]: # keeps its WALL_TOP mods
		if not breaches.is_empty() and _in_breach(u.pos): # walked onto the rubble of a breach
			_fall(u)
			return
		if _steered(u): # the person walks the Captain on the wall-top (_walk_wall); he hits what is in reach
			u.mode = Mode.HERO
			var e := _nearest(u, u.pos, _reach[u.id] + CELL)
			u.target = e if e != null and u.pos.distance_to(e.pos) <= _reach[u.id] + e.radius else null
			_push[u.id] = _crowd_push(u)
			return
		u.mode = Mode.FREE
		if u.side == defender and not _wants_wall(u): # ordered to the ground: down the nearest stairs
			u.target = null
			_to_door(u)
			return
		if u.ranged: # the regiment it was sent at, else the nearest enemy, looked for only as far as it can shoot
			u.target = _band_man(_marked[u.id], u.pos, _reach[u.id]) if _marked.has(u.id) else null
			if u.target == null:
				u.target = _nearest(u, u.pos, _reach[u.id] + CELL)
			return
		# melee: the nearest enemy on the wall-top or a ladder within WALL_FIGHT_R of its post (a defender) or of
		# itself (a besieger, which goes down into the town when there is none)
		var from := u.slot if u.side == defender else u.pos
		var lim := GameData.WALL_FIGHT_R if u.side == defender else GameData.WALL_SEEK_R # PLAY-02: a climber clears the wall-top nearby before it goes down
		_top_only = true
		var e := _nearest(u, from, lim)
		_top_only = false
		u.target = e if e != null and from.distance_squared_to(e.pos) <= lim * lim else null
		if u.target == null and u.side != defender:
			_to_door(u)
		else:
			u.door = -1
			_push[u.id] = _crowd_push(u)
		return
	var steered := _steered(u)
	if (
		not ladder_spots.is_empty() and u.side != defender
		and u.cls in GameData.CLIMB_GROUPS and not u.no_climb and not steered
	):
		if _column(u) >= 0: # waiting in a column: keeps its place there
			_take_ladder_place(u, _column(u))
		for k in ladder_spots.size():
			if (
				_ladder_load[k] < GameData.LADDER_CLIMBERS and ladder_down[k] == Ladder.UP and time >= _ladder_next[k]
				and (gates.is_empty() or town_shut() or was == k) # a way in open: only one cut off and sent there
				and u.pos.distance_squared_to(_foot(k)) <= GameData.LADDER_R * GameData.LADDER_R
			):
				_start_climb(u, k)
				return
	if u.up_to != Vector2.INF: # on its way up the stairs: to the nearest clear door, then up (fights near it meanwhile)
		var k := _door_for(u.up_to, u.side)
		u.door = k
		u.slot = doors[k]
		if (
			u.pos.distance_squared_to(doors[k]) <= GameData.STAIR_R * GameData.STAIR_R
			and _door_free(k, u.side)
		):
			_start_stair(u)
			return
	u.terrain = terrain_at(u.pos)
	u.mods = GameData.TERRAIN.get(u.terrain, { })
	u.shape = _unit_shape(u)
	_set_mods(u)
	var s := sides[u.side]
	var rch := _reach[u.id]
	if steered or (u == s.hero and u.up_to != Vector2.INF):
		# the person's Captain, or one on a wall order's way to the door (steering ends it, set_hero_move): hits what is in reach
		u.mode = Mode.HERO if steered else Mode.FORMATION # FORMATION: he is ranged, keeps walking to his slot, the door
		var t := _nearest(u, u.pos)
		u.target = t if t != null and u.pos.distance_to(t.pos) <= rch + t.radius else null
	elif u.engine and u.ranged:
		# a mangonel (Ruling 13) shoots the foe's towers, then its gate, never a troop; under Charge it takes its stand
		# at STOP_AT x its reach from that mark (out of a tower's reach), with none left it stands where it is
		var t := _engine_mark(u)
		u.target = t
		u.mode = Mode.FORMATION
		if _charging(u) and t == null:
			u.slot = u.pos
		elif _charging(u): # side by side across the line of fire, ENGINE_GAP apart (ponytail: by id, 5 lanes; ids of one block are consecutive)
			var d := t.pos.direction_to(u.pos)
			u.slot = t.pos + d * rch * STOP_AT + d.orthogonal() * ENGINE_GAP * (_engine_lane(u) - 2)
	elif (
		u.side != defender and _own_gate(u.pos) >= 0
		and GameData.CLASSES.get(u.cls, { }).get("gate_first", false) and _charging(u)
	): # phase 7 Ruling 12: under Charge a besieger's siege troops go for the standing gate first
		u.mode = Mode.FREE
		u.target = gates[_own_gate(u.pos)]
	elif u.engine: # hits only structures: holds its slot, and under Charge with no gate to batter stands where it is
		u.mode = Mode.FORMATION
		u.target = null
		if _charging(u):
			u.slot = u.pos
	elif u.went_down and town_shut():
		# in the town with the gate shut: fights the foe nearest the inner gate point within GATE_OPEN_R of it (or within
		# its own distance from it, on the way there), else goes there to open it
		var p := gate_inside(GATE_HOLD_OFF, gate_near(u.pos))
		var lim := maxf(u.pos.distance_to(p), GameData.GATE_OPEN_R)
		var t := _nearest(u, p, lim)
		u.target = t if t != null and p.distance_squared_to(t.pos) <= lim * lim else null
		u.mode = Mode.FREE
		if u.target == null:
			u.mode = Mode.FORMATION
			u.slot = p
	elif u.band != -1 and (u.column >= 0 or u.rank >= 0 or s.bands[u.band].order != Order.CHARGE):
		u.mode = Mode.FORMATION
		var lim := maxf(rch, GameData.HOLD_ENGAGE)
		var t := u.target
		if u.rank >= 0: # phase E Task 3: in ranks he strikes from his slot (_rank_target), or breaks out to fight (brawl)
			u.target = _rank_target(u, s.bands[u.band])
			u.brawl = u.target != null and not _keeps_ranks(u, s.bands[u.band])
			if u.brawl and u.ranged: # a shooter leaves his slot only for a foe too near to shoot at; a mage and a mounted shooter never do
				u.brawl = (
					not u.mage and u.kite <= 0.0 and hits_melee(u, u.target)
					and u.slot.distance_to(u.target.pos) <= GameData.MELEE_ENGAGE_R + u.target.radius
				)
			if u.brawl and u.rank > 0 and u.cls != "cav":
				u.run = 0.0 # a man who comes up from behind the front rank brings no charge (Combat.impact): the charge was the front's
		elif ( # a melee man fighting a foe in his reach keeps it: a newcomer at his flank or rear is not met (shooters take the nearest)
			u.ranged or t == null or t.dead or t.routed or u.pos.distance_to(t.pos) > rch + t.radius
			or u.slot.distance_squared_to(t.pos) > lim * lim
		):
			t = _nearest(u, u.slot, lim)
			u.target = t if t != null and u.slot.distance_squared_to(t.pos) <= lim * lim else null
		if u.turn == 0.0 and u.target == null and u.pos.distance_to(u.slot) <= GameData.SLOT_TOLERANCE:
			var b: Dictionary = s.bands[u.band] # at its slot with nothing to fight: faces the way its formation does
			u.facing = -out_at(u.pos) if u.column >= 0 else b.facing
			if u.shape != "line" and GameData.SHAPES[u.shape].get("all_round", false):
				u.facing = u.slot_face # a hollow square or ring faces out (Formations)
	else:
		u.mode = Mode.FREE
		u.target = _nearest(u, u.pos)
		# a computer-played defender's hero (in no group, so SideAI never orders it) stays behind its standing gate:
		# only enemies inside the walls or within its reach, else it holds where it is
		var t := u.target
		if (
			u == s.hero and u.side == defender and town_shut() and t != null
			and not inner.has_point(t.pos) and u.pos.distance_to(t.pos) > rch + t.radius
		):
			u.target = null
		var at: Vector2 = s.plan.get("hero_at", Vector2.INF) if u == s.hero and s.controller != "human" else Vector2.INF
		if at != Vector2.INF and (t == null or at.distance_to(t.pos) > GameData.AI_HERO_LEASH): # his army holds or advances: he keeps with its foot
			u.target = null
			u.mode = Mode.FORMATION
			u.slot = at
		if u == s.hero and s.controller == "human": # hero_auto (_steered is false)
			u.target = _auto_target(u) if u.target != null else null
			if u.target == null: # waits where he is; FREE would send a besieger's hero to the gate alone
				u.mode = Mode.FORMATION
				u.slot = u.pos
		if u.target != null and u.mage and GameData.SPELLS[u.spell].kind in OWN_SPELLS:
			_follow_fight(u)
	_push[u.id] = _crowd_push(u)
	if morale_on and u.max_morale > 0.0 and (_step_index + u.id) % THINK_EVERY == 0:
		_morale_step(u)
	if nav != null:
		var w := _way(u)
		# A target no path leads to, or none at all for a charging melee attacker (only wall units left, which melee
		# cannot reach): a charging climber goes to its ladder (_ladder_for), the others batter the standing gate
		# (never a ranged unit: it shoots over the wall or waits)
		var t := u.target
		if u.side != defender and not u.ranged and (_cut_off or (t == null and u.mode == Mode.FREE)):
			var k := _ladder_for(u) if u.mode == Mode.FREE else -1
			if k >= 0: # walks to the ladder's foot as to a slot; climbs when it gets there (above)
				u.ladder = k
				_ladder_want[k] += 1
				u.target = null
				u.mode = Mode.FORMATION
				u.slot = _foot(k)
				w = _way(u)
			elif gate_near(u.pos) >= 0:
				u.target = gates[gate_near(u.pos)]
				w = _way(u)
		_via[u.id] = w


## What `u`, a man in the ranks of band `b`, strikes (phase E Rulings 5 and 6). A shooter (or mage): the nearest man of
## its band's target band within its reach (_band_man), else the nearest foe within max(reach, HOLD_ENGAGE) of its slot.
## A melee man: in rank 1, or rank 2 with reach >= SECOND_RANK_REACH, the nearest foe within his reach + SLOT_SLACK of his
## slot (one he fights keeps him); a man of an outer file of any rank only a foe on his side of the band; the rest hold.
## In a figure shape (wedge, hollow square, ring) every man strikes from his slot.
func _rank_target(u: SimUnit, b: Dictionary) -> SimUnit:
	var rch := _reach[u.id]
	if u.ranged:
		var t := _close_foe(u)
		if t != null:
			return t
		t = _band_man(b.target, u.pos, rch) if b.target >= 0 else null
		if t == null:
			var lim := maxf(rch, GameData.HOLD_ENGAGE)
			t = _nearest(u, u.slot, lim)
			if t != null and u.slot.distance_squared_to(t.pos) > lim * lim:
				t = null
		return t
	if b.away > 0: # breaking off: no foe holds him but one of the regiment he is sent at
		return _band_man(b.target, u.pos, rch) if b.target >= 0 else null
	if not _keeps_ranks(u, b):
		var foe := _brawl_target(u, b)
		return foe if foe != null else _join_target(u, b)
	var out := 0.0 # the side of the band an outer file's man may strike to: -1 file 0, 1 the last file, 0 any
	var fig: bool = u.shape != "line" and GameData.SHAPES[u.shape].has("figure") # a wedge, square or ring: no files
	if not fig and (u.rank > 1 or (u.rank == 1 and u.reach < GameData.SECOND_RANK_REACH)):
		var n: int = b.ranks.size()
		var w: int = b.width
		@warning_ignore("integer_division")
		var last := (n - 1) / w
		var count := w if u.rank < last else n - last * w
		if u.file == 0:
			out = -1.0
		elif u.file == count - 1:
			out = 1.0
		else:
			return null
		if count == 1:
			out = 0.0 # a single file: both sides are outer
	var lim := rch + GameData.SLOT_SLACK
	var t := u.target
	if t == null or t.dead or t.routed or u.slot.distance_to(t.pos) > lim + t.radius:
		t = _nearest(u, u.slot, lim + CELL * 0.5) # CELL is twice the largest radius
		if t == null or u.slot.distance_to(t.pos) > lim + t.radius:
			return null
	if u.rank >= 1 and out != 0.0 and (t.pos - u.slot).dot(b.facing.orthogonal()) * out <= 0.0:
		return null # an outer file's man turns only to his own side
	return t


## True when the men of `u`'s band `b` fight from their slots: a shield wall, square, ring or wedge that holds or walks. One
## sent to attack breaks out at contact like a line and forms up again when it is told to hold (owner note 66).
func _keeps_ranks(u: SimUnit, b: Dictionary) -> bool:
	return b.order != Order.CHARGE and GameData.SHAPES[u.shape].get("holds_ranks", false)


## Owner note 66: the whole regiment fights. The foe man `u` comes up to when none is near his slot and his band is in a melee: the
## nearest of the band it is sent at, else of any, within MELEE_JOIN_R of where he stands; null when none.
func _join_target(u: SimUnit, b: Dictionary) -> SimUnit:
	if b.melee < 0 or (_step_index - b.melee) * STEP > GameData.MELEE_JOIN_TIME:
		return null
	var t: SimUnit = _band_man(b.target, u.pos, GameData.MELEE_JOIN_R) if b.target >= 0 else null
	if t == null or t.routed:
		t = _nearest(u, u.pos, GameData.MELEE_JOIN_R)
	return t if t != null and not t.routed else null


## The nearest foe inside the min_reach of shooter `u` (hits_melee), whoever his band shoots at; null when none. He is too
## near to shoot at: the shooter fights him hand to hand (owner 2026-12-22).
func _close_foe(u: SimUnit) -> SimUnit:
	if u.min_reach <= 0.0:
		return null
	var t := _nearest(u, u.pos, u.min_reach + CELL * 0.5) # CELL is twice the largest radius
	return t if t != null and hits_melee(u, t) else null


## Melee at contact, Total War style (owner 2026-12-22): what `u`, a melee man in the ranks of a line or loose band,
## fights. A foe he can strike that is still within MELEE_ENGAGE_R of his slot keeps him; else the foe nearest him whose
## edge is within MELEE_ENGAGE_R (a giant's: GIANT_ENGAGE_R) of his slot (he leaves his slot for it, _update; a runner only within his reach + SLOT_SLACK
## of it, as in ranks), null when none (he walks back to it).
## Any rank: the men behind come up when the foe is near their slots, or as they step up into the gaps (Formations.step_up).
func _brawl_target(u: SimUnit, b: Dictionary) -> SimUnit:
	var r: float = GameData.CLASSES[u.cls].get("engage", GameData.MELEE_ENGAGE_R)
	var wide := maxf(r, GameData.GIANT_ENGAGE_R)
	var t := u.target
	if b.burst >= 0 and (b.target < 0 or b.burst == b.target): # a cavalry charge that has landed (owner 2026-12-23), or riders met on a move or standing (2026-12-24): no ranks, they fall on the whole foe regiment
		if t != null and not t.dead and not t.routed and band_key(t) == b.burst and _in_contact(u, t):
			return t
		var man := _band_man(b.burst, u.slot + b.over, GameData.CAV_BURST_R)
		if man != null and not man.routed:
			return man
	if t == null: # not fighting: is a foe near its block at all? Found once per band per step, not by every man (step cost)
		if b.near_at != _step_index:
			var sh: Dictionary = Formations.spacing_of(u.shape, u.key)
			var deep: float = ceilf(b.ranks.size() / float(b.width)) * sh.row
			b.near_at = _step_index
			b.near = _enemy_cell_within(u.side, b.anchor, b.width * sh.file * 0.5 + deep + wide + sqrt(_moved2) + 1.0)
		if not b.near:
			return null
	var keep := t != null and not t.dead and not t.routed and _in_contact(u, t) and u.slot.distance_to(t.pos) <= (wide if t.radius >= GameData.GIANT_R else r) + t.radius
	if b.target >= 0: # a band sent at a foe band fights its men first, not whoever crowds in (the flank charge lands)
		if keep and band_key(t) == b.target:
			return t
		var tb := _band_man(b.target, u.slot, wide)
		if tb != null and (tb.radius >= GameData.GIANT_R or u.slot.distance_to(tb.pos) <= r + tb.radius):
			return tb
	if keep:
		return t
	t = _nearest(u, u.pos, wide + CELL * 0.5 + u.pos.distance_to(u.slot)) # CELL is twice the largest radius
	if t == null:
		return null
	var lim := _reach[u.id] + GameData.SLOT_SLACK if t.routed else (wide if t.radius >= GameData.GIANT_R else r) # a runner only as he passes in reach (the chase is the band's)
	return t if u.slot.distance_to(t.pos) <= lim + t.radius else null


## True when `u`, a melee man in ranks, can strike `t` from where he stands (reach + SLOT_SLACK): he stands there and
## fights instead of walking on to his slot, so a block meets a block man by man and stops there (design 5.1 Contact).
## A runner is not met: the chase goes on.
func _in_contact(u: SimUnit, t: SimUnit) -> bool:
	return not u.ranged and not t.routed and u.pos.distance_to(t.pos) <= _reach[u.id] + t.radius + GameData.SLOT_SLACK


## A charging band's goal from the foe man it marked (_aim): `a` (its anchor, or its centre out of ranks) moved along its
## goal_facing until it stands CONTACT_GAP (a shooting band: STOP_AT x its troop's reach) short of him (never back), and
## sideways only as far as keeps him in front of its front rank: bands side by side stay side by side, and a band at a corner
## of its target does not walk round it. A runner is chased, CONTACT_GAP beyond him. Every think cycle (_aim) and, in ranks,
## every step (_march), so two blocks that run at each other stop at contact, not a think's run past it.
func _close_in(band: Dictionary, a: Vector2, men: Array) -> void:
	var m := units[band.mark]
	if m.dead:
		return
	var reach: float = GameData.UNITS[band.key].reach
	var contact := GameData.CAV_CONTACT_GAP if GameData.UNITS[band.key].cls == "cav" else GameData.CONTACT_GAP
	var shoots := reach >= GameData.RANGED_REACH and _shoots(men) # a band out of arrows closes as melee (PLAY-07)
	var gap := reach * STOP_AT if shoots else contact
	if m.routed and not shoots:
		gap = -gap
	var f: Vector2 = band.goal_facing
	var across := f.orthogonal()
	var d := m.pos - a
	var lat := d.dot(across)
	var half: float = absf(band.offs[0].x) if not band.offs.is_empty() else 0.0 # half its front rank's width
	band.goal = a + f * maxf(d.dot(f) - gap, 0.0) + across * signf(lat) * maxf(absf(lat) - half, 0.0)


## True while one of `men` (unit ids) has a shot left (ammo -1 is no limit).
func _shoots(men: Array) -> bool:
	for id: int in men:
		if units[id].ammo != 0:
			return true
	return false


## The way to face band `key` (a band_key) for a band coming at it along `dir`: square to the side of its block it comes
## at (its front, a flank or its rear), so the two lines meet parallel and no corner walks into the other block; `dir`
## when the band stands in no ranks or charges itself (it turns as it goes: two charging bands squaring to each other
## would spin round each other; facing each other along `dir` they meet parallel anyway). `cur` (its goal_facing) is kept
## while it is a face nearly as good, so a band at a corner does not swing between two faces.
func _square_to(key: int, dir: Vector2, cur: Vector2) -> Vector2:
	@warning_ignore("integer_division")
	var tb: Dictionary = sides[key / BAND_KEY].bands[key % BAND_KEY]
	if tb.ranks.is_empty() or tb.order == Order.CHARGE:
		return dir
	var f: Vector2 = tb.facing
	var faces: Array[Vector2] = [-f, f, f.orthogonal(), -f.orthogonal()]
	var best := faces[0] # against the outward normal of the face we come at: the one of the four most along `dir`
	for m in faces:
		if m.dot(dir) > best.dot(dir):
			best = m
	for m in faces: # `cur`, the face it squares to already, holds unless another is clearly more along `dir`
		if m.is_equal_approx(cur) and m.dot(dir) > best.dot(dir) - FACE_KEEP:
			return m
	return best


## The living man of band `key` (a band_key; filed by _aim) nearest `from` with his edge within `r` of it; null if none.
func _band_man(key: int, from: Vector2, r: float) -> SimUnit:
	var best: SimUnit = null
	var bd := (r + CELL * 0.5) * (r + CELL * 0.5) # squared; CELL is twice the largest radius
	for id: int in _band_men.get(key, []):
		var d := from.distance_squared_to(_pos[id]) # the distance first: most men are far (step cost)
		if d >= bd:
			continue
		var o := units[id]
		if not o.dead and d <= (r + o.radius) * (r + o.radius):
			bd = d
			best = o
	return best


## Phase E Task 8: the shooting engines (engine and ranged: the Mangonel) among `ids` of `side` take `structure` (a tower, a
## wall section or the gate of the defender) as their mark until it falls; `_engine_mark` honours it first. False (nothing
## changes) when `structure` is null, dead, not a structure (`GameData.UNITS[structure.key].structure` not true), of `side`,
## or no unit of `ids` is an own living shooting engine.
func aim(side: int, ids: Array[int], structure: SimUnit) -> bool:
	var engines: Array[int] = []
	for id in _own_ids(side, ids):
		var u: SimUnit = units[id]
		if u.engine and u.ranged:
			engines.append(id)
	if engines.is_empty() or structure == null or structure.dead:
		return false
	if structure.side == side or not GameData.UNITS[structure.key].get("structure", false):
		return false
	for id in engines:
		_aimed[id] = structure
	return true


## A shooting engine's mark (phase 7 Ruling 13, Task 14b): the foe's standing tower nearest `u`; else, while no breach is
## open, the standing wall section nearest it (kept once marked: its stand beside it is up to 6 m off the line of fire, as
## far as half a section, so a fresh "nearest" every think walked engines along the wall); else the standing gate; else
## the nearest standing section; else none. (Phase E lets the person pick the mark: `aim`.)
func _engine_mark(u: SimUnit) -> SimUnit:
	if u.side == defender:
		return null
	var picked: SimUnit = _aimed.get(u.id)
	if picked != null:
		if not picked.dead:
			return picked
		_aimed.erase(u.id)
	var best := _nearest_standing(towers, u.pos)
	if best == null and breaches.is_empty():
		var kept := u.target
		best = kept if kept != null and not kept.dead and kept.key == "section" else _nearest_standing(sections, u.pos)
	if best == null:
		best = _nearest_standing(gates, u.pos)
	if best == null:
		best = _nearest_standing(sections, u.pos)
	return best


## The living unit of `list` nearest `p` (the first of equals), or null.
func _nearest_standing(list: Array[SimUnit], p: Vector2) -> SimUnit:
	var best: SimUnit = null
	for t in list:
		if not t.dead and (best == null or p.distance_squared_to(t.pos) < p.distance_squared_to(best.pos)):
			best = t
	return best


## True when `u` is in no band or its band charges (and it waits in no ladder column).
func _charging(u: SimUnit) -> bool:
	return u.band == -1 or (u.column < 0 and sides[u.side].bands[u.band].order == Order.CHARGE)


## A healer or support mage under Charge (phase 7 Ruling 10) follows the fight but never charges: it walks to half its
## reach of the own troop nearest its nearest foe (`u.target`, kept for its dagger) and stands there.
func _follow_fight(u: SimUnit) -> void:
	var a := _nearest_foe(u.target, u.target.pos) # ponytail: the foe's nearest foe; with three or more sides it may be a third side's troop
	if a == null:
		return
	var r := _reach[u.id] * 0.5
	u.mode = Mode.FORMATION # walks to its slot as a ranged unit holding does
	u.slot = u.pos if u.pos.distance_to(a.pos) <= r else a.pos + a.pos.direction_to(u.pos) * r

# ---------- spells ----------


## Casts `u`'s spell (GameData.SPELLS, phase 7 Ruling 10) if it has a target now: at once, as an arrow lands, then it
## waits its attack_time (times its effects, as a shot). With no target, or a blast that would hit as many own troops
## as foes, it looks again after GameData.SPELL_WAIT. Targets are chosen and hit in id order. Each cast adds `spell`
## events {kind, spell, at, radius, side, caster, target, amount (damage done to foes or health given), harm (a blast's damage to own troops)}: one per mended troop,
## else one. False when it did not cast.
func _cast(u: SimUnit, spell := u.spell) -> bool:
	var sp: Dictionary = GameData.SPELLS[spell]
	_casting = spell
	var rch := _reach[u.id]
	var done := false
	match sp.kind:
		"heal":
			done = _cast_heal(u, sp, rch)
		"buff":
			done = _cast_buff(u, sp, rch)
		"area":
			done = _cast_area(u, sp, rch)
		"curse":
			done = _cast_curse(u, sp, rch)
		"summon":
			done = _cast_summon(u, sp)
	if not done and sp.has("otherwise"): # the Engineer: nothing to mend
		return _cast(u, sp.otherwise)
	u.cooldown = u.attack_time * u.fx_attack if done else GameData.SPELL_WAIT
	return done


## Living units whose edge is within `r` of `c`, in id order: `which` 1 own troops of `side`, -1 its foes, 0 everyone.
## Never a structure (the crowd grid holds none).
func _spell_ids(c: Vector2, r: float, side: int, which: int) -> Array[int]:
	var out: Array[int] = []
	for i in _ids_near(c, r + SPELL_EDGE):
		if (which == 0 or (_side[i] == side) == (which > 0)) and _pos[i].distance_to(c) <= r + _rad[i]:
			out.append(i)
	out.sort()
	return out


## Heal: the `targets` own troops in reach under `below` of their health (the Captain too; never an engine) with the
## lowest health share get the mage's power back each, never above full. A heal with `sacrifice` (ember_mend) takes that
## share of each heal from the nearest own `martyr` troop in reach other than the one healed (_sacrifice); with none, that
## troop gets nothing.
func _cast_heal(u: SimUnit, sp: Dictionary, rch: float) -> bool:
	var share: float = sp.get("sacrifice", 0.0)
	var hurt: Array[SimUnit] = []
	var martyrs: Array[SimUnit] = []
	for i in _spell_ids(u.pos, rch, u.side, 1):
		var t := units[i]
		if t.machine == sp.get("machines", false) and t.hp < t.max_hp * sp.below:
			hurt.append(t)
		if share > 0.0 and t.martyr:
			martyrs.append(t)
	if hurt.is_empty():
		return false
	hurt.sort_custom(
		func(a: SimUnit, b: SimUnit) -> bool:
			var sa := a.hp / a.max_hp
			var sb := b.hp / b.max_hp
			return sa < sb or (sa == sb and a.id < b.id)
	)
	if share > 0.0:
		martyrs.sort_custom(
			func(a: SimUnit, b: SimUnit) -> bool:
				var da := u.pos.distance_squared_to(a.pos)
				var db := u.pos.distance_squared_to(b.pos)
				return da < db or (da == db and a.id < b.id)
		)
	var done := false
	for t in hurt.slice(0, sp.targets):
		var gain := minf(u.dmg, t.max_hp - t.hp)
		if share > 0.0:
			gain = _sacrifice(t, martyrs, gain, share)
		if gain <= 0.0:
			continue
		t.hp += gain
		_spell_event(u, t, 0.0, gain)
		done = true
	return done


## The nearest of `martyrs` (sorted, nearest the mage first) that is not `t` and has health to give pays `share` of the
## heal `gain` of `t`, keeping SACRIFICE_KEEP: the heal shrinks to what it could pay. Returns the heal paid for (0: none).
func _sacrifice(t: SimUnit, martyrs: Array[SimUnit], gain: float, share: float) -> float:
	for d in martyrs:
		if d == t or d.dead or d.hp <= SACRIFICE_KEEP:
			continue
		var cost := minf(gain * share, d.hp - SACRIFICE_KEEP)
		d.hp -= cost
		return cost / share
	return 0.0


## Buff: the own troop in reach nearest the mage's nearest foe, and every own troop within `radius` of it, get `effect`.
func _cast_buff(u: SimUnit, sp: Dictionary, rch: float) -> bool:
	var f := _nearest_foe(u, u.pos)
	if f == null:
		return false
	var best: SimUnit = null
	var bd := INF
	var guns: bool = sp.get("guns", false) # the Powder Master works for guns only
	for i in _spell_ids(u.pos, rch, u.side, 1):
		var d := _pos[i].distance_squared_to(f.pos)
		if d < bd and (not guns or units[i].powder):
			bd = d
			best = units[i]
	if best == null:
		return false
	for i in _spell_ids(best.pos, sp.radius, u.side, 1):
		if not guns or units[i].powder:
			apply_effect(units[i], sp.effect, guns)
	_spell_event(u, best, sp.radius, 0.0)
	return true


## Area: the blast lands `radius` beyond the nearest foe in reach, seen from the mage (that foe on its near edge, the rest
## in the foe's ranks behind it: centred on the foe itself a blast in a melee would mostly find own men, measured in Task 4).
## Everyone within `radius` of that point on the foe's level (ground, wall-top or ladder) takes the power (own troops x
## `friendly`), each foe hit loses `morale`; skipped while own troops there are as many as foes.
func _cast_area(u: SimUnit, sp: Dictionary, rch: float) -> bool:
	var f := _nearest_foe(u, u.pos, rch + CELL)
	if f == null or u.pos.distance_to(f.pos) > rch + f.radius or not can_shoot(u, f): # never through a standing wall
		return false
	if sides[u.side].ai_level.get("clump", false) and sides[u.side].controller == "ai":
		f = _clump_foe(u, f, sp, rch)
	var c: Vector2 = f.pos + u.pos.direction_to(f.pos) * sp.radius
	var ids: Array[int] = []
	var own := 0
	for i in _spell_ids(c, sp.radius, u.side, 0):
		if _wall[i] == _wall[f.id]:
			ids.append(i)
			own += 1 if _side[i] == u.side else 0
	if own * 2 >= ids.size():
		return false
	var done := 0.0
	var harm := 0.0
	var shaken := { } # band keys already shaken by this blast
	for i in ids:
		var t := units[i]
		var foe := t.side != u.side
		var d := Combat.spell_damage(u, t, u.dmg * (1.0 if foe else sp.friendly))
		if foe:
			done += d
		else:
			harm += d
		t.hp -= d
		if t.hp <= 0.0:
			_die(t)
		elif foe and morale_on and sp.morale > 0.0 and not shaken.has(band_key(t)): # each band hit once (phase E Task 5)
			shaken[band_key(t)] = true
			_shake(t, sp.morale)
	_spell_event(u, f, sp.radius, done, harm, c)
	return true


## Phase 8 Part 5 Task 3 (AI_LEVELS.clump): of the foes in reach and in the line of fire, the one whose blast point (as in
## _cast_area) covers the most foes and the fewest own troops, else `f`, the nearest. A tie keeps the nearer.
func _clump_foe(u: SimUnit, f: SimUnit, sp: Dictionary, rch: float) -> SimUnit:
	var best := f
	var best_score := -INF
	for i in _ids_near(u.pos, rch + CELL):
		var t := units[i]
		if t.side == u.side or u.pos.distance_to(t.pos) > rch + t.radius or not can_shoot(u, t):
			continue
		var c: Vector2 = t.pos + u.pos.direction_to(t.pos) * sp.radius
		var score := 0.0
		for j in _spell_ids(c, sp.radius, u.side, 0):
			if _wall[j] == _wall[t.id]:
				score += 1.0 if _side[j] != u.side else -2.0
		if score > best_score or (score == best_score and u.pos.distance_to(t.pos) < u.pos.distance_to(best.pos)):
			best = t
			best_score = score
	return best


## Curse: the foe in reach not yet under `effect` (all are: the best of them again) with the most health, the Captain
## first, the nearest of equals, takes the power and then the effect. With `pick` "shooter" (blind): the nearest foe shooter
## or mage not yet under it, else the nearest foe.
func _cast_curse(u: SimUnit, sp: Dictionary, rch: float) -> bool:
	var shooters: bool = sp.get("pick", "") == "shooter"
	var best: SimUnit = null
	for i in _spell_ids(u.pos, rch, u.side, -1):
		var t := units[i]
		if can_shoot(u, t) and (best == null or _cursed_before(t, best, sp.effect, u.pos, shooters)): # never through a standing wall
			best = t
	if best == null:
		return false
	var d := Combat.spell_damage(u, best, u.dmg)
	best.hp -= d
	_spell_event(u, best, 0.0, d)
	if best.hp <= 0.0:
		_die(best)
	else:
		apply_effect(best, sp.effect)
	return true


## Whether a curse from `from` takes `a` before `b`: not yet cursed, then the Captain, then more max health, then nearer.
## `shooters`: not yet cursed, then a shooter or mage (not the Captain), then nearer.
static func _cursed_before(a: SimUnit, b: SimUnit, effect: String, from: Vector2, shooters := false) -> bool:
	if a.fx.has(effect) != b.fx.has(effect):
		return not a.fx.has(effect)
	if shooters:
		var sa := a.ranged and a.cls != "hero"
		if sa != (b.ranged and b.cls != "hero"):
			return sa
	elif (a.cls == "hero") != (b.cls == "hero"):
		return a.cls == "hero"
	elif a.max_hp != b.max_hp:
		return a.max_hp > b.max_hp
	var da := from.distance_squared_to(a.pos)
	var db := from.distance_squared_to(b.pos)
	return da < db or (da == db and a.id < b.id)


## Summon (phase 7 Ruling 1b): with a foe within `near` and fewer than `max_alive` of its own called troops alive (and a
## use left), `count` of `unit` (at most up to max_alive) are called side by side SUMMON_GAP apart, `radius` x 2/3 in front
## of the caster towards the foe. They arrive at the start of the next step (_spawn_summons), on its side, in the class
## band as any new troop. The event's amount is how many were called; its ring is drawn where they arrive.
func _cast_summon(u: SimUnit, sp: Dictionary) -> bool:
	var cap: int = sp.max_alive + int(sides[u.side].bonus.get("summon_max", 0)) # the Veil Mother's +1 (phase 8 Part 4 Task 2)
	if u.casts_left == 0 or u.called >= cap:
		return false
	var f := _nearest_foe(u, u.pos, sp.near + CELL)
	if f == null or u.pos.distance_to(f.pos) > sp.near + f.radius:
		return false
	var n := mini(sp.count, cap - u.called)
	var ahead := u.pos.direction_to(f.pos)
	var at: Vector2 = u.pos + ahead * sp.radius * 2.0 / 3.0
	if _wall[u.id] == 1 and inner.has_area(): # a caster on the wall-top calls them into the town, never outside the wall
		at = at.clamp(inner.position + Vector2(CELL, CELL), inner.end - Vector2(CELL, CELL))
	for i in n:
		_summons.append({ key = sp.unit, side = u.side, pos = at + ahead.orthogonal() * (i - (n - 1) * 0.5) * SUMMON_GAP, by = u.id, cast = _casts })
	_casts += 1
	u.called += n
	if u.casts_left > 0:
		u.casts_left -= 1
	_spell_event(u, u, sp.radius, n, 0.0, at)
	return true


## The troops called in the last step take the field, in the order they were called (casters in id order). The troops
## one regiment of casters calls are one band (a regiment of the summoned, phase E Ruling 2; a caster in no band calls his
## own), charging: they join its band while one of that band stands and it is steady, else a new one (phase E Task 11: a band
## per cast gave every fiend its own regiment, and more regiments win; playtest round 2: a band per caster gave a card for each).
func _spawn_summons() -> void:
	var cast := -1
	var b := -1
	for c in _summons:
		if c.cast != cast:
			cast = c.cast
			var caller := _caller(c.by)
			b = _summon_band.get(caller, -1)
			if b < 0 or not _band_stands(c.side, b) or sides[c.side].bands[b].state != Morale.STEADY:
				var f: Vector2 = units[c.by].facing if c.by >= 0 else sides[c.side].facing
				b = _new_band(c.side, c.key, -1, Order.CHARGE, c.pos, f, Formations.rank_width(1))
				_summon_band[caller] = b
		spawn(c.key, c.side, c.pos, b).summoner = c.by
	_summons.clear()


## Whose called troops stand together: the band_key of unit `id`'s band; -1 - id for a unit in none.
func _caller(id: int) -> int:
	return band_key(units[id]) if id >= 0 and units[id].band >= 0 else -1 - id


# ---------- fear and the raised (phase 8 Part 2) ----------


## The key a raiser's risen men are gathered by (GameData.UNITS `raise`): its band (side x BAND_KEY + band), or its own id
## for a hero (no band).
func _raiser_key(u: SimUnit) -> int:
	return u.side * BAND_KEY + u.band if u.band >= 0 else -1 - u.id


## Every band with `fear` takes that much morale a second from each living foe band with a man within FEAR_RADIUS of one
## of its men; undead troops, called troops and engines feel none (GameData.fear_immune). Runs on the bands' morale step
## (step), after _morale_bands, so a band that breaks here breaks at once (_set_morale). A band's aura counts once a foe
## band, however many of its men stand near. Cheap: a broad band-centre pass, then the exact man-to-man check only for
## the pairs that pass (a 3000-unit battle runs this every six steps, tests/test_sim_core.gd).
func _fear_step() -> void:
	if not _has_fear:
		return
	var dt := THINK_EVERY * STEP
	var r: float = GameData.FEAR_RADIUS
	var bands := { } # band key (side x BAND_KEY + band) -> {side, band, key, men, c, rad, fear}
	for u in units:
		if u.dead or u.band < 0:
			continue
		var k := u.side * BAND_KEY + u.band
		if not bands.has(k):
			bands[k] = {
				side = u.side,
				band = u.band,
				key = u.key,
				men = [] as Array[Vector2],
				sum = Vector2.ZERO,
				n = 0,
				fear = float(GameData.UNITS[u.key].get("fear", 0.0)),
			}
		var d: Dictionary = bands[k]
		d.sum += u.pos
		d.n += 1
		d.men.append(u.pos)
	for k: int in bands:
		var d: Dictionary = bands[k]
		d.c = d.sum / d.n
		var rad := 0.0
		for p: Vector2 in d.men:
			rad = maxf(rad, p.distance_to(d.c))
		d.rad = rad
	var drains := { } # target band key -> fear to take this step
	for sk: int in bands: # band auras
		var sd: Dictionary = bands[sk]
		if sd.fear > 0.0:
			_fear_spread(bands, drains, sk, sd.side, sd.c, sd.rad, sd.men, sd.fear, r)
	for s in sides: # a hero's aura (a hero is in no band)
		var h := s.hero
		if h == null or h.dead:
			continue
		var f: float = GameData.UNITS[h.key].get("fear", 0.0)
		if f > 0.0:
			_fear_spread(bands, drains, -1 - h.id, s.index, h.pos, 0.0, [h.pos], f, r)
	for tk: int in drains:
		var side := tk / BAND_KEY
		var b := tk % BAND_KEY
		_shake_band(side, b, drains[tk] * dt) # x MORALE.loss_scale x morale_keep like every other loss; nothing for a band that runs


## One source's aura (its side, centre, radius, men and fear) over every foe band: a band-centre broad pass, then the
## exact man-to-man check (FEAR_RADIUS); the drain lands once a foe band whatever the number of men near.
func _fear_spread(
	bands: Dictionary,
	drains: Dictionary,
	sk: int,
	side: int,
	c: Vector2,
	rad: float,
	men: Array,
	fear: float,
	r: float,
) -> void:
	for tk: int in bands:
		if tk == sk:
			continue
		var td: Dictionary = bands[tk]
		if td.side == side:
			continue
		if c.distance_to(td.c) > r + rad + td.rad:
			continue
		var bd: Dictionary = sides[td.side].bands[td.band]
		if bd.max_morale <= 0.0 or bd.state == Morale.ROUTING or bd.state == Morale.SHATTERED:
			continue
		if GameData.fear_immune(GameData.UNITS[td.key]):
			continue
		if _men_within(men, td.men, r):
			drains[tk] = drains.get(tk, 0.0) + fear


## True when a man of `a` stands within `r` of a man of `b`.
func _men_within(a: Array, b: Array, r: float) -> bool:
	var r2 := r * r
	for pa: Vector2 in a:
		for pb: Vector2 in b:
			if pa.distance_squared_to(pb) <= r2:
				return true
	return false


## A man `t` died (BattleSim._die): if a living raiser of either side has him within its `raise.radius` and has men left
## under its `raise.max`, he rises after RAISE_DELAY as its side's `raise_key`, with RAISE_CHANCE, through the sim's rng.
func _raise_fallen(t: SimUnit) -> void:
	var pick := _raiser_at(t.pos)
	if pick.is_empty():
		return
	var side: int = pick.side
	var key: String = sides[side].raise_key
	if key == "":
		return
	if rng.randf() >= GameData.RAISE_CHANCE:
		return
	_raised_count[pick.key] = int(_raised_count.get(pick.key, 0)) + 1
	_raises.append({ key = key, side = side, rk = pick.key, pos = t.pos, at = time + GameData.RAISE_DELAY })


## The living raiser (GameData.UNITS `raise`) with room under its `max` nearest `at`, or { } for none. A hero has no band:
## its risen men are gathered by its own id (_raiser_key).
func _raiser_at(at: Vector2) -> Dictionary:
	var best := { }
	var best_d := INF
	for id in _raiser_ids:
		var u: SimUnit = units[id]
		if u.dead:
			continue
		var r: Dictionary = GameData.UNITS.get(u.key, { }).get("raise", { })
		if r.is_empty():
			continue
		var radius := float(r.get("radius", 0.0))
		if radius <= 0.0:
			continue
		var d := u.pos.distance_squared_to(at)
		if d > radius * radius:
			continue
		var k := _raiser_key(u)
		if int(_raised_count.get(k, 0)) >= int(r.get("max", 0)):
			continue
		if d < best_d or (d == best_d and int(best.get("id", 1 << 30)) > u.id):
			best_d = d
			best = { side = u.side, key = k, id = u.id }
	return best


## The men whose RAISE_DELAY is up take the field, in the order they were raised; the rest wait.
func _spawn_raises() -> void:
	var wait: Array[Dictionary] = []
	for r in _raises:
		if time + STEP * 0.5 >= r.at:
			_spawn_raised(r)
		else:
			wait.append(r)
	_raises = wait


## A risen man joins its raiser's band while that band stands and is steady, else a new one (as _spawn_summons). Emits a
## `raise` event at the spot for the view.
func _spawn_raised(r: Dictionary) -> void:
	var side: int = r.side
	var b: int = _raise_band.get(r.rk, -1)
	var hero: SimUnit = sides[side].hero
	var order := Order.FOLLOW if hero != null and not hero.dead else Order.CHARGE # BUG-27: with no hero to follow they fight
	if b < 0 or not _band_stands(side, b) or sides[side].bands[b].state != Morale.STEADY or (order == Order.CHARGE and sides[side].bands[b].order != Order.CHARGE):
		b = _new_band(side, r.key, -1, order, r.pos, sides[side].facing, Formations.rank_width(1))
		_raise_band[r.rk] = b
	var u := spawn(r.key, side, r.pos, b)
	u.raised = true
	events.append({ kind = "raise", id = u.id, at = r.pos })


## True while a man of band `b` of `side` lives and does not run.
func _band_stands(side: int, b: int) -> bool:
	for u in units:
		if u.side == side and u.band == b and not u.dead and not u.routed:
			return true
	return false


## A summoned troop is gone (died or vanished): its caster may call another.
func _unsummoned(t: SimUnit) -> void:
	_summoned_alive -= 1
	if t.summoner >= 0:
		units[t.summoner].called -= 1


## Summoned troops of a side with nothing else fighting (only they and engines left, no waves to come) vanish: dead, no
## death shock, never a loss (result). Looks from the first unit and stops once every side is seen fighting.
func _vanish_summons() -> void:
	var out := { }
	for s in sides:
		out[s.index] = true
	for w in _waves:
		if not w.keys.is_empty():
			out.erase(w.side)
	for u in units:
		if out.has(u.side) and not u.dead and not u.structure and not u.routed and not u.engine and not u.summoned:
			out.erase(u.side)
			if out.is_empty():
				return
	for u in units:
		if u.summoned and not u.dead and out.has(u.side):
			u.dead = true
			_dead[u.id] = 1
			events.append({ kind = "death", id = u.id })
			_unsummoned(u)


## `at`: where the ring is drawn (INF: on the target).
func _spell_event(u: SimUnit, t: SimUnit, radius: float, amount: float, harm := 0.0, at := Vector2.INF) -> void:
	events.append(
		{
			kind = "spell",
			spell = _casting,
			at = t.pos if at == Vector2.INF else at,
			radius = radius,
			side = u.side,
			caster = u.id,
			target = t.id,
			amount = amount,
			harm = harm,
		}
	)


## Push away from the overlapping units of `u`'s side on the same level (the ground, a wall-top or a ladder). Also
## counts the foes and friends (not itself) in the 3x3 cells round it into _near_foes / _near_friends.
func _crowd_push(u: SimUnit) -> Vector2:
	if u.engine:
		return _engine_push(u)
	var push := Vector2.ZERO
	var c := _cell(u.pos, CELL)
	var id := u.id
	var side := u.side
	var pos := u.pos
	var rad := u.radius
	var elbow := _elbow[u.id]
	var level := _wall[id]
	var walled := _walled # locals: the loop below is hot
	var foes := 0
	var friends := 0
	var ranked := u.rank >= 0
	var out := Vector2.ZERO
	for x in range(maxi(c.x - 1, 0), mini(c.x + 2, _gw)):
		for y in range(maxi(c.y - 1, 0), mini(c.y + 2, _gh)):
			var i := _ghead[y * _gw + x]
			while i != -1:
				var o := i
				i = _gnext[i]
				if o == id or _dead[o] or (walled and _wall[o] != level):
					continue
				if _side[o] != side:
					foes += 1
					if ranked: # a man in ranks collides with foes (phase E Ruling 5): blocks stop each other
						var e := pos - _pos[o]
						var em := rad + _rad[o] + FOE_MARGIN
						if e.length_squared() < em * em and e != Vector2.ZERO:
							out += e.normalized()
							if e.length_squared() < (em - FOE_MARGIN) * (em - FOE_MARGIN):
								push += e.normalized() # overlapping a foe: pushed off him like off a friend
					continue
				friends += 1
				var d := pos - _pos[o]
				var m := elbow + _elbow[o]
				if d.length_squared() < m * m:
					push += (d.normalized()
						if d != Vector2.ZERO
						else Vector2.RIGHT.rotated(rng.randf() * TAU))
	_near_foes = foes
	_near_friends = friends
	_fpush[id] = out.normalized()
	return push


## _crowd_push for an engine: own troops smaller than it make way for it (they are pushed off it); it rolls on. A copy of
## the loop of _crowd_push with that one extra test, so the hot loop of every other unit does not carry it.
func _engine_push(u: SimUnit) -> Vector2:
	var push := Vector2.ZERO
	var c := _cell(u.pos, CELL)
	var id := u.id
	var side := u.side
	var pos := u.pos
	var rad := u.radius
	var level := _wall[id]
	var walled := _walled # locals: the loop below is hot
	var foes := 0
	var friends := 0
	for x in range(maxi(c.x - 1, 0), mini(c.x + 2, _gw)):
		for y in range(maxi(c.y - 1, 0), mini(c.y + 2, _gh)):
			var i := _ghead[y * _gw + x]
			while i != -1:
				var o := i
				i = _gnext[i]
				if o == id or _dead[o] or (walled and _wall[o] != level):
					continue
				if _side[o] != side:
					foes += 1
					continue
				friends += 1
				var d := pos - _pos[o]
				var m := rad + _rad[o]
				if d.length_squared() < m * m and _rad[o] >= rad:
					push += (d.normalized()
						if d != Vector2.ZERO
						else Vector2.RIGHT.rotated(rng.randf() * TAU))
	_near_foes = foes
	_near_friends = friends
	return push


## Where the unit steers instead of straight at its slot or target (as _update picks them) when blocked ground is in
## the way; INF = straight there. With no path at all it also goes straight and slides along the wall, and _cut_off
## says so when the way to its target (not its slot) was what had none.
func _way(u: SimUnit) -> Vector2:
	_cut_off = false
	var t := u.target
	var dest: Vector2
	if u.mode == Mode.FORMATION and (t == null or u.ranged):
		dest = u.slot
	elif t != null and u.mode != Mode.HERO:
		dest = t.pos
	else:
		return Vector2.INF
	var w := nav_for(u.side).waypoint(u.pos, dest)
	_cut_off = w == Vector2.INF and t != null and dest == t.pos
	return Vector2.INF if w == dest else w


## Nearest living enemy to `from`; cavalry counts ranged units as closer; a melee unit never picks a unit on a wall
## (it searches the target grid's layer without them). Gives exactly what the first version gave, a scan of every
## occupied enemy cell in the order the cells filled: the nearest of them (ties: earliest) first, then each other cell
## whose closest edge, times the cavalry factor, could still beat the best found. Here rings of cells around `from`,
## cut to each side's occupied box, find those cells without visiting the rest. A cell's order key is
## side * units.size() + its lowest unit id, which is the order the old per-side Dictionaries filled in.
## A caller that only keeps an answer within `lim` metres of `from` passes it, and gets null when nobody is that close.
## ponytail: a unit far from the enemy still scans whole 8 m front cells (~150 units, ~10 us at 3000 units), and every
## unit does this every 0.2 s: about 6 ms of a 3000-unit step. Cells are stale by up to sqrt(_moved2) and the old
## search's answer depends on that, so smaller cells or a quicker search change results; a rule change is the way down
## (far units re-think less often, or search at a fixed 2 m grid), not a faster copy of this one.
func _nearest(u: SimUnit, from: Vector2, lim := INF) -> SimUnit:
	var melee := _walled and not u.ranged and not _top_only # a wall-top melee search needs everyone (layer 0)
	_layer = _hl if melee else 0
	_nlayer = _nl if melee else 0
	# a unit is at most sqrt(_moved2) from the cell it was filed in, plus float rounding
	if lim < INF and not _enemy_cell_within(u.side, from, lim + sqrt(_moved2) + 0.01):
		return null
	var p := (from - arena.position) / TARGET_CELL - Vector2(0.5, 0.5) # in cells, relative to cell centres
	var f := CAV_PREFERS_RANGED if u.cls == "cav" and not _plain else 1.0
	var cx := floori(p.x + 0.5) # |cx - p.x| <= 0.5, so a cell k rings out has dx or dy >= k - 1
	var cy := floori(p.y + 0.5)
	var n := units.size()
	var area := _tw * _th
	var lb := TARGET_CELL * TARGET_CELL * 0.999 # (k - 1)^2 times this is below every distance k rings out
	_found.clear() # side * area + cell of every occupied cell visited
	_found_d.clear() # and its distance (squared metres, before f)
	_ring_at.resize(sides.size())
	var first := -1 # index into _found
	var fd := INF
	var fkey := 0
	for s in sides.size():
		if s == u.side or _tbox[s * 4] > _tbox[s * 4 + 2]:
			continue
		var base := s * area
		var k := _ring_first(s, cx, cy)
		var last := _ring_last(s, cx, cy)
		while k <= last and not (k >= 2 and (k - 1) * (k - 1) * lb > fd):
			for c in _ring(s, cx, cy, k):
				var dx := maxf(absf(c % _tw - p.x) - 0.5, 0.0)
				var dy := maxf(absf(c / _tw - p.y) - 0.5, 0.0)
				var d := (dx * dx + dy * dy) * (TARGET_CELL * TARGET_CELL)
				var key := s * n + _thead[_layer + base + c]
				if d < fd or (d == fd and key < fkey):
					fd = d
					fkey = key
					first = _found.size()
				_found.append(base + c)
				_found_d.append(d)
			k += 1
		_ring_at[s] = k
	_best = -1
	_best_d = INF
	if first == -1:
		return null
	var cav := u.cls == "cav" and not _plain
	_scan(cav, from, _thead[_layer + _found[first]])
	for s in sides.size(): # the rings the first pass stopped short of that could still hold a nearer unit
		if s == u.side or _tbox[s * 4] > _tbox[s * 4 + 2]:
			continue
		var base := s * area
		var k := _ring_at[s]
		var last := _ring_last(s, cx, cy)
		while k <= last and not (k >= 2 and (k - 1) * (k - 1) * lb * f >= _best_d):
			for c in _ring(s, cx, cy, k):
				var dx := maxf(absf(c % _tw - p.x) - 0.5, 0.0)
				var dy := maxf(absf(c / _tw - p.y) - 0.5, 0.0)
				_found.append(base + c)
				_found_d.append((dx * dx + dy * dy) * (TARGET_CELL * TARGET_CELL))
			k += 1
	_cand.clear()
	for j in _found.size():
		_f32[0] = _found_d[j] * f # the old search stored this as a 32-bit float
		if j != first and _f32[0] < _best_d:
			var bc := _found[j]
			_cand.append(((bc / area * n + _thead[_layer + bc]) << 24) | j)
	if _cand.size() > 1:
		_cand.sort() # the old search's cell order
	for key in _cand:
		var j := key & 0xFFFFFF
		_f32[0] = _found_d[j] * f
		if _f32[0] < _best_d:
			_scan(cav, from, _thead[_layer + _found[j]])
	return units[_best] if _best != -1 else null


## The nearest foe by plain distance, for morale (calm, running away, rallying): _nearest without cavalry's preference for
## ranged units, so a rider's answer is as near as a spearman's.
func _nearest_foe(u: SimUnit, from: Vector2, lim := INF) -> SimUnit:
	_plain = true
	var t := _nearest(u, from, lim)
	_plain = false
	return t


## True if a target cell of some side other than `side` comes within `r` metres of `from`.
func _enemy_cell_within(side: int, from: Vector2, r: float) -> bool:
	var q := (from - arena.position) / TARGET_CELL
	var cx := floori(q.x)
	var cy := floori(q.y)
	for s in sides.size():
		if s == side or _tbox[s * 4] > _tbox[s * 4 + 2]:
			continue
		for k in range(_ring_first(s, cx, cy), _ring_last(s, cx, cy) + 1):
			if (k - 1) * TARGET_CELL > r:
				break
			for c in _ring(s, cx, cy, k):
				var lo := arena.position + Vector2(c % _tw, c / _tw) * TARGET_CELL
				var dx := maxf(maxf(lo.x - from.x, from.x - lo.x - TARGET_CELL), 0.0)
				var dy := maxf(maxf(lo.y - from.y, from.y - lo.y - TARGET_CELL), 0.0)
				if dx * dx + dy * dy <= r * r:
					return true
	return false


## The first and the last ring around (cx, cy) that touch side `s`'s occupied box.
func _ring_first(s: int, cx: int, cy: int) -> int:
	var b := s * 4
	return maxi(
		maxi(maxi(_tbox[b] - cx, cx - _tbox[b + 2]), maxi(_tbox[b + 1] - cy, cy - _tbox[b + 3])),
		0,
	)


func _ring_last(s: int, cx: int, cy: int) -> int:
	var b := s * 4
	return maxi(maxi(cx - _tbox[b], _tbox[b + 2] - cx), maxi(cy - _tbox[b + 1], _tbox[b + 3] - cy))


## Occupied cells (in the current layer) of side `s` exactly `k` cells (Chebyshev) from (cx, cy), inside its occupied
## box.
func _ring(s: int, cx: int, cy: int, k: int) -> PackedInt32Array:
	var out := _ring_buf
	out.clear()
	var b := s * 4
	var x0 := _tbox[b]
	var y0 := _tbox[b + 1]
	var x1 := _tbox[b + 2]
	var y1 := _tbox[b + 3]
	var base := s * _tw * _th
	var xa := maxi(cx - k, x0)
	var xb := mini(cx + k, x1) + 1
	var y := cy - k
	if y >= y0 and y <= y1:
		for x in range(xa, xb):
			if _thead[_layer + base + y * _tw + x] != -1:
				out.append(y * _tw + x)
	if k == 0:
		return out
	y = cy + k
	if y >= y0 and y <= y1:
		for x in range(xa, xb):
			if _thead[_layer + base + y * _tw + x] != -1:
				out.append(y * _tw + x)
	var ya := maxi(cy - k + 1, y0)
	var yb := mini(cy + k - 1, y1) + 1
	var x := cx - k
	if x >= x0 and x <= x1:
		for yy in range(ya, yb):
			if _thead[_layer + base + yy * _tw + x] != -1:
				out.append(yy * _tw + x)
	x = cx + k
	if x >= x0 and x <= x1:
		for yy in range(ya, yb):
			if _thead[_layer + base + yy * _tw + x] != -1:
				out.append(yy * _tw + x)
	return out


## Scans one target cell's list (of the current layer), starting at unit id `i`, into _best / _best_d.
func _scan(cav: bool, from: Vector2, i: int) -> void:
	var top := _top_only
	while i != -1:
		var o := i
		i = _tnext[_nlayer + i]
		if _dead[o] or (top and not _wall[o]):
			continue
		var d := from.distance_squared_to(_pos[o])
		if cav and _is_rng[o]:
			d *= CAV_PREFERS_RANGED
		# OPT-04: the line test last, only for a foe that would be the new best
		if d < _best_d and (_shooter == null or can_shoot(_shooter, units[o])):
			_best_d = d
			_best = o


## Both grids from the living units' positions at the start of the step; units are walked backwards and pushed
## to the front of their cell's list, so every list ends up in units order. Also copies pos and dead.
func _build_grids() -> void:
	_thead.fill(-1)
	_ghead.fill(-1)
	_nl = units.size()
	_tnext.resize(_nl * 2)
	_gnext.resize(units.size())
	_moved2 = 0.0
	for s in sides.size():
		_tbox[s * 4] = _tw
		_tbox[s * 4 + 1] = _th
		_tbox[s * 4 + 2] = -1
		_tbox[s * 4 + 3] = -1
	var area := _tw * _th
	var ap := arena.position
	for i in range(units.size() - 1, -1, -1):
		var u := units[i]
		_dead[i] = 1 if u.dead or u.structure else 0 # a gate is in no grid
		if u.dead or u.structure:
			continue
		var p := u.pos
		_pos[i] = p
		var t := Vector2i(((p - ap) / TARGET_CELL).floor()) # as _cell(), inlined
		var b := u.side * 4
		_tbox[b] = mini(_tbox[b], t.x)
		_tbox[b + 1] = mini(_tbox[b + 1], t.y)
		_tbox[b + 2] = maxi(_tbox[b + 2], t.x)
		_tbox[b + 3] = maxi(_tbox[b + 3], t.y)
		var tc := u.side * area + t.y * _tw + t.x
		_tnext[i] = _thead[tc]
		_thead[tc] = i
		if _walled and not _wall[i]:
			_tnext[_nl + i] = _thead[_hl + tc]
			_thead[_hl + tc] = i
		var g := Vector2i(((p - ap) / CELL).floor())
		var gc := g.y * _gw + g.x
		_gnext[i] = _ghead[gc]
		_ghead[gc] = i


## Grid cell of `p` for a grid of `size` metres anchored at the arena's corner.
func _cell(p: Vector2, size: float) -> Vector2i:
	return Vector2i(((p - arena.position) / size).floor())

# ---------- spawning ----------


func _spawn_waves() -> void:
	for w in _waves:
		if w.keys.is_empty() or time + STEP * 0.5 < w.next_t:
			continue
		w.next_t += w.gap
		var c := _centre_of_others(w.side)
		var p := c + Vector2.RIGHT.rotated(w.angle + rng.randfn(0.0, WAVE_SPREAD)) * WAVE_DIST
		var r: Dictionary = w.keys.pop_back()
		_spawn_band(w.side, r, p, p.direction_to(c) if p != c else Vector2.RIGHT)


## A regiment `r` ({key, men, id}) of `side` as a new band with its front rank's middle at `p` facing `f`, in ranks, holding
## no order (FOLLOW); returns the band. Draws PLACE_JITTER random numbers per man.
func _spawn_band(side: int, r: Dictionary, p: Vector2, f: Vector2) -> int:
	var b := _new_band(side, r.key, r.id, Order.FOLLOW, p, f, Formations.rank_width(r.men))
	var band: Dictionary = sides[side].bands[b]
	var offs := Formations.offsets(r.men, band.width, Formations._spacing(band))
	for i in r.men:
		var jitter := Vector2(
			rng.randf_range(-PLACE_JITTER, PLACE_JITTER),
			rng.randf_range(-PLACE_JITTER, PLACE_JITTER),
		)
		spawn(r.key, side, p + f.orthogonal() * offs[i].x + f * offs[i].y + jitter, b)
	return b


## The regiments `side` still holds back, in the order they enter (a copy).
func waiting(side: int) -> Array[Dictionary]:
	return sides[side].waiting.duplicate()


## Before the first step: puts side `side`'s waiting regiments in the order `order` (a permutation of 0 to waiting - 1,
## indexes into waiting(side)); false, and nothing changes, once the battle has stepped or when `order` is no permutation.
## ponytail: waiting regiments only; swapping one with a regiment that already stands on the field would mean unspawning
## its men, so Task 8's deployment panel reorders BattleSetup regiments before the sim is built for that.
func set_waiting_order(side: int, order: Array[int]) -> bool:
	var w: Array[Dictionary] = sides[side].waiting
	var sorted := order.duplicate()
	sorted.sort()
	if _step_index > 0 or sorted.size() != w.size() or sorted != range(w.size()):
		return false
	var out: Array[Dictionary] = []
	for i in order:
		out.append(w[i])
	sides[side].waiting = out
	return true


## Where `side`'s regiments march in: the middle of the back edge of its deploy zone (the edge away from its facing,
## ENTRY_INSET in); a siege defender's inside the walls enters in the keep's yard, the town's middle without a keep. A point
## on blocked ground moves to the nearest free cell.
func entry_point(side: int) -> Vector2:
	var s := sides[side]
	var zone := deploy_zone(side)
	var p := zone.get_center()
	if kind == "siege" and side == defender and nav != null:
		p = keep.get("pos", zone.get_center())
	else:
		var back := -signf(s.facing.x) if s.facing.x != 0.0 else -1.0
		p.x = (zone.position.x if back < 0.0 else zone.end.x) - back * ENTRY_INSET
	if nav != null and nav_for(side).is_blocked(p):
		p = nav_for(side).nearest_free(p)
	return p


## Once a second: a side with a regiment waiting lets the next one in at its entry point when its men fit under the side's
## share of the cap with the men already on the field, and no foe stands within ENTRY_CLEAR of the point (a side with no man
## fighting enters anyway: routers and engines cannot hold it back, or a field battle with no time limit never ends). One regiment per side per second.
## PLAY-09: with no Captain to follow, a reinforcing band takes the side's most common order (a charging line is joined
## by its reinforcements; with none charging the band holds where it entered, as before).
func _inherit_order(s: SimSide, b: int) -> void:
	var charging := 0
	var holding := 0
	for o: int in s.bands:
		if o == b or s.bands[o].men.is_empty():
			continue
		match s.bands[o].order:
			Order.CHARGE:
				charging += 1
			Order.HOLD:
				holding += 1
	if charging > holding:
		var ids: Array[int] = []
		ids.assign(s.bands[b].men.map(func(u: SimUnit) -> int: return u.id))
		order_units(s.index, ids, Order.CHARGE)


func _reinforce() -> void:
	if _step_index % roundi(1.0 / STEP) != 0:
		return
	for s in sides:
		if s.waiting.is_empty():
			continue
		var r: Dictionary = s.waiting[0]
		var at := entry_point(s.index)
		var here := 0
		var foe := false
		for u in units:
			if u.dead or u.structure:
				continue
			if u.side == s.index:
				here += 1 if u.band >= 0 and not u.summoned else 0
			elif u.pos.distance_squared_to(at) < ENTRY_CLEAR * ENTRY_CLEAR:
				foe = true
		if fighting(s.index) > 0 and (here + r.men > s.cap or foe):
			continue
		s.waiting.pop_front()
		var b := _spawn_band(s.index, r, at, s.facing)
		if s.hero == null or s.hero.dead:
			_inherit_order(s, b)
		events.append({ kind = "reinforce", side = s.index, band = b })


## Centre of the living units of every side except `side`; the arena centre if there are none.
func _centre_of_others(side: int) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for u in units:
		if not u.dead and u.side != side:
			sum += u.pos
			n += 1
	return sum / n if n > 0 else arena.get_center()


## A side's regiments `regs` ({key, men, id}), each a band (phase E), laid out side by side round `at` facing the side's
## facing (Formations.lay_bands), each man on his slot in ranks; a siege defender's inside the walls (_place_inside).
func _place(side: int, regs: Array[Dictionary], at: Vector2) -> void:
	var s := sides[side]
	var bs: Array[int] = []
	var men := { }
	for r in regs:
		if r.men <= 0:
			continue
		var b := _new_band(side, r.key, r.id, Order.FOLLOW, at, s.facing, Formations.rank_width(r.men))
		bs.append(b)
		men[b] = r.men
	if bs.is_empty():
		return
	if kind == "siege" and side == defender and nav != null:
		_place_inside(side, bs, men, at)
		return
	Formations.lay_bands(self, s, bs, men, at, s.facing)
	for b in bs:
		var band: Dictionary = s.bands[b]
		band.anchor = band.goal
		var sh: Dictionary = Formations._spacing(band)
		var offs := Formations.offsets(men[b], band.width, sh)
		var across: Vector2 = s.facing.orthogonal()
		for i in men[b]:
			var jitter := Vector2(
				rng.randf_range(-PLACE_JITTER, PLACE_JITTER),
				rng.randf_range(-PLACE_JITTER, PLACE_JITTER),
			)
			spawn(band.key, side, band.anchor + across * offs[i].x + s.facing * offs[i].y + jitter, b)


## A siege defender's regiments (bands `bs`, `men` each) on free ground inside the walls: a grid of SPACING metres over
## `inner` (closer when the garrison is bigger than the room), the cells nearest `at` first, band by band; each band's
## anchor at the centre of its men. A garrison too big even for the closest grid shares cells (the crowd push spreads
## it). ponytail: fills in a blob round `at`, not rank by rank (the posts and orders form the ranks, _take_posts).
func _place_inside(side: int, bs: Array[int], men: Dictionary, at: Vector2) -> void:
	var n := 0
	for b in bs:
		n += men[b]
	var room := inner.grow(-PLACE_EDGE)
	var step := SPACING
	var cells: Array[Vector2] = []
	while true:
		cells.clear()
		var nx := floori(room.size.x / step) + 1
		var ny := floori(room.size.y / step) + 1
		for ix in nx:
			for iy in ny:
				var p := room.position + Vector2(ix, iy) * step
				if not nav.is_blocked(p): # nav, not nav_for: nobody starts in the gateway
					cells.append(p)
		if cells.size() >= n or step <= MIN_PLACE_SPACING:
			break
		step = maxf(step * sqrt(cells.size() / float(n)) * 0.98, MIN_PLACE_SPACING)
	cells.sort_custom(
		func(a: Vector2, b: Vector2) -> bool:
			var da := a.distance_squared_to(at)
			var db := b.distance_squared_to(at)
			return da < db or (da == db and (a.x < b.x or (a.x == b.x and a.y < b.y))),
	)
	if cells.is_empty(): # no free ground inside at all: round `at`, spawn moves it off the walls
		cells.append(at)
	var i := 0
	for b in bs:
		var band: Dictionary = sides[side].bands[b]
		var sum := Vector2.ZERO
		for j in men[b]:
			var jitter := Vector2(
				rng.randf_range(-PLACE_JITTER, PLACE_JITTER),
				rng.randf_range(-PLACE_JITTER, PLACE_JITTER),
			)
			sum += spawn(band.key, side, cells[i % cells.size()] + jitter, b).pos
			i += 1
		band.anchor = sum / men[b]
		band.goal = band.anchor
		band.point = band.anchor
