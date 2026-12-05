class_name Mossback
extends Interactable
## The Mossback (first creature, D42/D46): follows you around. Walk up to it with a load and
## press E to hand it over; it carries the load to the bin and comes back to you.
## Placeholder look: a mossy dome shell on a stubby brown body (art pass in Bucket 7).

enum State { FOLLOW, TO_BIN, RETURN }

const BODY_Y := 0.0
const FOLLOW_DISTANCE := 3.0  # stops this far behind you (outside its E radius, so it never
							  # steals the bin's prompt; step back towards it to hand over)
const BIN_DISTANCE := 1.4
const FENCE_X := 19.0  # Backyard/Meadow fence; the gate gap is at z = 0

var index := 0  # which entry in Game.economy.creatures
var player: Node3D
var bin: Node3D
var state := State.RETURN
var _body: Node3D
var _load: Node3D
var _bob := 0.0
var _pause := 0.0


func _ready() -> void:
	radius = 2.0
	super()
	_build_look()
	Game.economy.creature_leveled.connect(_on_leveled)


func _build_look() -> void:
	_body = Node3D.new()
	add_child(_body)
	var skin := _mat(Color(0.45, 0.33, 0.22))
	var belly := MeshInstance3D.new()  # body
	var bm := SphereMesh.new()
	bm.radius = 0.3
	bm.height = 0.36
	bm.material = skin
	belly.mesh = bm
	belly.scale = Vector3(1.0, 0.7, 1.3)
	belly.position.y = 0.22
	_body.add_child(belly)
	var shell := MeshInstance3D.new()  # mossy dome
	var sm := SphereMesh.new()
	sm.radius = 0.36
	sm.height = 0.5
	sm.is_hemisphere = true
	sm.material = _mat(Color(0.28, 0.48, 0.2))
	shell.mesh = sm
	shell.scale = Vector3(1.0, 1.0, 1.25)
	shell.position.y = 0.28
	_body.add_child(shell)
	for i in 7:  # moss tufts
		var tuft := MeshInstance3D.new()
		var tm := SphereMesh.new()
		tm.radius = 0.08
		tm.height = 0.12
		tm.material = _mat(Color(0.42, 0.66, 0.28))
		tuft.mesh = tm
		var a := TAU * i / 7.0
		tuft.position = Vector3(cos(a) * 0.2, 0.47 + 0.03 * sin(a * 3.0), sin(a) * 0.26)
		_body.add_child(tuft)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.14
	hm.height = 0.26
	hm.material = skin
	head.mesh = hm
	head.position = Vector3(0, 0.3, -0.48)
	_body.add_child(head)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.035
		em.height = 0.07
		var emat := _mat(Color(0.1, 0.08, 0.05))
		em.material = emat
		eye.mesh = em
		eye.position = Vector3(side * 0.07, 0.36, -0.59)
		_body.add_child(eye)
		for front in [-1.0, 1.0]:  # stubby legs
			var leg := MeshInstance3D.new()
			var lm := CylinderMesh.new()
			lm.top_radius = 0.06
			lm.bottom_radius = 0.07
			lm.height = 0.16
			lm.material = skin
			leg.mesh = lm
			leg.position = Vector3(side * 0.2, 0.08, front * 0.24)
			_body.add_child(leg)
	_load = Node3D.new()
	_load.position = Vector3(0, 0.55, 0.05)
	_body.add_child(_load)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


func creature() -> Dictionary:
	return Game.economy.creatures[index]


func get_prompt() -> String:
	var e := Game.economy
	var c := creature()
	var cap := e.creature_capacity(index)
	if state != State.FOLLOW:
		return "Mossback is hauling to the bin"
	if e.carried > 0:
		return "[E]  Give Mossback %d  (carries up to %d)" % [mini(e.carried, cap), cap]
	return "Mossback  ·  Lv %d  ·  carries up to %d. Fill your hands, then [E] to hand over" % [c.level, cap]


