class_name Leaf
extends Area3D
## A single pickable leaf. Falls with a sway if spawned in the air, then rests on the ground.
## Collision layer 2 = "pickable" (the player's reach ray only looks at this layer).

const GROUND_Y := 0.02
const COLORS := [Color(0.62, 0.72, 0.25), Color(0.85, 0.62, 0.2), Color(0.72, 0.35, 0.15)]

static var _meshes: Array[BoxMesh] = []
static var _clip_meshes: Array[BoxMesh] = []
static var _highlight: StandardMaterial3D
static var _shape: BoxShape3D

var _mesh_instance: MeshInstance3D
var _falling := false
var _fall_speed := 1.2
var _sway_phase := 0.0
var _collected := false
## Set when a critter has chosen this leaf; the player can't take it (no double counting).
var claimed := false
## "leaf", "clipping" (Meadow grass; worth more, see Economy.clipping_mult()) or "golden"
## (a yard event: pays a minute of Soil instead of going in your hands).
var kind := "leaf"


static func _ensure_shared() -> void:
	if not _meshes.is_empty():
		return
	for c in COLORS:
		var m := BoxMesh.new()
		m.size = Vector3(0.35, 0.03, 0.25)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		m.material = mat
		_meshes.append(m)
	for c in [Color(0.35, 0.7, 0.25), Color(0.45, 0.78, 0.3)]:
		var cm := BoxMesh.new()
		cm.size = Vector3(0.08, 0.03, 0.42)  # long thin blade bundle
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = c
		cm.material = cmat
		_clip_meshes.append(cm)
	_highlight = StandardMaterial3D.new()
	_highlight.albedo_color = Color(1, 1, 0.7, 0.35)
	_highlight.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight.emission_enabled = true
	_highlight.emission = Color(1, 0.95, 0.6)
	_highlight.emission_energy_multiplier = 0.6
	_shape = BoxShape3D.new()
	_shape.size = Vector3(0.55, 0.3, 0.45)  # Generous so clicking feels forgiving.


func _init() -> void:
	_ensure_shared()
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = _meshes.pick_random()
	add_child(_mesh_instance)
	var col := CollisionShape3D.new()
	col.shape = _shape
	add_child(col)
	add_to_group("leaves")


## Turns this into a grass clipping (call before adding to the tree).
func make_clipping() -> Leaf:
	kind = "clipping"
	_mesh_instance.mesh = _clip_meshes.pick_random()
	return self


## Turns this into a golden leaf (yard event): shiny, big, ignored by critters and the Rake.
func make_golden() -> Leaf:
	kind = "golden"
	remove_from_group("leaves")
	var m := BoxMesh.new()
	m.size = Vector3(0.5, 0.04, 0.36)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.82, 0.2)
	mat.metallic = 0.8
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.75, 0.15)
	mat.emission_energy_multiplier = 1.2
	m.material = mat
	_mesh_instance.mesh = m
	return self


func start_falling() -> void:
	_falling = true
	_fall_speed = randf_range(0.8, 1.6)
	_sway_phase = randf() * TAU


func _process(delta: float) -> void:
	if not _falling:
		set_process(false)
		return
	_sway_phase += delta * 2.0
	position.y -= _fall_speed * delta
	position.x += sin(_sway_phase) * 0.6 * delta
	rotation.z = sin(_sway_phase) * 0.5
	rotation.y += delta
	if position.y <= GROUND_Y:
		position.y = GROUND_Y
		rotation.z = 0
		_falling = false


func set_highlighted(on: bool) -> void:
	if _collected or claimed:
		return
	_mesh_instance.material_overlay = _highlight if on else null
	_mesh_instance.scale = Vector3.ONE * (1.3 if on else 1.0)


## Flies the leaf into the camera and removes it.
func collect(toward: Node3D) -> void:
	if _collected:
		return
	_collected = true
	_falling = false
	collision_layer = 0
	_mesh_instance.material_overlay = null
	var target := toward.global_position + Vector3.DOWN * 0.4
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "global_position", target, 0.18).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "scale", Vector3.ONE * 0.2, 0.18)
	tw.chain().tween_callback(queue_free)


func is_collected() -> bool:
	return _collected


func is_resting() -> bool:
	return not _falling


## True if a player or critter may still take this leaf.
func is_available() -> bool:
	return not _collected and not claimed and not _falling


## Critters: shrink the leaf into `target` (a bug's back or a burrow), then free it.
func absorb(target: Vector3, duration := 0.3) -> void:
	_collected = true
	collision_layer = 0
	_mesh_instance.material_overlay = null
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "global_position", target, duration)
	tw.tween_property(self, "scale", Vector3.ONE * 0.1, duration)
	tw.chain().tween_callback(queue_free)
