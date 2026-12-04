extends Node3D
## Bucket 1 test yard: ground, bin, scattered placeholder leaves.
## Dev hook: run with `-- --screenshot=<path>` to save a frame and quit.

const LEAF_COUNT := 60
const YARD_RADIUS := 18.0

@export var leaf_color := Color(0.62, 0.72, 0.25)


func _ready() -> void:
	_scatter_leaves()
	_handle_dev_args()


func _scatter_leaves() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.35, 0.03, 0.25)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = leaf_color
	mesh.material = mat

	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for i in LEAF_COUNT:
		var leaf := MeshInstance3D.new()
		leaf.mesh = mesh
		var angle := rng.randf() * TAU
		var dist := lerpf(3.0, YARD_RADIUS, sqrt(rng.randf()))
		leaf.position = Vector3(cos(angle) * dist, 0.02, sin(angle) * dist)
		leaf.rotation.y = rng.randf() * TAU
		$Leaves.add_child(leaf)


func _handle_dev_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			var path := arg.trim_prefix("--screenshot=")
			for i in 30:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(path)
			print("Saved screenshot to ", path)
			get_tree().quit()
