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
var meadow: Node3D
var garden: Node3D
var garden_tool: Node3D
var yard_events: Node3D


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
	critters.player = player
	add_child(critters)
	critters.sync()
	critters.sync_creatures()
	Game.economy.creature_leveled.connect(_on_creature_leveled)
	meadow = preload("res://scripts/world/meadow.gd").new()
	meadow.name = "Meadow"
	meadow.player = player
	add_child(meadow)
	meadow.player_entered.connect(_on_meadow_entered)
	garden = preload("res://scripts/world/garden_world.gd").new()
	garden.name = "Garden"
	add_child(garden)
	Game.economy.garden.sector_completed.connect(_on_sector_completed)
	Game.economy.find_made.connect(_on_find_made)
	yard_events = preload("res://scripts/world/yard_events_world.gd").new()
	yard_events.name = "YardEvents"
	yard_events.leaves = leaves
	add_child(yard_events)
	yard_events.announced.connect(func(text): hud.toast(text, 3.0))
	player.golden_grabbed.connect(func(amount): hud.toast("★ Golden leaf!  +%s Soil" % NumberFormat.format(amount), 2.5))
	garden_tool = preload("res://scripts/world/garden_tool.gd").new()
	garden_tool.name = "GardenTool"
	garden_tool.player = player
	add_child(garden_tool)
	garden_tool.tool_failed.connect(hud.toast)
	var held := preload("res://scripts/world/held_tool.gd").new()
	held.name = "HeldTool"
	held.garden_tool = garden_tool
	player.camera.add_child(held)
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


func _on_sector_completed(sector: String) -> void:
	var d: Dictionary = Garden.SECTORS[sector]
	var g := Game.economy.garden
	var bonus := Garden.SECTOR_BONUS * pow(Garden.SECTOR_BONUS_GROWTH, g.completed.size() - 1)
	if Game.economy.meadow_open():
		hud.toast("★ The Backyard is 100%% grown!  +%s Soil\nThe garden gate swings open: the Meadow awaits." % NumberFormat.format(bonus), 5.0)
	else:
		hud.toast("★ %s grown!  +%s Soil\n%s" % [d.name, NumberFormat.format(bonus), d.perk], 3.5)
	Game.save_game()


## A find turned up while gathering (Bucket 5d).
func _on_find_made(id: String, is_new: bool) -> void:
	var it := Finds.item(id)
	var set_id := Finds.set_of(id)
	var found := Game.economy.found
	if not is_new:
		hud.toast("Another %s: traded for %d seeds" % [it.name, Economy.DUPLICATE_SEEDS], 2.0)
		return
	var n := Finds.count_in(found, set_id)
	var total: int = Finds.SETS[set_id].items.size()
	if n == total:
		hud.toast("★ Found a %s! %s complete!\nSoil +%d%% for the set. See the Collection Book (Tab)." % [
			it.name, Finds.SETS[set_id].name, roundi(Finds.PER_SET * 100.0)], 4.0)
	else:
		hud.toast("★ Found a %s!  (%d/%d %s)  Soil +%d%%\n%s" % [it.name, n, total, Finds.SETS[set_id].name,
			roundi(Finds.PER_FIND * 100.0), it.desc], 3.0)
	Game.save_game()


## D40: the Egg hatches the first time you step into the Meadow; the Mossback runs to you.
func _on_meadow_entered() -> void:
	var e := Game.economy
	if not e.egg_ready_to_hatch():
		return
	var at: Vector3 = bin.hatch_egg()
	e.hatch("mossback")
	critters.sync_creatures(at)
	hud.toast("The Egg hatched! A Mossback is running to find you.\nWalk up to it with a load and press E to hand it over.", 4.0)
	Game.save_game()


