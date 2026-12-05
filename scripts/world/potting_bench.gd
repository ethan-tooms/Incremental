extends Interactable
## Potting Bench (Bucket 5c): press E to buy a bag of seed with Soil. Each bag costs a little
## more than the last. Placeholder look: a wooden table with clay pots.

func _ready() -> void:
	radius = 2.0
	super()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.38, 0.22)
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.6, 0.08, 0.7)
	tm.material = wood
	top.mesh = tm
	top.position.y = 0.85
	add_child(top)
	for x in [-0.7, 0.7]:
		for z in [-0.28, 0.28]:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.08, 0.85, 0.08)
			lm.material = wood
			leg.mesh = lm
			leg.position = Vector3(x, 0.425, z)
			add_child(leg)
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color(0.75, 0.42, 0.28)
	for x in [-0.45, 0.0, 0.45]:
		var pot := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.13
		pm.bottom_radius = 0.09
		pm.height = 0.2
		pm.material = clay
		pot.mesh = pm
		pot.position = Vector3(x, 0.99, 0)
		add_child(pot)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 0.9, 0.7)
	shape.shape = box
	shape.position.y = 0.45
	body.add_child(shape)
	add_child(body)
	var sign_label := Label3D.new()
	sign_label.text = "POTTING BENCH"
	sign_label.font_size = 48
	sign_label.outline_size = 10
	sign_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sign_label.position.y = 1.5
	add_child(sign_label)


func get_prompt() -> String:
	var e := Game.economy
	var cost := e.bag_cost()
	var have := "  ·  you have %d seeds" % e.garden.seeds
	if e.garden.seeds_wanted() <= 0:
		return "Potting Bench  ·  you have enough seed for every bare square"
	if e.soil < cost:
		return "Seed bag (%d seeds): %s Soil%s" % [Garden.BAG_SIZE, NumberFormat.format(cost), have]
	return "[E]  Buy a seed bag: %d seeds  (%s Soil)%s" % [Garden.BAG_SIZE, NumberFormat.format(cost), have]


func interact() -> void:
	if Game.economy.garden.seeds_wanted() > 0 and Game.economy.buy_bag():
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3(1.05, 0.95, 1.05), 0.06)
		tw.tween_property(self, "scale", Vector3.ONE, 0.12)
