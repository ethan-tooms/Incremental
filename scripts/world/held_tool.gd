extends Node3D
## The tool in your hand, drawn in first person at the bottom right (Bucket 5c): a hand, the
## seed bag or the watering can, matching the hotbar (Game.tool). It dips out and back in when
## you switch, shakes while sowing and tips forward while watering. Placeholder shapes until
## the art pass (Bucket 7). Child of the player's camera.

const REST := Vector3(0.33, -0.3, -0.55)

var garden_tool: Node  # scripts/world/garden_tool.gd, for whether seed or water is flowing
var _models: Dictionary = {}  # tool -> Node3D
var _t := 0.0
var _dip := 0.0  # 1 = fully lowered (mid-switch)


func _ready() -> void:
	position = REST
	scale = Vector3.ONE * 0.8
	_models.hands = _build_hand()
	_models.seeds = _build_sack()
	_models.water = _build_can()
	for m in _models.values():
		add_child(m)
	_show(Game.tool)
	Game.tool_changed.connect(_on_tool_changed)


func _on_tool_changed(tool: String) -> void:
	var tw := create_tween()
	tw.tween_property(self, "_dip", 1.0, 0.1)
	tw.tween_callback(_show.bind(tool))
	tw.tween_property(self, "_dip", 0.0, 0.15).set_ease(Tween.EASE_OUT)


func _show(tool: String) -> void:
	for t in _models:
		_models[t].visible = t == tool


func _process(delta: float) -> void:
	_t += delta
	visible = not Game.ui_open
	var active: bool = garden_tool != null and garden_tool.active
	var pos := REST + Vector3(0, -0.25 * _dip + sin(_t * 1.6) * 0.004, 0)
	var rot := Vector3.ZERO
	if active and Game.tool == "seeds":
		pos += Vector3(sin(_t * 30.0) * 0.01, absf(sin(_t * 15.0)) * 0.015, 0)  # shake the bag
		rot.x = -0.3
	elif active and Game.tool == "water":
		rot.x = -0.55  # tip the can forward
	position = position.lerp(pos, minf(delta * 20.0, 1.0))
	rotation = rotation.lerp(rot, minf(delta * 10.0, 1.0))


func _build_hand() -> Node3D:
	var root := Node3D.new()
	var skin := Color(0.93, 0.74, 0.58)
	root.rotation = Vector3(0.2, 0.35, -0.2)
	_part(root, _box(Vector3(0.09, 0.035, 0.11), skin), Vector3.ZERO)  # palm
	for f in 4:
		var length: float = [0.07, 0.085, 0.08, 0.06][f]
		_part(root, _box(Vector3(0.019, 0.022, length), skin), Vector3(-0.033 + f * 0.022, 0.0, -0.055 - length / 2.0))
	var thumb := _box(Vector3(0.022, 0.024, 0.06), skin)
	thumb.rotation.y = 0.8
	_part(root, thumb, Vector3(-0.06, -0.004, -0.02))
	_part(root, _box(Vector3(0.07, 0.04, 0.12), Color(0.35, 0.45, 0.6)), Vector3(0, 0, 0.1))  # sleeve
	return root


func _build_sack() -> Node3D:
	var root := Node3D.new()
	root.rotation = Vector3(0.1, 0.4, 0)
	var cloth := Color(0.72, 0.55, 0.32)
	var body := _ball(0.08, cloth)
	body.scale = Vector3(1.0, 1.15, 0.85)
	_part(root, body, Vector3.ZERO)
	_part(root, _cyl(0.03, 0.035, 0.03, Color(0.5, 0.36, 0.2)), Vector3(0, 0.085, 0))  # tie
	_part(root, _cyl(0.045, 0.03, 0.04, cloth), Vector3(0, 0.115, 0))  # open top
	for k in 5:
		_part(root, _ball(0.008, Color(0.95, 0.88, 0.6)), Vector3(-0.02 + k * 0.01, 0.135, 0.005 * (k % 2)))
	return root


func _build_can() -> Node3D:
	var root := Node3D.new()
	root.rotation = Vector3(0, 0.5, 0)
	var tin := Color(0.45, 0.65, 0.85)
	_part(root, _cyl(0.06, 0.065, 0.13, tin), Vector3.ZERO)
	var spout := _cyl(0.012, 0.018, 0.16, tin)
	spout.rotation.x = -1.0
	_part(root, spout, Vector3(0, 0.02, -0.11))
	_part(root, _cyl(0.024, 0.024, 0.015, Color(0.3, 0.45, 0.6)), Vector3(0, 0.085, -0.175))  # rose
	var handle := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.04
	tm.outer_radius = 0.052
	tm.material = _mat(Color(0.3, 0.45, 0.6))
	handle.mesh = tm
	handle.rotation.z = PI / 2.0
	_part(root, handle, Vector3(0, 0.07, 0.02))
	return root


func _part(root: Node3D, mesh: MeshInstance3D, pos: Vector3) -> void:
	mesh.position = pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m


func _box(size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	m.material = _mat(c)
	mi.mesh = m
	return mi


func _cyl(top: float, bottom: float, h: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.material = _mat(c)
	mi.mesh = m
	return mi


func _ball(r: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.material = _mat(c)
	mi.mesh = m
	return mi
