extends CharacterBody3D
## First-person controller and hands.
## WASD/arrows move, mouse looks, Space jumps, left-click uses the hotbar tool (Hands pick up),
## 1/2/3 or the wheel pick a tool, E interacts, Esc frees the mouse.

signal pickup_failed(reason: String)
signal golden_grabbed(amount: float)

@export var jump_velocity := 4.5
@export var mouse_sensitivity := 0.0025

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var reach_ray: RayCast3D = $Head/Camera3D/Reach

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var hovered_leaf: Leaf
var nearby: Interactable
const LOOK_DOT := 0.9  # within about 25° of where you're looking


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	reach_ray.collision_mask = 2
	reach_ray.collide_with_areas = true
	reach_ray.collide_with_bodies = false


func _unhandled_input(event: InputEvent) -> void:
	if Game.ui_open:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-89), deg_to_rad(89))
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# First click after freeing the mouse just recaptures it.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("tool_1"):
		Game.set_tool("hands")
	elif event.is_action_pressed("tool_2"):
		Game.set_tool("seeds")
	elif event.is_action_pressed("tool_3"):
		Game.set_tool("water")
	elif event.is_action_pressed("tool_next"):
		Game.cycle_tool(1)
	elif event.is_action_pressed("tool_prev"):
		Game.cycle_tool(-1)
	elif event.is_action_pressed("pick_up") and Game.tool == "hands":
		try_pick_up()  # with the seed bag or can, the garden tool reads the held button
	elif event.is_action_pressed("interact"):
		try_interact()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump") and not Game.ui_open:
		velocity.y = jump_velocity

	var input := Vector2.ZERO if Game.ui_open else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var speed := Game.economy.walk_speed()
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()

	_update_hover()
	_update_nearby()


func _update_hover() -> void:
	reach_ray.target_position = Vector3(0, 0, -Game.economy.reach())
	reach_ray.force_raycast_update()
	var hit: Leaf = null
	if Game.tool == "hands" and reach_ray.is_colliding() and reach_ray.get_collider() is Leaf:
		hit = reach_ray.get_collider()
		if hit.is_collected() or hit.claimed:
			hit = null
	if hit != hovered_leaf:
		if is_instance_valid(hovered_leaf):
			hovered_leaf.set_highlighted(false)
		hovered_leaf = hit
		if hovered_leaf:
			hovered_leaf.set_highlighted(true)


## The thing E will use: of everything in reach, the one you're looking at (handy in a bed of
## plots); if you aren't looking at any of them, the nearest.
func _update_nearby() -> void:
	var best: Interactable = null
	var best_d := INF
	var looked: Interactable = null
	var best_dot := LOOK_DOT
	var eye := camera.global_position
	var forward := -camera.global_basis.z
	for node in get_tree().get_nodes_in_group("interactables"):
		var it := node as Interactable
		var d := global_position.distance_to(it.global_position)
		if d > it.radius:
			continue
		if d < best_d:
			best = it
			best_d = d
		var dot := forward.dot((it.global_position + Vector3.UP * 0.3 - eye).normalized())
		if dot > best_dot:
			looked = it
			best_dot = dot
	nearby = looked if looked else best


func try_pick_up() -> bool:
	if not is_instance_valid(hovered_leaf):
		return false
	if hovered_leaf.kind == "golden":  # a yard event: pays out straight away, hands full or not
		golden_grabbed.emit(Game.economy.claim_golden())
		hovered_leaf.collect(camera)
		hovered_leaf = null
		return true
	if not Game.economy.can_pick_up():
		pickup_failed.emit("Hands full — dump at the bin [E]")
		return false
	var grabbed := _rake_targets(hovered_leaf)
	var space := Game.economy.carry_capacity() - Game.economy.carried
	var take := grabbed.slice(0, space)
	var clips := take.filter(func(l: Leaf): return l.kind == "clipping").size()
	Game.economy.pick_up(take.size(), clips, "meadow" if global_position.x > 19.0 else "backyard")
	for leaf in take:
		leaf.collect(camera)
	hovered_leaf = null
	return true


## The clicked leaf first, then (with the Rake) every resting leaf within the rake radius,
## nearest first, up to free carry space.
func _rake_targets(clicked: Leaf) -> Array[Leaf]:
	var out: Array[Leaf] = [clicked]
	var radius := Game.economy.rake_radius()
	if radius <= 0.0:
		return out
	var space := Game.economy.carry_capacity() - Game.economy.carried
	var center := clicked.global_position
	var near: Array[Leaf] = []
	for node in get_tree().get_nodes_in_group("leaves"):
		var leaf := node as Leaf
		if leaf != clicked and leaf.is_available() and leaf.global_position.distance_to(center) <= radius:
			near.append(leaf)
	near.sort_custom(func(a: Leaf, b: Leaf): return a.global_position.distance_squared_to(center) < b.global_position.distance_squared_to(center))
	out.append_array(near.slice(0, maxi(space - 1, 0)))
	return out


func try_interact() -> bool:
	if nearby == null:
		return false
	nearby.interact()
	return true
