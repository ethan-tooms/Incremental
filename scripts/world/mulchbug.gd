class_name Mulchbug
extends Node3D
## A small beetle-like critter. Finds the nearest free leaf, claims it, walks over, grabs it,
## repeats until its mandibles are full, then walks to the bin and drops the leaves in.
## Placeholder look: a dark shell with a stripe and two eyes (art pass in Bucket 7).

enum State { SEEK, TO_LEAF, TO_BIN, WANDER }

const BODY_Y := 0.12
const GRAB_DISTANCE := 0.35
const BIN_DISTANCE := 1.3

var bin: Node3D  # set by Critters
var state := State.SEEK
var carrying := 0
var _target_leaf: Leaf
var _target_pos := Vector3.ZERO
var _pause := 0.0
var _load: Node3D  # stack of leaves on the back
var _bob := randf() * TAU


func _ready() -> void:
	var shell := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.32, 0.36)
	mat.metallic = 0.3
	mat.roughness = 0.35
	mesh.material = mat
	shell.mesh = mesh
	shell.scale = Vector3(1.0, 0.8, 1.4)
	add_child(shell)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.035
		em.height = 0.07
		var emat := StandardMaterial3D.new()
		emat.albedo_color = Color(0.95, 0.9, 0.6)
		emat.emission_enabled = true
		emat.emission = Color(0.95, 0.9, 0.6)
		emat.emission_energy_multiplier = 0.4
		em.material = emat
		eye.mesh = em
		eye.position = Vector3(side * 0.07, 0.06, -0.24)
		add_child(eye)
	_load = Node3D.new()
	_load.position = Vector3(0, 0.14, 0)
	add_child(_load)
	position.y = BODY_Y


func _process(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		return
	match state:
		State.SEEK:
			_seek()
		State.TO_LEAF:
			if not is_instance_valid(_target_leaf) or _target_leaf.is_collected():
				state = State.SEEK
			elif _walk_to(_target_leaf.global_position, GRAB_DISTANCE, delta):
				_grab()
		State.TO_BIN:
			if _walk_to(bin.global_position, BIN_DISTANCE, delta):
				Game.economy.add_to_bin(carrying, "mulchbug")
				carrying = 0
				for c in _load.get_children():
					c.queue_free()
				_pause = 0.4
				state = State.SEEK
		State.WANDER:
			if _walk_to(_target_pos, 0.3, delta):
				_pause = 1.0
				state = State.SEEK


func _seek() -> void:
	if carrying >= Game.economy.mulchbug_carry():
		state = State.TO_BIN
		return
	var best: Leaf = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("leaves"):
		var leaf := node as Leaf
		if not leaf.is_available() or leaf.kind != "leaf":  # critters stick to leaves
			continue
		var d := global_position.distance_squared_to(leaf.global_position)
		if d < best_d:
			best_d = d
			best = leaf
	if best:
		best.claimed = true
		_target_leaf = best
		state = State.TO_LEAF
	elif carrying > 0:
		state = State.TO_BIN
	else:
		var a := randf() * TAU
		_target_pos = Vector3(cos(a), 0, sin(a)) * randf_range(4.0, 12.0)
		state = State.WANDER


func _grab() -> void:
	_target_leaf.absorb(_load.global_position + Vector3.UP * 0.05 * carrying, 0.25)
	_target_leaf = null
	carrying += 1
	var piece := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.22, 0.025, 0.16)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.8, 0.6, 0.2)
	m.material = mat
	piece.mesh = m
	piece.position = Vector3(0, 0.03 * _load.get_child_count(), 0)
	piece.rotation.y = randf() * TAU
	_load.add_child(piece)
	_pause = Upgrades.MULCHBUG_PICK_TIME
	state = State.SEEK


## Moves toward `to` on the ground; returns true once within `stop` metres.
func _walk_to(to: Vector3, stop: float, delta: float) -> bool:
	var flat := Vector3(to.x, BODY_Y, to.z)
	var offset := flat - global_position
	offset.y = 0
	if offset.length() <= stop:
		return true
	var dir := offset.normalized()
	global_position += dir * minf(Game.economy.mulchbug_speed() * delta, offset.length())
	look_at(global_position + dir, Vector3.UP)
	_bob += delta * 18.0
	global_position.y = BODY_Y + absf(sin(_bob)) * 0.02  # little scuttle
	return false


## Frees its claim if removed mid-trip (e.g. on load).
func _exit_tree() -> void:
	if is_instance_valid(_target_leaf):
		_target_leaf.claimed = false
