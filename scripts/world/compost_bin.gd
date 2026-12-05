extends Interactable
## The compost bin: press E nearby to dump carried leaves (or, with Turn the Heap, stir it).
## The heap grows with the queue, and "+N" pops up as leaves finish rotting.

@onready var heap: MeshInstance3D = $Heap

var _heap_tween: Tween


func _ready() -> void:
	super()
	Game.economy.queue_changed.connect(_on_queue_changed)
	Game.economy.leaf_composted.connect(_on_leaf_composted)
	Game.economy.upgrade_bought.connect(_on_upgrade_bought)
	_on_queue_changed(Game.economy.queued)
	if Game.economy.levels.egg > 0 and Game.economy.creatures.is_empty():
		_show_egg(false)


func get_prompt() -> String:
	var e := Game.economy
	if e.carried > 0:
		return "[E]  Dump %d leaves" % e.carried
	if e.is_stirred():
		return "Turning the heap!  %ds" % ceili(e.stir_time_left)
	if e.levels.stir > 0 and e.queued > 0:
		if e.can_stir():
			return "[E]  Turn the heap (rots %d× faster)" % int(Upgrades.STIR_MULTIPLIER)
		return "Rotting: %d leaves  ·  turn again in %ds" % [e.queued, ceili(e.stir_cooldown_left)]
	if e.queued > 0:
		return "Rotting: %d leaves" % e.queued
	return "Compost bin — bring leaves"


func interact() -> void:
	var e := Game.economy
	if e.dump() > 0:
		_squash(0.08)
	elif e.queued > 0 and e.stir():
		_squash(0.15)
		_spin_heap()


func _squash(amount: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1 + amount, 1 - amount, 1 + amount), 0.07)
	tw.tween_property(self, "scale", Vector3.ONE, 0.12)


## Visual for Turn the Heap: the heap churns while the stir lasts.
func _spin_heap() -> void:
	var tw := heap.create_tween()
	tw.tween_property(heap, "rotation:y", TAU * 3.0, Upgrades.STIR_DURATION).as_relative()


func _on_queue_changed(queued: int) -> void:
	var s := 0.6 + 0.4 * minf(queued / 15.0, 1.0) + 0.02 * minf(queued, 40)
	if _heap_tween:
		_heap_tween.kill()
	_heap_tween = create_tween()
	_heap_tween.tween_property(heap, "scale", Vector3(s, s, s), 0.25).set_trans(Tween.TRANS_BACK)


## Soil from leaves that finished since the last pop-up. Leaves finishing close together
## (several slots, fast rot) share one "+N" label instead of piling up (D33).
var _pending_soil := 0.0
var _pop_cooldown := 0.0
const POP_INTERVAL := 0.12  # at most ~8 pop-ups a second


func _on_leaf_composted(value: float) -> void:
	_pending_soil += value


func _process(delta: float) -> void:
	_pop_cooldown -= delta
	if _pending_soil > 0.0 and _pop_cooldown <= 0.0:
		_pop_label(_pending_soil)
		_pending_soil = 0.0
		_pop_cooldown = POP_INTERVAL


func _pop_label(value: float) -> void:
	var label := Label3D.new()
	label.text = "+" + NumberFormat.format(value)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 64
	label.outline_size = 12
	label.modulate = Color(0.95, 0.85, 0.5)
	label.no_depth_test = true
	label.position = Vector3(randf_range(-0.3, 0.3), 1.2, randf_range(-0.3, 0.3))
	add_child(label)
	var tw := label.create_tween().set_parallel()
	tw.tween_property(label, "position:y", 2.2, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(label.queue_free)


var _egg: MeshInstance3D


func _on_upgrade_bought(id: String, _level: int) -> void:
	if id == "egg":
		_show_egg(true)


## The Egg hatches (Bucket 5b): it shakes, cracks into shell pieces and is gone.
## Returns where it was, so the new creature can appear there.
func hatch_egg() -> Vector3:
	if _egg == null:
		return global_position + Vector3(1.3, 0, 1.2)
	var egg := _egg
	_egg = null
	var at := egg.global_position
	at.y = 0.0
	var shake := egg.create_tween()
	for i in 6:
		shake.tween_property(egg, "rotation:z", 0.35 if i % 2 == 0 else -0.35, 0.07)
	shake.tween_property(egg, "scale", Vector3(1.25, 0.8, 1.25), 0.12)
	shake.tween_callback(func():
		_shell_burst(egg.global_position)
		egg.queue_free())
	return at


func _shell_burst(at: Vector3) -> void:
	for i in 8:
		var piece := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.14, 0.03, 0.1)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.93, 0.88, 0.72)
		m.material = mat
		piece.mesh = m
		get_parent().add_child(piece)
		piece.global_position = at
		var a := TAU * i / 8.0
		var land := at + Vector3(cos(a), 0, sin(a)) * randf_range(0.5, 1.0)
		land.y = 0.02
		var tw := piece.create_tween().set_parallel()
		tw.tween_property(piece, "global_position", land, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(piece, "rotation", Vector3(randf() * 6, randf() * 6, randf() * 6), 0.5)
		tw.chain().tween_interval(4.0)
		tw.chain().tween_property(piece, "scale", Vector3.ZERO, 0.6)
		tw.chain().tween_callback(piece.queue_free)


## Mystery Egg keystone: an egg sits beside the bin until it hatches (Bucket 5b).
func _show_egg(animate: bool) -> void:
	if _egg:
		return
	_egg = MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.3
	mesh.height = 0.8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.93, 0.88, 0.72)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.85, 0.45)
	mat.emission_energy_multiplier = 0.25
	mesh.material = mat
	_egg.mesh = mesh
	_egg.position = Vector3(1.3, 0.4, 0.4)
	add_child(_egg)
	if animate:
		_egg.scale = Vector3.ZERO
		_egg.create_tween().tween_property(_egg, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var wobble := _egg.create_tween().set_loops()
	wobble.tween_property(_egg, "rotation:z", 0.12, 0.8).set_trans(Tween.TRANS_SINE)
	wobble.tween_property(_egg, "rotation:z", -0.12, 0.8).set_trans(Tween.TRANS_SINE)
