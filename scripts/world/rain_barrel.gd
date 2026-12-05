extends Interactable
## Rain barrel (Bucket 5c): press E to fill your watering can. Placeholder look: a barrel.
## With `pond` set it is the Pond Side's pond instead (no barrel; the garden draws the water).

var pond := false


func _ready() -> void:
	radius = 3.2 if pond else 1.8
	super()
	if pond:
		return
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.3, 0.18)
	var barrel := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.42
	bm.bottom_radius = 0.38
	bm.height = 1.0
	bm.material = wood
	barrel.mesh = bm
	barrel.position.y = 0.5
	add_child(barrel)
	for y in [0.2, 0.8]:  # metal hoops
		var hoop := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.43
		hm.bottom_radius = 0.43
		hm.height = 0.05
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Color(0.35, 0.35, 0.38)
		metal.metallic = 0.6
		hm.material = metal
		hoop.mesh = hm
		hoop.position.y = y
		add_child(hoop)
	var water := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.37
	wm.bottom_radius = 0.37
	wm.height = 0.02
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.3, 0.55, 0.85)
	wm.material = wmat
	water.mesh = wm
	water.position.y = 0.97
	add_child(water)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.42
	cyl.height = 1.0
	shape.shape = cyl
	shape.position.y = 0.5
	body.add_child(shape)
	add_child(body)


func get_prompt() -> String:
	var g := Game.economy.garden
	var name := "Pond" if pond else "Rain barrel"
	if g.water >= g.water_capacity():
		return "%s  ·  watering can full (%d/%d)" % [name, g.water, g.water_capacity()]
	return "[E]  Fill your watering can at the %s  (%d/%d)" % [name.to_lower(), g.water, g.water_capacity()]


func interact() -> void:
	Game.economy.garden.refill()
