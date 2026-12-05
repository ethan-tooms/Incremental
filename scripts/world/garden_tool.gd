extends Node3D
## Your garden tools (Bucket 5c, D54): the seed bag and the watering can, picked on the hotbar
## (Game.tool). Hold left mouse to scatter seed (or spray water) on the ground where you look.
## A ring on the ground shows the circle you'll cover. Sowing and watering are two passes.

signal tool_failed(reason: String)

const REACH := 6.0  # metres from your eyes to the ground point you can work on
const FAIL_COOLDOWN := 3.0

var player: Node3D  # needs a `camera`
var aim := Vector3.ZERO
var has_aim := false
var active := false  # seed or water is coming out right now (the held tool animates)
var force_use := false  # the smoke test holds the button this way
var _budget := 0.0
var _fail_left := 0.0
var _ring: MeshInstance3D
var _ring_mat := StandardMaterial3D.new()
var _ring_mesh := TorusMesh.new()
var _spray: CPUParticles3D


func _ready() -> void:
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mesh.material = _ring_mat
	_ring_mesh.rings = 32
	_ring = MeshInstance3D.new()
	_ring.mesh = _ring_mesh
	_ring.scale = Vector3(1, 0.15, 1)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_spray = CPUParticles3D.new()
	_spray.emitting = false
	_spray.amount = 40
	_spray.lifetime = 0.5
	_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_spray.direction = Vector3.DOWN
	_spray.spread = 25.0
	_spray.initial_velocity_min = 1.0
	_spray.initial_velocity_max = 2.0
	var dot := SphereMesh.new()
	dot.radius = 0.03
	dot.height = 0.06
	dot.radial_segments = 4
	dot.rings = 2
	var dmat := StandardMaterial3D.new()
	dmat.vertex_color_use_as_albedo = true
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot.material = dmat
	_spray.mesh = dot
	add_child(_spray)
	_show_tool(Game.tool)
	Game.tool_changed.connect(_show_tool)


func _show_tool(tool: String) -> void:
	var col := Color(0.95, 0.8, 0.45) if tool == "seeds" else Color(0.45, 0.75, 1.0)
	_ring_mat.albedo_color = Color(col, 0.75)
	_spray.color = col


func _process(delta: float) -> void:
	_fail_left -= delta
	var g := Game.economy.garden
	_ring_mesh.outer_radius = g.brush_radius
	_ring_mesh.inner_radius = g.brush_radius - 0.06
	var tool := Game.tool
	_update_aim()
	if tool == "hands":
		has_aim = false
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var using := force_use or (captured and not Game.ui_open and Input.is_action_pressed("pick_up"))
	_ring.visible = has_aim and not Game.ui_open
	_ring.global_position = aim + Vector3(0, 0.05, 0)
	var working := using and has_aim
	_spray.emitting = working and _has_supply()
	active = _spray.emitting
	_spray.global_position = aim + Vector3(0, 0.9, 0)
	_spray.emission_sphere_radius = g.brush_radius * 0.6
	if not working:
		_budget = 0.0
		return
	if not _has_supply():
		if _fail_left <= 0.0:
			_fail_left = FAIL_COOLDOWN
			tool_failed.emit("Out of seed: buy a seed bag at the Potting Bench" if tool == "seeds"
				else "Your watering can is empty: fill it at the rain barrel")
		return
	_budget = minf(_budget + g.paint_rate() * delta, g.paint_rate() * 0.25 + 1.0)
	var n := floori(_budget)
	if n <= 0:
		return
	_budget -= n
	if Game.tool == "seeds":
		Game.economy.sow_at(aim, n)
	else:
		Game.economy.water_at(aim, n)


func _has_supply() -> bool:
	var g := Game.economy.garden
	return g.seeds > 0 if Game.tool == "seeds" else g.water > 0


## Where you're looking on the ground (y = 0), within REACH and on the garden grid.
func _update_aim() -> void:
	has_aim = false
	if not is_instance_valid(player):
		return
	var cam: Camera3D = player.camera
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	if dir.y > -0.05:
		return
	var t := -from.y / dir.y
	if t > REACH:
		return
	var hit := from + dir * t
	if Garden.cell_at(hit) < 0:
		return
	aim = Vector3(hit.x, 0, hit.z)
	has_aim = true
