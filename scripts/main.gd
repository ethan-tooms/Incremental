extends Node3D
## Wires the yard together.
## Dev hooks (pass after `--`):
##   --screenshot=<path>   save a frame after startup and quit
##   --smoke               play the core loop automatically, print SMOKE PASS/FAIL, quit

@onready var player: CharacterBody3D = $Player
@onready var hud: Control = $HUD/Hud
@onready var menu: Control = $HUD/SkillTree
@onready var stand: Interactable = $UpgradeStand
@onready var bin: Interactable = $Bin
@onready var leaves: Node3D = $Leaves

var away_panel: Control
var critters: Node3D


func _ready() -> void:
	hud.player = player
	stand.opened.connect(menu.open)
	player.pickup_failed.connect(hud.toast)
	Game.save_problem.connect(hud.toast)
	menu.bought.connect(_on_node_bought)
	Game.player = player
	_apply_player_state(Game.loaded_player_state)
	critters = preload("res://scripts/world/critters.gd").new()
	critters.name = "Critters"
	critters.bin = bin
	add_child(critters)
	critters.sync()
	away_panel = preload("res://scripts/ui/away_panel.gd").new()
	away_panel.name = "AwayPanel"
	$HUD.add_child(away_panel)
	_handle_dev_args()


## Keystones get a toast explaining what changed.
func _on_node_bought(id: String) -> void:
	match id:
		"rake": hud.toast("★ Rake! Click a leaf to grab every leaf near it.")
		"barrow": hud.toast("★ Wheelbarrow! You can carry twice as much.")
		"stir": hud.toast("★ Turn the Heap! Press E at the bin with empty hands.")
		"worms": hud.toast("★ Worm Bin! Every leaf now makes double Soil.")
		"egg": hud.toast("★ A strange egg appeared by the bin… it will hatch soon.")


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
	e.slot_progress.assign([0.25])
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

	# 9. Tab opens the skill tree; buying follows the unlock rule.
	e.from_dict({"soil": 1e6})
	var tab := InputEventAction.new()
	tab.action = "open_tree"
	tab.pressed = true
	Input.parse_input_event(tab)
	await _wait_frames(3)
	if not menu.visible:
		errors.append("Tab did not open the skill tree")
	menu._try_buy("rake")
	if e.levels.rake != 0:
		errors.append("bought Rake while locked")
	for id in ["carry", "reach", "rake", "rot", "bin", "stir"]:
		menu._try_buy(id)
	if e.levels.rake != 1 or e.levels.stir != 1:
		errors.append("tree path purchase failed: %s" % e.levels)
	await _wait_frames(10)
	if shot != "":
		_save_shot(shot.get_basename() + "_tree.png")
	var tab_up := InputEventAction.new()
	tab_up.action = "open_tree"
	tab_up.pressed = false
	Input.parse_input_event(tab_up)
	Input.parse_input_event(tab)
	await _wait_frames(3)
	if menu.visible:
		errors.append("Tab did not close the skill tree")

	# 10. The Rake grabs a whole cluster with one click.
	player.global_position = Vector3(0, 1, 6)
	player.rotation = Vector3.ZERO
	player.head.rotation = Vector3.ZERO
	await _wait_physics(3)
	var aim := cam.global_position + -cam.global_basis.z * 1.5 + Vector3.DOWN * 0.1
	var cluster: Array[Leaf] = [leaves.spawn_at(aim)]
	for off in [Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0.3), Vector3(0, 0, 0.8)]:
		cluster.append(leaves.spawn_at(aim + off))
	await _wait_physics(3)
	var held := e.carried
	player.try_pick_up()
	if e.carried - held < 4:
		errors.append("rake grabbed %d leaves, expected at least 4" % (e.carried - held))

	# 11. Turn the Heap at the bin with empty hands.
	player.global_position = bin.global_position + Vector3(0, -0.6, 1.6)
	await _wait_physics(3)
	player.try_interact()  # dump
	player.try_interact()  # stir
	if not e.is_stirred():
		errors.append("heap not stirred")

	# 12. Buying everything ends with the Mystery Egg by the bin.
	e.add_soil(1e12)
	for pass_i in Upgrades.ORDER.size():
		for id in Upgrades.ORDER:
			while e.buy(id):
				pass
	e.from_dict({"soil": e.soil, "queued": 400, "levels": e.levels})  # fill the bin for the screenshot
	await _wait_frames(40)
	if e.slot_progress.size() != 4:
		errors.append("expected 4 leaves rotting side by side, got %d" % e.slot_progress.size())
	if e.levels.egg != 1 or bin._egg == null:
		errors.append("Mystery Egg missing")
	if shot != "":
		player.global_position = bin.global_position + Vector3(2.5, 0.0, 3.5)
		player.look_at(bin.global_position + Vector3(1.3, 0.9, 0.4))
		player.rotation.x = 0
		player.head.rotation.x = -0.35
		await _wait_frames(5)
		_save_shot(shot.get_basename() + "_egg.png")

	# 13. Critters: the tree spawned them, and they really deliver leaves to the bin.
	if critters.bugs.size() != e.mulchbug_count() or critters.burrows.size() != e.wiggler_count():
		errors.append("critters %d/%d bugs, %d/%d burrows" % [critters.bugs.size(), e.mulchbug_count(), critters.burrows.size(), e.wiggler_count()])
	var bug_before: int = e.stats.leaves_by.mulchbug
	var wig_before: int = e.stats.leaves_by.wiggler
	var burrow: Node3D = critters.burrows[0]
	leaves.spawn_at(burrow.global_position + Vector3(1.0, Leaf.GROUND_Y, 0.5))
	Engine.time_scale = 4.0
	for i in 40:  # up to ~40 game seconds
		await get_tree().create_timer(1.0).timeout
		if e.stats.leaves_by.mulchbug > bug_before and e.stats.leaves_by.wiggler > wig_before:
			break
	Engine.time_scale = 1.0
	if e.stats.leaves_by.mulchbug <= bug_before:
		errors.append("no Mulchbug delivered a leaf")
	if e.stats.leaves_by.wiggler <= wig_before:
		errors.append("no Wiggler pulled a leaf")
	if shot != "":
		player.global_position = Vector3(0, 4, 9)
		player.rotation = Vector3.ZERO
		player.head.rotation.x = -0.45
		await _wait_frames(5)
		_save_shot(shot.get_basename() + "_critters.png")

	# 14. Stats page: Q switches pages inside the Tab menu.
	menu.open()
	var q := InputEventKey.new()
	q.physical_keycode = KEY_Q
	q.pressed = true
	Input.parse_input_event(q)
	await _wait_frames(5)
	if menu.page != "stats":
		errors.append("Q did not switch to the Stats page")
	if shot != "":
		_save_shot(shot.get_basename() + "_stats.png")
	menu.show_page("tree")
	menu.close()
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
