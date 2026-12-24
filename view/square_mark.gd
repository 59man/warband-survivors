class_name SquareMark
extends Node3D
## Shows where a town is taken (owner note 25): a ring on the ground exactly as wide as the main square that counts
## (BattleSim.keep), and a pole in its middle that rises over the walls with the holder's flag. While attackers alone
## stand in the ring it fills with their colour, the holder's flag sinks and theirs goes up; while both stand in it, it
## flashes. Looks only.

const POLE := 19.0 # metres, over the keep's 14 and a tower's 10
const FLAG := Vector2(5.0, 3.0) # metres
const LOW := 2.6 # metres, the flag's middle when it is down
const SPEED := 6.0 # metres a second the flag runs at most (back up when the clock stops)

var ring: ShaderMaterial
var flag: MeshInstance3D
var _cloth: ShaderMaterial
var _colour_of: Callable # side to its Color


func setup(sim: BattleSim, colour_of: Callable, ground: float) -> void:
	_colour_of = colour_of
	position = Vector3(sim.keep.pos.x, ground, sim.keep.pos.y)
	ring = ShaderMaterial.new()
	ring.shader = preload("res://view/square_ring.gdshader")
	var wide: float = sim.keep.r * 2.0 + 2.0
	ring.set_shader_parameter("size", wide)
	ring.set_shader_parameter("radius", sim.keep.r)
	var disc := PlaneMesh.new()
	disc.size = Vector2(wide, wide)
	_part("Ring", disc, ring, Vector3(0.0, 0.05, 0.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#4a3a2a")
	var pole := CylinderMesh.new()
	pole.height = POLE
	pole.top_radius = 0.11
	pole.bottom_radius = 0.2
	pole.radial_segments = 8
	_part("Pole", pole, wood, Vector3(0.0, POLE * 0.5, 0.0))
	var foot := CylinderMesh.new()
	foot.height = 0.5
	foot.top_radius = 0.7
	foot.bottom_radius = 0.9
	foot.radial_segments = 8
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("#77736a")
	_part("Foot", foot, stone, Vector3(0.0, 0.25, 0.0))
	_cloth = ShaderMaterial.new()
	_cloth.shader = preload("res://view/square_flag.gdshader")
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = FLAG
	cloth.subdivide_width = 12
	cloth.subdivide_depth = 3
	flag = _part("Flag", cloth, _cloth, Vector3(FLAG.x * 0.5 + 0.12, POLE - FLAG.y * 0.5 - 0.2, 0.0))
	refresh(sim, 0.0)


func refresh(sim: BattleSim, dt: float) -> void:
	var done := clampf(sim.keep_hold / GameData.KEEP_TAKE_TIME, 0.0, 1.0)
	var taker: Color = _colour_of.call(sim.keep_by if sim.keep_by >= 0 else sim.defender)
	var holder: Color = _colour_of.call(sim.defender)
	ring.set_shader_parameter("holder", holder)
	ring.set_shader_parameter("taker", taker)
	ring.set_shader_parameter("fill", done)
	ring.set_shader_parameter("contested", sim.keep_contested)
	_cloth.set_shader_parameter("colour", taker if done > 0.5 else holder)
	var top := POLE - FLAG.y * 0.5 - 0.2
	flag.position.y = move_toward(flag.position.y, lerpf(LOW, top, absf(done * 2.0 - 1.0)), SPEED * dt)


func _part(title: String, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = title
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	add_child(m)
	return m
