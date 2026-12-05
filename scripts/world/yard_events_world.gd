extends Node3D
## Shows the random yard events (Bucket 5d, YardEvents in scripts/core): a golden leaf with a
## glowing beam, a gust that blows a flurry of leaves in, and a hedgehog visitor with a gift.

signal announced(text: String)

const YARD := 15.0  # events happen within this distance of the yard's middle

var leaves: Node3D  # the LeafSpawner, so gust leaves count as ordinary yard leaves
var golden: Leaf  # the golden leaf waiting to be grabbed, if any
var visitor: Interactable  # the hedgehog, if one is visiting


func _ready() -> void:
	Game.economy.events.event_started.connect(_on_event)


func _on_event(kind: String) -> void:
	match kind:
		"golden": spawn_golden()
		"gust": gust()
		"visitor": spawn_visitor()


func _yard_spot(lo := 4.0) -> Vector3:
	var a := randf() * TAU
	var d := lerpf(lo, YARD, sqrt(randf()))
	return Vector3(cos(a) * d, 0, sin(a) * d)


# --- Golden leaf -------------------------------------------------------------------------------

func spawn_golden(at := Vector3.INF) -> Leaf:
	if is_instance_valid(golden) and not golden.is_collected():
		return golden  # one at a time
	var spot := _yard_spot() if at == Vector3.INF else at
	golden = Leaf.new().make_golden()
	golden.position = spot + Vector3(0, 7.0, 0)
	add_child(golden)
	golden.start_falling()
	var beam := MeshInstance3D.new()  # a soft column of light so you can spot it from afar
	var bm := CylinderMesh.new()
	bm.top_radius = 0.25
	bm.bottom_radius = 0.4
	bm.height = 12.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.85, 0.3, 0.22)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.material = mat
	beam.mesh = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = spot + Vector3(0, 6.0, 0)
	add_child(beam)
	var leaf := golden
	var tw := beam.create_tween()
	tw.tween_interval(YardEvents.GOLDEN_LIFETIME - 2.0)
	tw.tween_property(mat, "albedo_color:a", 0.0, 2.0)
	tw.tween_callback(func():
		beam.queue_free()
		if is_instance_valid(leaf) and not leaf.is_collected():
			leaf.queue_free())
	_watch_golden(leaf, beam)
	announced.emit("★ A golden leaf is drifting down in the yard! Grab it within %d seconds." % int(YardEvents.GOLDEN_LIFETIME))
	return golden


## Removes the beam as soon as the golden leaf is grabbed.
func _watch_golden(leaf: Leaf, beam: Node3D) -> void:
	while is_instance_valid(leaf) and not leaf.is_collected():
		await get_tree().process_frame
	if is_instance_valid(beam):
		beam.queue_free()


# --- Gust of wind ------------------------------------------------------------------------------

func gust() -> void:
	announced.emit("A gust of wind! Leaves are blowing into the yard.")
	var from := randf() * TAU  # the wind's direction: leaves fall on that half of the yard first
	for i in YardEvents.GUST_LEAVES:
		if not is_instance_valid(leaves):
			return
		var a := from + randf_range(-1.2, 1.2)
		var d := lerpf(3.0, YARD, sqrt(randf()))
		var leaf: Leaf = leaves.spawn_at(Vector3(cos(a) * d, 4.0 + randf() * 3.0, sin(a) * d))
		leaf.rotation.y = randf() * TAU
		leaf.start_falling()
		await get_tree().create_timer(0.08).timeout


# --- Visitor -----------------------------------------------------------------------------------

func spawn_visitor() -> Interactable:
	if is_instance_valid(visitor):
		return visitor
	visitor = Hedgehog.new()
	var a := randf() * TAU
	visitor.start = Vector3(cos(a), 0, sin(a)) * 16.0
	visitor.finish = -visitor.start + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
	add_child(visitor)
	visitor.gift_given.connect(func(text): announced.emit(text))
	announced.emit("A hedgehog is wandering through the yard. Say hello [E] before it leaves!")
	return visitor


## The visiting hedgehog: walks across the yard; E gives you a gift once, then it hurries off.
class Hedgehog extends Interactable:
	signal gift_given(text: String)

	var start := Vector3.ZERO
	var finish := Vector3.ZERO
	var _speed := 0.8
	var _gifted := false
	var _life := YardEvents.VISITOR_LIFETIME
	var _body: Node3D
	var _t := 0.0

	func _ready() -> void:
		radius = 2.2
		super()
		position = start
		_body = Node3D.new()
		add_child(_body)
		var brown := _mat(Color(0.45, 0.32, 0.22))
		var spines := _mat(Color(0.3, 0.22, 0.15))
		var body := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.25
		sm.height = 0.4
		sm.material = brown
		body.mesh = sm
		body.scale = Vector3(1.0, 0.8, 1.3)
		body.position.y = 0.18
		_body.add_child(body)
		for i in 18:  # spines
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 0.04
			cm.height = 0.16
			cm.radial_segments = 4
			cm.material = spines
			cone.mesh = cm
			var a := TAU * i / 18.0
			var up := Vector3(cos(a) * 0.6, 0.8, sin(a) * 0.9 + 0.25).normalized()
			cone.position = Vector3(0, 0.2, 0.05) + up * 0.2
			cone.basis = Basis(Vector3.UP.cross(up).normalized() if absf(up.y) < 0.999 else Vector3.RIGHT, Vector3.UP.angle_to(up))
			_body.add_child(cone)
		var snout := MeshInstance3D.new()
		var nm := SphereMesh.new()
		nm.radius = 0.08
		nm.height = 0.14
		nm.material = _mat(Color(0.75, 0.6, 0.45))
		snout.mesh = nm
		snout.position = Vector3(0, 0.15, -0.33)
		_body.add_child(snout)
		var nose := MeshInstance3D.new()
		var nsm := SphereMesh.new()
		nsm.radius = 0.025
		nsm.height = 0.05
		nsm.material = _mat(Color(0.05, 0.05, 0.05))
		nose.mesh = nsm
		nose.position = Vector3(0, 0.16, -0.41)
		_body.add_child(nose)
		look_at(Vector3(finish.x, 0, finish.z) + Vector3(0, 0.0001, 0), Vector3.UP)

	func _mat(c: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		return m

	func get_prompt() -> String:
		return "Hedgehog  ·  off it goes!" if _gifted else "[E]  Say hello to the hedgehog"

	func interact() -> void:
		if _gifted:
			return
		_gifted = true
		_speed = 2.6
		_life = minf(_life, 8.0)
		var g := Game.economy.claim_gift()
		var text := ""
		match g.kind:
			"seeds": text = "The hedgehog left you %d seeds!" % int(g.amount)
			"water": text = "The hedgehog found a puddle and filled your watering can!"
			"find": text = "The hedgehog dropped something shiny..."
			_: text = "The hedgehog dug up some rich soil!  +%s Soil" % NumberFormat.format(g.amount)
		gift_given.emit(text)
		var tw := _body.create_tween()
		tw.tween_property(_body, "position:y", 0.25, 0.12)
		tw.tween_property(_body, "position:y", 0.0, 0.18)

	func _process(delta: float) -> void:
		_t += delta
		_life -= delta
		var to := finish - position
		to.y = 0
		if to.length() > 0.2:
			position += to.normalized() * minf(_speed * delta, to.length())
			_body.rotation.z = sin(_t * 14.0) * 0.06  # waddle
		if _life <= 0.0 or to.length() <= 0.2:
			queue_free()