func interact() -> void:
	if state != State.FOLLOW:
		return
	var n := Game.economy.give_to_creature(index)
	if n <= 0:
		return
	_show_load(n)
	_hop()
	state = State.TO_BIN


func _process(delta: float) -> void:
	if index >= Game.economy.creatures.size():
		return  # its save entry is gone (a reload mid-session)
	if _pause > 0.0:
		_pause -= delta
		return
	match state:
		State.FOLLOW:
			if is_instance_valid(player):
				var to := player.global_position
				if _flat_dist(to) > FOLLOW_DISTANCE + 0.5:
					_walk_toward(to, FOLLOW_DISTANCE, delta)
				else:
					_face(to, delta)
		State.TO_BIN:
			if _walk_toward(bin.global_position, BIN_DISTANCE, delta):
				Game.economy.creature_deliver(index)
				for c in _load.get_children():
					c.queue_free()
				_hop()
				_pause = 0.5
				state = State.RETURN
		State.RETURN:
			if not is_instance_valid(player) or _walk_toward(player.global_position, FOLLOW_DISTANCE, delta):
				state = State.FOLLOW


func _flat_dist(to: Vector3) -> float:
	return Vector2(to.x - global_position.x, to.z - global_position.z).length()


## Walks toward `to` (through the gate gap if the fence is in the way); true once within `stop`.
func _walk_toward(to: Vector3, stop: float, delta: float) -> bool:
	var target := to
	var here_yard := global_position.x < FENCE_X
	var there_yard := to.x < FENCE_X
	if here_yard != there_yard:
		# Head for the gate first; the points sit just past the fence line so we cross it.
		target = Vector3(FENCE_X + (0.1 if here_yard else -0.1), 0, clampf(global_position.z, -1.5, 1.5))
		if absf(global_position.z) > 1.6:
			target.x = FENCE_X + (-1.0 if here_yard else 1.0)
		stop = 0.0
	var offset := Vector3(target.x - global_position.x, 0, target.z - global_position.z)
	if offset.length() <= stop + 0.01:
		return here_yard == there_yard
	var dir := offset.normalized()
	var step := minf(Game.economy.creature_speed(index) * delta, offset.length() - stop)
	global_position += dir * maxf(step, 0.0)
	global_position.y = BODY_Y
	_face(global_position + dir, delta)
	_bob += delta * 12.0
	_body.position.y = absf(sin(_bob)) * 0.04  # waddle
	_body.rotation.z = sin(_bob) * 0.06
	return false


func _face(to: Vector3, delta: float) -> void:
	var d := Vector3(to.x - global_position.x, 0, to.z - global_position.z)
	if d.length() < 0.01:
		return
	var want := atan2(-d.x, -d.z)
	rotation.y = lerp_angle(rotation.y, want, minf(delta * 8.0, 1.0))


func _show_load(n: int) -> void:
	for c in _load.get_children():
		c.queue_free()
	var pieces := clampi(ceili(n / 6.0), 1, 8)
	for i in pieces:
		var piece := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.3, 0.04, 0.22)
		m.material = _mat(Color(0.8, 0.6, 0.2) if i % 3 else Color(0.5, 0.75, 0.3))
		piece.mesh = m
		piece.position = Vector3(0, 0.045 * i, 0)
		piece.rotation.y = randf() * TAU
		_load.add_child(piece)


func _hop() -> void:
	var tw := _body.create_tween()
	tw.tween_property(_body, "scale", Vector3(1.15, 0.85, 1.15), 0.08)
	tw.tween_property(_body, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_leveled(i: int, level: int) -> void:
	if i != index:
		return
	_hop()
	var label := Label3D.new()
	label.text = "Level %d!" % level
	label.font_size = 64
	label.outline_size = 12
	label.modulate = Color(0.7, 1.0, 0.5)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = Vector3(0, 1.0, 0)
	add_child(label)
	var tw := label.create_tween().set_parallel()
	tw.tween_property(label, "position:y", 1.8, 1.4).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, 0.6).set_delay(0.9)
	tw.chain().tween_callback(label.queue_free)
