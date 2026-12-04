extends CharacterBody3D
## First-person controller and hands.
## WASD/arrows move, mouse looks, Space jumps, left-click picks up, E interacts, Esc frees the mouse.

signal pickup_failed(reason: String)

@export var walk_speed := 5.0
@export var jump_velocity := 4.5
@export var mouse_sensitivity := 0.0025

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var reach_ray: RayCast3D = $Head/Camera3D/Reach

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var hovered_leaf: Leaf
var nearby: Interactable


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
	elif event.is_action_pressed("pick_up"):
		try_pick_up()
	elif event.is_action_pressed("interact"):
		try_interact()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump") and not Game.ui_open:
		velocity.y = jump_velocity

	var input := Vector2.ZERO if Game.ui_open else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	move_and_slide()

	_update_hover()
	_update_nearby()


func _update_hover() -> void:
	reach_ray.target_position = Vector3(0, 0, -Game.economy.reach())
	reach_ray.force_raycast_update()
	var hit: Leaf = null
	if reach_ray.is_colliding() and reach_ray.get_collider() is Leaf:
		hit = reach_ray.get_collider()
		if hit.is_collected():
			hit = null
	if hit != hovered_leaf:
		if is_instance_valid(hovered_leaf):
			hovered_leaf.set_highlighted(false)
		hovered_leaf = hit
		if hovered_leaf:
			hovered_leaf.set_highlighted(true)


func _update_nearby() -> void:
	var best: Interactable = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("interactables"):
		var it := node as Interactable
		var d := global_position.distance_to(it.global_position)
		if d <= it.radius and d < best_d:
			best = it
			best_d = d
	nearby = best


func try_pick_up() -> bool:
	if not is_instance_valid(hovered_leaf):
		return false
	if not Game.economy.can_pick_up():
		pickup_failed.emit("Hands full — dump at the bin [E]")
		return false
	Game.economy.pick_up(1)
	hovered_leaf.collect(camera)
	hovered_leaf = null
	return true


func try_interact() -> bool:
	if nearby == null:
		return false
	nearby.interact()
	return true
