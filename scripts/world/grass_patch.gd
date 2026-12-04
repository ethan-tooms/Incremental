class_name GrassPatch
extends Node3D
## A clump of tall Meadow grass. Clippings grow back around it over time (Garden Shears makes
## that faster), up to CLIPPINGS_PER_PATCH waiting at once.

const RADIUS := 2.2

var _timer := 0.0
var _holder: Node3D


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.6, 0.22)
	for i in 14:
		var blade := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.06, randf_range(0.5, 1.0), 0.06)
		m.material = mat
		blade.mesh = m
		var a := randf() * TAU
		var r := randf() * 0.5
		blade.position = Vector3(cos(a) * r, m.size.y / 2.0, sin(a) * r)
		blade.rotation = Vector3(randf_range(-0.25, 0.25), randf() * TAU, randf_range(-0.25, 0.25))
		add_child(blade)
	_holder = Node3D.new()
	add_child(_holder)
	for i in Upgrades.CLIPPINGS_PER_PATCH / 2:
		_grow()


func _process(delta: float) -> void:
	if _holder.get_child_count() >= Upgrades.CLIPPINGS_PER_PATCH:
		_timer = 0.0
		return
	_timer += delta
	var every := Game.economy.clipping_regrow()
	while _timer >= every:
		_timer -= every
		_grow()


func _grow() -> void:
	var c := Leaf.new().make_clipping()
	var a := randf() * TAU
	var r := lerpf(0.7, RADIUS, sqrt(randf()))
	c.position = Vector3(cos(a) * r, Leaf.GROUND_Y, sin(a) * r)
	c.rotation.y = randf() * TAU
	_holder.add_child(c)


func clipping_count() -> int:
	return _holder.get_child_count()
