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

var away_panel: Control


func _ready() -> void:
	hud.player = player
	stand.opened.connect(menu.open)
	player.pickup_failed.connect(hud.toast)
	Game.save_problem.connect(hud.toast)
	Game.player = player
	_apply_player_state(Game.loaded_player_state)
	away_panel = preload("res://scripts/ui/away_panel.gd").new()
	away_panel.name = "AwayPanel"
	$HUD.add_child(away_panel)
	_handle_dev_args()


## Puts the player back where the save says, ignoring anything outside the yard.
func _apply_player_state(state: Dictionary) -> void:
	var pos: Variant = state.get("pos")
	if not (pos is Array and pos.size() == 3):
		return
	var v := Vector3(Economy._num(pos[0]), Economy._num(pos[1]), Economy._num(pos[2]))
	if absf(v.x) > 30.0 or absf(v.z) > 30.0 or v.y < -1.0 or v.y > 10.0:
		return
	player.global_position = v
	player.rotation.y = Economy._num(state.get("yaw", 0.0))
	player.head.rotation.x = clampf(Economy._num(state.get("pitch", 0.0)), deg_to_rad(-89), deg_to_rad(89))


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
	menu.close()

	# 6. Save, wipe everything, load: every value comes back.
	e.pick_up(3)
	e.queued = 4
	e.rot_progress = 0.25
	var before := e.to_dict()
	var pos_before := player.global_position
	if Game.save_game() != OK:
		errors.append("save_game failed")
	e.from_dict({})
	player.global_position = Vector3(0, 1, 5)
	if e.soil != 0.0 or e.levels.carry != 0:
		errors.append("wipe didn't reset economy")
	Game.load_game()
	_apply_player_state(Game.loaded_player_state)
	var after := e.to_dict()
	for key in ["carried", "queued", "levels"]:
		if str(after[key]) != str(before[key]):
			errors.append("%s after load = %s, expected %s" % [key, after[key], before[key]])
	if absf(after.soil - before.soil) > 0.01:
		errors.append("soil after load = %s, expected %s" % [after.soil, before.soil])
	if player.global_position.distance_to(pos_before) > 0.05:
		errors.append("player position not restored")

	# 7. Offline progress: 20 leaves in the bin, saved 10 minutes ago, then reload.
	e.from_dict({"soil": 5.0, "queued": 20, "levels": e.levels})
	var t := Game.now()
	Game.save_game(t - 600.0)
	var report := Game.load_game(t)
	if report.get("leaves", 0) != 20 or absf(report.get("soil", 0.0) - 20.0) > 0.001:
		errors.append("offline report wrong: %s" % report)
	if absf(e.soil - 25.0) > 0.001 or e.queued != 0:
		errors.append("after offline soil=%s queued=%d, expected 25 / 0" % [e.soil, e.queued])
	await _wait_frames(10)
	if not away_panel.visible:
		errors.append("away panel did not show")
	if shot != "":
		_save_shot(shot)
	away_panel.close()

	# 8. A short absence (under a minute) doesn't pop the panel.
	e.from_dict({"queued": 3, "levels": e.levels})
	t = Game.now()
	Game.save_game(t - 20.0)
	Game.load_game(t)
	await _wait_frames(3)
	if away_panel.visible:
		errors.append("away panel showed for a 20 s absence")
	Game.delete_save()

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
