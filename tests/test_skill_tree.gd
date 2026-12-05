extends "res://tests/test_case.gd"


func test_tree_data_is_consistent() -> void:
	var seen_grid := {}
	for id in Upgrades.ORDER:
		var d: Dictionary = Upgrades.DEFS[id]
		assert_true(d.branch in Upgrades.BRANCHES, "%s has a known branch" % id)
		for req in d.requires:
			assert_true(Upgrades.DEFS.has(req), "%s requires a real node (%s)" % [id, req])
		assert_true(not seen_grid.has(d.grid), "%s has its own spot on the tree" % id)
		seen_grid[d.grid] = id
		if Upgrades.is_keystone(id):
			assert_eq(int(d.max_level), 1, "%s keystone bought once" % id)
	assert_eq(Upgrades.ORDER.size(), Upgrades.DEFS.size(), "ORDER lists every node")


func test_every_node_is_reachable() -> void:
	# Buying everything in ORDER repeatedly must eventually unlock every node (no cycles).
	var e := Economy.new()
	e.add_soil(1e30)
	e.garden.grow_all("backyard")  # the Meadow part of the tree opens at 100% growth
	for pass_i in Upgrades.ORDER.size():
		for id in Upgrades.ORDER:
			while e.buy(id):
				pass
	for id in Upgrades.ORDER:
		assert_true(Upgrades.is_maxed(id, e.levels[id]), "%s maxed" % id)


func test_unlock_rule() -> void:
	var e := Economy.new()
	e.add_soil(1e9)
	assert_true(not e.is_unlocked("reach"), "Long Arms locked at start")
	assert_true(not e.buy("reach"), "can't buy locked node")
	assert_true(e.buy("carry"), "root node buyable")
	assert_true(e.is_unlocked("reach"), "Long Arms unlocked by Bigger Pockets")
	assert_true(not e.is_unlocked("egg"), "egg locked")
	e.levels.barrow = 1
	assert_true(not e.is_unlocked("egg"), "egg needs both parents")
	e.levels.worms = 1
	assert_true(e.is_unlocked("egg"), "egg unlocked")


func test_keystone_effects() -> void:
	var e := Economy.new()
	assert_eq(e.rake_radius(), 0.0, "no rake at start")
	e.levels.rake = 1
	assert_eq(e.rake_radius(), 2.0, "rake radius")
	e.levels.rake_radius = 2
	assert_eq(e.rake_radius(), 3.0, "wider rake")
	assert_eq(e.carry_capacity(), 5, "carry before barrow")
	e.levels.barrow = 1
	assert_eq(e.carry_capacity(), 10, "barrow doubles carry")
	e.levels.yield = 2
	assert_eq(e.leaf_value(), 2.0, "rich soil")
	e.levels.worms = 1
	assert_eq(e.leaf_value(), 4.0, "worm bin doubles")


func test_small_effects() -> void:
	var e := Economy.new()
	e.levels.speed = 1
	assert_true(absf(e.walk_speed() - 5.4) < 1e-6, "quick feet +8%")
	e.levels.shake = 2
	assert_true(e.spawn_interval() < 0.45, "leaves fall faster")
	assert_eq(e.max_leaves(), 86, "more leaves on the ground")


func test_turn_the_heap() -> void:
	var e := Economy.new()
	e.queued = 100
	assert_true(not e.stir(), "can't stir without the keystone")
	e.levels.stir = 1
	assert_true(e.stir(), "stirred")
	assert_true(not e.stir(), "can't stir again while active")
	e.tick(Upgrades.STIR_DURATION)  # 10 s at 3× speed, 2 s per leaf -> 15 leaves
	assert_eq(e.soil, 15.0, "3× rot while stirred")
	assert_true(not e.is_stirred(), "stir ended")
	assert_true(not e.can_stir(), "cooling down")
	e.tick(Upgrades.STIR_COOLDOWN)
	assert_true(e.can_stir(), "ready again after cooldown")


func test_seconds_to_afford() -> void:
	var e := Economy.new()
	assert_eq(e.seconds_to_afford("carry"), INF, "not earning yet")
	e.soil_per_sec = 2.0
	e.add_soil(4)
	assert_eq(e.seconds_to_afford("carry"), 2.0, "(8 - 4) / 2")
	e.add_soil(10)
	assert_eq(e.seconds_to_afford("carry"), 0.0, "affordable now")


func test_bucket3_save_loads_into_tree() -> void:
	var v1 := {"version": 1, "saved_at": 0, "economy": {"soil": 50, "carried": 2, "queued": 3,
		"rot_progress": 0.1, "levels": {"carry": 3, "reach": 2, "rot": 1, "bin": 1}}}
	var r := SaveGame.parse(JSON.stringify(v1))
	assert_true(r.ok, "old save parses")
	var e := Economy.new()
	e.from_dict(r.data.economy)
	assert_eq(e.levels.carry, 3, "carry kept")
	assert_eq(e.levels.reach, 2, "reach kept")
	assert_eq(e.levels.bin, 1, "bin kept")
	assert_eq(e.levels.rake, 0, "new nodes start at 0")
	assert_eq(e.carry_capacity(), 11, "capacity from old level")


func test_format_value() -> void:
	assert_eq(Upgrades.format_value("carry", 1), "7 leaves")
	assert_eq(Upgrades.format_value("reach", 0), "3.00 m")
	assert_eq(Upgrades.format_value("rot", 0), "2.00 s per leaf")


func test_backyard_pacing_targets() -> void:
	# Guards the D-decision C pacing; rerun scripts/dev/run_balance.gd after retuning.
	var sim := BalanceSim.new()
	sim.run()
	var s := sim.summary()
	assert_true(s.first_buy < 30.0, "first buy under 30 s (got %s)" % s.first_buy)
	assert_true(s.max_gap < 180.0, "never more than 3 min without a purchase (got %s)" % s.max_gap)
	assert_true(s.egg_at > 35.0 * 60.0 and s.egg_at < 60.0 * 60.0, "egg in 35–60 min (got %s)" % NumberFormat.duration(s.egg_at))
	assert_eq(s.keystones.size(), 8, "all eight Backyard keystones bought (with the Sprinkler and Gathering Streak)")
	assert_true(s.critter_share > 0.2 and s.critter_share < 0.4, "critters earn 20–40%% of Soil by the Egg (got %s)" % s.critter_share)