func _on_creature_leveled(i: int, level: int) -> void:
	var c: Dictionary = Game.economy.creatures[i]
	hud.toast("%s reached level %d! It now carries %d." % [Creatures.species_name(c.species), level,
		Game.economy.creature_capacity(i)], 2.0)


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

	# 12. Buying everything ends with the Mystery Egg by the bin (the Backyard fully grown
	# opens the Meadow part of the tree too).
	e.garden.grow_all("backyard")
	meadow.sync(false)
	e.add_soil(1e12)
	for pass_i in Upgrades.ORDER.size():
		for id in Upgrades.ORDER:
			while e.buy(id):
				pass
	e.from_dict({"soil": e.soil, "queued": 400, "levels": e.levels, "garden": e.garden.to_dict()})  # fill the bin for the screenshot
	await _wait_frames(40)
	if e.slot_progress.size() != e.bin_slots() or e.bin_slots() != 8:
		errors.append("expected 8 leaves rotting side by side, got %d" % e.slot_progress.size())
	if e.levels.egg != 1 or bin._egg == null:
		errors.append("Mystery Egg missing")
	if shot != "":
		player.global_position = bin.global_position + Vector3(2.5, 0.0, 3.5)
		player.look_at(bin.global_position + Vector3(1.3, 0.9, 0.4))
		player.rotation.x = 0
		player.head.rotation.x = -0.35
		await _wait_frames(5)
		_save_shot(shot.get_basename() + "_egg.png")
		player.global_position = Vector3(-5.0, 1.0, 4.0)
		_look_at_point(Vector3(-12.0, 2.4, 12.0))
		await _wait_frames(5)
		_save_shot(shot.get_basename() + "_oak.png")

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

	# 15. The tree pans and zooms: Show all fits every node, the Meadow jump centres on it.
	menu.fit_all()
	await _wait_frames(30)
	if menu.zoom >= 1.0:
		errors.append("Show all did not zoom out (zoom %s)" % menu.zoom)
	if shot != "":
		_save_shot(shot.get_basename() + "_tree_all.png")
	menu.center_on(menu.branch_center("meadow"), 1.0, false)
	await _wait_frames(5)
	if shot != "":
		_save_shot(shot.get_basename() + "_tree_meadow.png")
	menu.close()

	# 16. Backyard 100% grown opens the gate: walk through, pick a clipping, send it down the Compost Chute.
	if not meadow._gate_shape.disabled:
		errors.append("Garden Gate still blocks the way")
	if meadow.patches.size() != e.grass_patches() or meadow.chute == null:
		errors.append("Meadow world out of sync: %d patches (want %d), chute %s" % [meadow.patches.size(), e.grass_patches(), meadow.chute])
	e.from_dict({"soil": e.soil, "levels": e.levels, "garden": e.garden.to_dict()})  # empty hands and bin
	player.global_position = Vector3(15, 1, 0)
	player.rotation = Vector3(0, -PI / 2, 0)  # facing the gate (+x)
	player.head.rotation = Vector3.ZERO
	await _wait_physics(3)
	Input.action_press("move_forward")
	for i in 240:  # up to 4 s of walking
		await get_tree().physics_frame
		if player.global_position.x > 21.0:
			break
	Input.action_release("move_forward")
	if player.global_position.x <= 21.0:
		errors.append("could not walk through the open gate (x = %.1f)" % player.global_position.x)
	await _wait_frames(2)
	if not meadow.entered:
		errors.append("Meadow did not notice the player walking in")
	var clip_aim := cam.global_position + -cam.global_basis.z * 1.5 + Vector3.DOWN * 0.1
	var clip := Leaf.new().make_clipping()
	meadow.add_child(clip)
	clip.global_position = clip_aim
	await _wait_physics(3)
	player.try_pick_up()
	if e.carried_clippings < 1:
		errors.append("did not pick up a clipping (carrying %d, %d clippings)" % [e.carried, e.carried_clippings])
	if shot != "":
		player.global_position = Vector3(21, 1, 6)
		player.look_at(Vector3(32, 1, -2))
		player.rotation.x = 0
		player.head.rotation.x = -0.2
		await _wait_frames(10)
		_save_shot(shot.get_basename() + "_meadow.png")
	if meadow.chute != null:
		player.global_position = meadow.chute.global_position + Vector3(0, 1, 1.4)
		player.rotation = Vector3.ZERO
		await _wait_physics(5)
		var had := e.carried
		player.try_interact()
		if e.carried != 0 or e.queued < had or e.queued_clippings < 1.0:
			errors.append("Compost Chute did not send the load (carried %d, queued %d)" % [e.carried, e.queued])
	if shot != "":
		player.global_position = Vector3(10, 1, 3)
		player.look_at(Vector3(25, 1, -1))
		player.rotation.x = 0
		player.head.rotation.x = -0.1
		await _wait_frames(10)
		_save_shot(shot.get_basename() + "_gate.png")

	# 17. Walking into the Meadow hatched the Egg; hand the Mossback a load, it hauls it and levels up.
	if e.creatures.size() != 1 or critters.creatures.size() != 1:
		errors.append("Egg did not hatch a Mossback (%d creatures, %d in the world)" % [e.creatures.size(), critters.creatures.size()])
	elif bin._egg != null:
		errors.append("the Egg is still by the bin after hatching")
	else:
		var moss: Mossback = critters.creatures[0]
		e.creatures[0].xp = Creatures.SPECIES.mossback.xp_for_level[1] - 1.0  # one delivery from level 2
		e.pick_up(40, 10)
		player.global_position = Vector3(30, 1, 6)
		player.rotation = Vector3(0, PI, 0)  # facing +z, towards the Mossback
		player.head.rotation = Vector3.ZERO
		moss.global_position = Vector3(30, 0, 7.5)
		moss.state = Mossback.State.FOLLOW
		await _wait_physics(3)
		if player.nearby != moss:
			errors.append("Mossback is not the nearby interactable (%s)" % player.nearby)
		if shot != "":
			player.head.rotation.x = -0.45
			await _wait_frames(5)
			_save_shot(shot.get_basename() + "_mossback.png")
		player.try_interact()
		var given: int = e.creatures[0].carrying
		if given != e.creature_capacity(0) or moss.state != Mossback.State.TO_BIN:
			errors.append("hand-over failed: Mossback carrying %d, state %d" % [given, moss.state])
		Engine.time_scale = 4.0
		for i in 60:  # up to ~60 game seconds
			await get_tree().create_timer(1.0).timeout
			if moss.state == Mossback.State.FOLLOW:
				break
		Engine.time_scale = 1.0
		if e.stats.leaves_by.mossback < given:
			errors.append("Mossback did not deliver its load (credited %d)" % e.stats.leaves_by.mossback)
		if e.creatures[0].level != 2:
			errors.append("Mossback did not reach level 2 (level %d)" % e.creatures[0].level)
		if moss.state != Mossback.State.FOLLOW or moss.global_position.distance_to(player.global_position) > 5.0:
			errors.append("Mossback did not come back to you (state %d, %.1f m away)" % [moss.state, moss.global_position.distance_to(player.global_position)])

	# 18. Creatures page: Q from the Stats page.
	menu.open()
	menu.show_page("stats")
	Input.parse_input_event(q)
	await _wait_frames(5)
	if menu.page != "creatures":
		errors.append("Q did not move from Stats to Creatures")
	if shot != "":
		_save_shot(shot.get_basename() + "_creatures.png")
	menu.show_page("tree")
	menu.close()

	# 19. Garden: buy a seed bag, fill the can, sow a patch of ground, water it, watch it grow.
	e.from_dict({"soil": e.soil, "levels": e.levels, "creatures": e.creatures})  # a fresh, bare yard
	var g := e.garden
	var gw: Node3D = garden
	for st in [[gw.bench, "bench"], [gw.barrel, "barrel"]]:
		var target: Node3D = st[0]
		player.global_position = target.global_position + Vector3(0.3, 1, 1.0)
		await _wait_physics(2)
		_look_at_point(target.global_position + Vector3.UP * 0.3)
		await _wait_physics(2)
		if player.nearby != target:
			errors.append("garden step '%s': nearby is %s, not %s" % [st[1], player.nearby, target])
		player.try_interact()
	if g.seeds != Garden.BAG_SIZE or g.water != g.water_capacity():
		errors.append("bench/barrel failed: %d seeds, water %d/%d" % [g.seeds, g.water, g.water_capacity()])
	var spot := Garden.sector_center("flower")
	player.global_position = spot + Vector3(0, 1, 3)
	await _wait_physics(2)
	_look_at_point(spot)
	await _wait_frames(2)
	var key2 := InputEventKey.new()  # the hotbar: 2 picks the seed bag
	key2.physical_keycode = KEY_2
	key2.pressed = true
	Input.parse_input_event(key2)
	await _wait_frames(2)
	if Game.tool != "seeds":
		errors.append("key 2 did not pick the seed bag (holding %s)" % Game.tool)
	if not garden_tool.has_aim:
		errors.append("the garden tool has no aim on the ground")
	garden_tool.force_use = true
	await _wait_frames(90)
	var sown := g.count(Garden.Cell.SOWN)
	if sown == 0:
		errors.append("holding the seed bag sowed nothing")
	Game.cycle_tool(1)  # the mouse wheel: on to the watering can
	await _wait_frames(90)
	garden_tool.force_use = false
	if g.count(Garden.Cell.GROWING) == 0:
		errors.append("the watering can watered nothing (%d sown)" % sown)
	var bonus_before := e.garden_bonus_total
	e.tick(Garden.GROW_TIME + 1.0)
	if g.count(Garden.Cell.GROWN) == 0:
		errors.append("watered ground did not grow")
	if e.garden_bonus_total - bonus_before < Garden.SQUARE_BONUS:
		errors.append("no Soil bonus for grown squares")
	if g.growth("backyard") <= 0.0:
		errors.append("Backyard growth did not go up")
	if shot != "":  # a patch at mixed stages for the picture
		g.seeds += 30
		Game.set_tool("seeds")
		_look_at_point(spot + Vector3(2.0, 0, 0))
		garden_tool.force_use = true
		await _wait_frames(40)
		garden_tool.force_use = false
		_look_at_point(spot + Vector3(-2.0, 0, 1.0))
		g.seeds += 30
		garden_tool.force_use = true
		await _wait_frames(40)
		Game.set_tool("water")
		g.refill()
		await _wait_frames(30)
		garden_tool.force_use = false
		e.tick(Garden.GROW_TIME * 0.5)
		player.global_position = spot + Vector3(0, 1, 5.5)
		player.rotation = Vector3.ZERO
		player.head.rotation.x = -0.55
		await _wait_frames(30)
		_save_shot(shot.get_basename() + "_garden.png")
	# Finishing a sector: fills the last 2%, pays a bonus, gives its perk and its landmark.
	var leaf_before := e.leaf_value()
	g.seeds += Garden.sector_size()
	g.water = 0
	g.sow(Garden.sector_cells("flower"))
	g.water_capacity_value = 10000
	g.refill()
	var cells := Garden.sector_cells("flower")
	g.water_cells(cells.slice(0, int(cells.size() * 0.985)))
	e.tick(Garden.GROW_TIME + 1.0)
	if not g.is_complete("flower") or g.sector_progress("flower") < 1.0:
		errors.append("Flower Patch did not complete (%.3f)" % g.sector_progress("flower"))
	if e.leaf_value() <= leaf_before:
		errors.append("Flower Patch perk missing")
	await _wait_frames(2)
	if not gw._landmarks.has("flower"):
		errors.append("Flower Patch landmark missing")
	e._sync_garden()

	# 20. Map page: Q from the Creatures page.
	menu.open()
	menu.show_page("creatures")
	Input.parse_input_event(q)
	await _wait_frames(5)
	if menu.page != "map":
		errors.append("Q did not move from Creatures to Map")
	if shot != "":
		_save_shot(shot.get_basename() + "_map.png")
	menu.show_page("tree")
	menu.close()

	# 21. Streaks and finds: quick pickups build a streak that pays out at the bin; a find goes
	# in the Collection Book, and a duplicate is traded for seeds.
	Game.set_tool("hands")
	e.from_dict({"soil": e.soil, "levels": e.levels, "creatures": e.creatures, "garden": e.garden.to_dict()})
	for k in 6:
		e.pick_up(1)
	await _wait_frames(2)
	if e.streak < 6:
		errors.append("six quick pickups made a streak of %d" % e.streak)
	if shot != "":
		_save_shot(shot.get_basename() + "_streak.png")
	var streak_before := e.streak_bonus_total
	e.dump()
	if e.streak_bonus_total <= streak_before:
		errors.append("the streak bonus was not paid at the bin")
	var seeds_before := e.garden.seeds
	e.add_find("snail_shell")
	e.add_find("snail_shell")
	e.add_find("clover")
	if not e.found.has("snail_shell") or e.garden.seeds != seeds_before + Economy.DUPLICATE_SEEDS:
		errors.append("finds: %s, seeds %d -> %d" % [e.found.keys(), seeds_before, e.garden.seeds])
	menu.open()
	menu.show_page("map")
	Input.parse_input_event(q)
	await _wait_frames(5)
	if menu.page != "book":
		errors.append("Q did not move from Map to the Collection Book")
	if shot != "":
		_save_shot(shot.get_basename() + "_book.png")
	menu.show_page("tree")
	menu.close()

	# 22. Yard events: a golden leaf (with its beam) pays Soil when grabbed, a gust blows extra
	# leaves in, and the hedgehog visitor gives a gift on E.
	var gold_spot := Vector3(1.5, 0, 1.0)
	player.global_position = Vector3(1.5, 1, 9)
	var gold: Leaf = yard_events.spawn_golden(gold_spot)
	for i in 400:
		if gold.is_resting():
			break
		await _wait_physics(1)
	_look_at_point(gold_spot + Vector3.UP * 2.5)
	await _wait_frames(3)
	if shot != "":
		_save_shot(shot.get_basename() + "_golden.png")
	player.global_position = gold_spot + Vector3(0, 1, 1.4)
	_look_at_point(gold.global_position)
	await _wait_physics(3)
	var soil_before := e.soil
	var golden_before: int = e.stats.get("golden_leaves", 0)
	if player.hovered_leaf != gold or not player.try_pick_up():
		errors.append("could not grab the golden leaf (resting %s)" % gold.is_resting())
	elif e.soil <= soil_before or e.stats.golden_leaves != golden_before + 1:
		errors.append("the golden leaf paid nothing")
	var leaf_count := get_tree().get_nodes_in_group("leaves").size()
	e.events.start("gust")
	await get_tree().create_timer(2.2).timeout
	var blown := get_tree().get_nodes_in_group("leaves").size() - leaf_count
	if blown < YardEvents.GUST_LEAVES / 2:  # critters may grab a few straight away
		errors.append("the gust blew in only %d leaves" % blown)
	e.events.start("visitor")
	await _wait_frames(2)
	var hog: Interactable = yard_events.visitor
	if not is_instance_valid(hog):
		errors.append("no hedgehog visitor")
	else:
		var side := hog.global_position + Vector3(1.0, 1.0, 1.0)
		player.global_position = side
		_look_at_point(hog.global_position + Vector3.UP * 0.2)
		await _wait_physics(3)
		if shot != "":
			_save_shot(shot.get_basename() + "_hedgehog.png")
		if player.nearby != hog:
			errors.append("the hedgehog is not nearby")
		else:
			player.try_interact()
			if not hog._gifted:
				errors.append("the hedgehog gave no gift")
	Game.delete_save()

	print("SMOKE PASS" if errors.is_empty() else "SMOKE FAIL:\n  " + "\n  ".join(errors))
	get_tree().quit(0 if errors.is_empty() else 1)


## Turns the player (body yaw + head pitch) to look at `point`.
func _look_at_point(point: Vector3) -> void:
	var eye: Vector3 = player.camera.global_position
	var d := point - eye
	player.rotation = Vector3(0, atan2(-d.x, -d.z), 0)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait_physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _save_shot(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)
	print("Saved screenshot to ", path)
