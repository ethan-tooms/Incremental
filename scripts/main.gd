extends Node3D
## Wires the yard together.
## Dev hooks (pass after `--`):
##   --screenshot=<path>   save a frame after startup and quit
##   --smoke               play the core loop automatically, print SMOKE PASS/FAIL, quit

@onready var player: CharacterBody3D = $Player
@onready var hud: Control = $HUD/Hud
@onready var menu: Control = $HUD/UpgradeMenu
@onready var stand: Interactable = $UpgradeStand
@onready var bin: Interactable = $Bin
@onready var leaves: Node3D = $Leaves


func _ready() -> void:
	hud.player = player
	stand.opened.connect(menu.open)
	player.pickup_failed.connect(hud.toast)
	_handle_dev_args()


func _handle_dev_args() -> void:
	var args := OS.get_cmdline_user_args()
	var shot := ""
	for arg in args:
		if arg.begins_with("--screenshot="):
			shot = arg.trim_prefix("--screenshot=")
	if "--smoke" in args:
		await _smoke_test(shot)
	elif shot != "":
		await _wait_frames(30)
		_save_shot(shot)
		get_tree().quit()


func _smoke_test(shot: String) -> void:
	var e := Game.economy
	var errors: Array[String] = []
	await _wait_frames(5)

	# 1. Pick up a leaf placed right in front of the camera.
	var cam: Camera3D = player.camera
	var leaf: Leaf = leaves.spawn_at(cam.global_position + -cam.global_basis.z * 1.5 + Vector3.DOWN * 0.1)
	await _wait_physics(3)
	if player.hovered_leaf != leaf:
		errors.append("leaf in front of camera not hovered")
	player.try_pick_up()
	if e.carried != 1:
		errors.append("carried=%d after pickup, expected 1" % e.carried)

	# 2. Fill up, then confirm a full-hands pickup is refused.
	e.pick_up(99)
	var leaf2: Leaf = leaves.spawn_at(cam.global_position + -cam.global_basis.z * 1.5 + Vector3.DOWN * 0.1)
	await _wait_physics(3)
	if player.try_pick_up():
		errors.append("picked up with full hands")
	leaf2.queue_free()

	# 3. Walk to the bin and dump.
	player.global_position = bin.global_position + Vector3(0, -0.6, 1.6)
	await _wait_physics(3)
	if player.nearby != bin:
		errors.append("bin not detected as nearby")
	player.try_interact()
	if e.queued != 5 or e.carried != 0:
		errors.append("after dump queued=%d carried=%d" % [e.queued, e.carried])

	# 4. Let it rot.
	await get_tree().create_timer(e.rot_time() * 1.5).timeout
	if e.soil < 1:
		errors.append("no soil after rotting, soil=%s" % e.soil)

	# 5. Upgrade stand opens and buying works.
	e.add_soil(50)
	player.global_position = stand.global_position + Vector3(0, -0.6, 1.6)
	await _wait_physics(3)
	player.try_interact()
	if not menu.visible:
		errors.append("upgrade menu did not open")
	if not e.buy("carry") or e.carry_capacity() != 7:
		errors.append("buying carry failed")
	await _wait_frames(10)
	if shot != "":
		_save_shot(shot)
	menu.close()

	print("SMOKE PASS" if errors.is_empty() else "SMOKE FAIL:\n  " + "\n  ".join(errors))
	get_tree().quit(0 if errors.is_empty() else 1)


func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait_physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _save_shot(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)
	print("Saved screenshot to ", path)
