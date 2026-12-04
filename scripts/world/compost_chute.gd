extends Interactable
## Compost Chute (Meadow keystone): press E to send your load straight to the bin.

func _ready() -> void:
	super()
	var box := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(1.0, 1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.32, 0.2)
	m.material = mat
	box.mesh = m
	box.position.y = 0.5
	add_child(box)
	var pipe := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.25
	pm.bottom_radius = 0.25
	pm.height = 0.8
	pipe.mesh = pm
	pipe.position = Vector3(0, 1.3, 0)
	add_child(pipe)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1, 1, 1)
	shape.shape = bs
	shape.position.y = 0.5
	body.add_child(shape)
	add_child(body)


func get_prompt() -> String:
	var e := Game.economy
	if e.carried > 0:
		return "[E]  Send %d to the bin (Compost Chute)" % e.carried
	return "Compost Chute: sends your load to the bin"


func interact() -> void:
	if Game.economy.dump() > 0:
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3(1.1, 0.9, 1.1), 0.07)
		tw.tween_property(self, "scale", Vector3.ONE, 0.12)
