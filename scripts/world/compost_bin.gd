extends Interactable
## The compost bin: press E nearby to dump carried leaves. The heap grows with the queue,
## and "+1" pops up as each leaf finishes rotting.

@onready var heap: MeshInstance3D = $Heap

var _heap_tween: Tween


func _ready() -> void:
	super()
	Game.economy.queue_changed.connect(_on_queue_changed)
	Game.economy.leaf_composted.connect(_on_leaf_composted)
	_on_queue_changed(Game.economy.queued)


func get_prompt() -> String:
	var e := Game.economy
	if e.carried > 0:
		return "[E]  Dump %d leaves" % e.carried
	if e.queued > 0:
		return "Rotting: %d leaves" % e.queued
	return "Compost bin — bring leaves"


func interact() -> void:
	if Game.economy.dump() > 0:
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3(1.08, 0.92, 1.08), 0.07)
		tw.tween_property(self, "scale", Vector3.ONE, 0.12)


func _on_queue_changed(queued: int) -> void:
	var s := 0.6 + 0.4 * minf(queued / 15.0, 1.0) + 0.02 * minf(queued, 40)
	if _heap_tween:
		_heap_tween.kill()
	_heap_tween = create_tween()
	_heap_tween.tween_property(heap, "scale", Vector3(s, s, s), 0.25).set_trans(Tween.TRANS_BACK)


func _on_leaf_composted(value: float) -> void:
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
