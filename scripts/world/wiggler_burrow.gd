class_name WigglerBurrow
extends Node3D
## A Wiggler lives here. Every few seconds it pops up, pulls the nearest free leaf within
## WIGGLER_RADIUS underground, and the leaf tunnels straight to the bin.
## Placeholder look: a soil mound and a pink worm (art pass in Bucket 7).

var _timer := randf() * Upgrades.WIGGLER_INTERVAL
var _worm: MeshInstance3D


func _ready() -> void:
	var mound := MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = 0.45
	mm.height = 0.3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.2, 0.13)
	mm.material = mat
	mound.mesh = mm
	mound.scale = Vector3(1, 0.5, 1)
	add_child(mound)
	var ring := MeshInstance3D.new()  # faint circle showing its reach
	var rm := TorusMesh.new()
	rm.inner_radius = Upgrades.WIGGLER_RADIUS - 0.04
	rm.outer_radius = Upgrades.WIGGLER_RADIUS
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.4, 0.28, 0.18, 0.35)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.material = rmat
	ring.mesh = rm
	ring.position.y = 0.01
	ring.scale = Vector3(1, 0.05, 1)
	add_child(ring)
	_worm = MeshInstance3D.new()
	var wm := CapsuleMesh.new()
	wm.radius = 0.07
	wm.height = 0.5
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.9, 0.5, 0.55)
	wm.material = wmat
	_worm.mesh = wm
	_worm.position.y = -0.3
	add_child(_worm)


func _process(delta: float) -> void:
	_timer += delta
	if _timer < Upgrades.WIGGLER_INTERVAL:
		return
	var leaf := _nearest_leaf()
	if leaf == null:
		_timer = Upgrades.WIGGLER_INTERVAL - 0.5  # look again soon
		return
	_timer = 0.0
	_pull(leaf)


func _nearest_leaf() -> Leaf:
	var best: Leaf = null
	var best_d := Upgrades.WIGGLER_RADIUS * Upgrades.WIGGLER_RADIUS
	for node in get_tree().get_nodes_in_group("leaves"):
		var leaf := node as Leaf
		if not leaf.is_available() or leaf.kind != "leaf":  # critters stick to leaves
			continue
		var d := global_position.distance_squared_to(Vector3(leaf.global_position.x, global_position.y, leaf.global_position.z))
		if d <= best_d:
			best_d = d
			best = leaf
	return best


func _pull(leaf: Leaf) -> void:
	leaf.claimed = true
	var tw := create_tween()
	tw.tween_property(_worm, "position:y", 0.25, 0.15).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(func(): if is_instance_valid(leaf): leaf.absorb(global_position + Vector3.DOWN * 0.2, 0.5))
	tw.tween_interval(0.5)
	tw.tween_callback(func(): Game.economy.add_to_bin(1, "wiggler"))
	tw.tween_property(_worm, "position:y", -0.3, 0.25)
