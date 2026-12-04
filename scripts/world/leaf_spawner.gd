extends Node3D
## Keeps the yard stocked: scatters leaves at start, then drops new ones from the sky.

@export var initial_count := 35
@export var yard_radius := 16.0
@export var min_radius := 3.0
@export var spawn_height := 9.0

var _timer := 0.0


func _ready() -> void:
	for i in initial_count:
		_spawn(false)


func _process(delta: float) -> void:
	_timer += delta
	var interval := Game.economy.spawn_interval()  # Shake the Trees makes this shorter
	while _timer >= interval:
		_timer -= interval
		if get_child_count() < Game.economy.max_leaves():
			_spawn(true)


func _spawn(from_sky: bool) -> Leaf:
	var leaf := Leaf.new()
	var angle := randf() * TAU
	var dist := lerpf(min_radius, yard_radius, sqrt(randf()))
	leaf.position = Vector3(cos(angle) * dist, spawn_height if from_sky else Leaf.GROUND_Y, sin(angle) * dist)
	leaf.rotation.y = randf() * TAU
	add_child(leaf)
	if from_sky:
		leaf.start_falling()
	return leaf


## Dev/test helper: place a resting leaf at an exact spot.
func spawn_at(pos: Vector3) -> Leaf:
	var leaf := Leaf.new()
	leaf.position = pos
	add_child(leaf)
	return leaf
