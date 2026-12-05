extends "res://tests/test_case.gd"
## Bucket 5a/5c: the Meadow (opens at 100% Backyard growth), clippings and the Meadow skill-tree section.


func _close(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


func test_meadow_opens_at_full_growth() -> void:
	var e := Economy.new()
	e.add_soil(1e9)
	assert_true(not e.meadow_open(), "meadow closed at start")
	assert_eq(e.grass_patches(), 0, "no Meadow patches yet")
	assert_true(not e.is_unlocked("shears"), "Meadow nodes locked")
	e.garden.grow_all("backyard")
	assert_true(e.meadow_open(), "meadow opens when the Backyard is 100% grown")
	assert_eq(e.grass_patches(), 3, "three patches to start")
	assert_true(e.is_unlocked("shears") and e.is_unlocked("patches"), "growth opens the Meadow nodes")
	assert_true(not e.is_unlocked("chute"), "chute needs Wild Patches first")


func test_old_gate_save_keeps_the_meadow_open() -> void:
	var e := Economy.new()
	e.from_dict({"soil": 10.0, "levels": {"egg": 1, "gate": 1}})
	assert_true(e.meadow_open(), "a save that bought the Garden Gate counts as fully grown")
	var e2 := Economy.new()
	e2.from_dict({"soil": 10.0, "levels": {"egg": 1}})
	assert_true(not e2.meadow_open(), "without the gate it does not")


func test_clipping_is_worth_more_than_a_leaf() -> void:
	var e := Economy.new()
	e.garden.grow_all("backyard")
	var leaf := e.leaf_value()
	e.pick_up(2, 1)  # one leaf, one clipping
	assert_eq(e.carried_clippings, 1, "carrying one clipping")
	e.dump()
	assert_eq(e.carried_clippings, 0, "hands empty after dump")
	var earned := 0.0
	for i in 400:
		earned += e.tick(0.1, true)
	assert_eq(e.queued, 0, "both items composted")
	assert_true(_close(earned, leaf + leaf * e.clipping_mult()), "a leaf plus a clipping (got %s)" % earned)


func test_clippings_cannot_exceed_what_you_carry() -> void:
	var e := Economy.new()
	var got := e.pick_up(50, 50)
	assert_eq(got, e.carry_capacity(), "hands cap pickups")
	assert_eq(e.carried_clippings, got, "never more clippings than items held")


func test_meadow_node_effects() -> void:
	var e := Economy.new()
	var carry := e.carry_capacity()
	e.levels.deep_pockets = 2
	assert_eq(e.carry_capacity(), carry + 8, "Deep Pockets adds 4 per level")
	e.levels.barrow = 1
	assert_eq(e.carry_capacity(), (carry + 8) * 2, "Wheelbarrow doubles Deep Pockets too")
	var slots := e.bin_slots()
	e.levels.roomy = 2
	assert_eq(e.bin_slots(), slots + 2, "Roomy Heap adds bin slots")
	e.garden.grow_all("backyard")
	var regrow := e.clipping_regrow()
	e.levels.shears = 1
	assert_true(e.clipping_regrow() < regrow, "Sharp Shears speeds regrowth")
	var mult := e.clipping_mult()
	e.levels.sweet = 1
	assert_true(e.clipping_mult() > mult, "Sweet Grass raises clipping value")
	e.levels.patches = 1
	assert_eq(e.grass_patches(), 4, "More Patches adds a patch")


func test_clippings_survive_save() -> void:
	var e := Economy.new()
	e.garden.grow_all("backyard")
	e.pick_up(3, 2)
	e.add_to_bin(4, "you", 3)
	var e2 := Economy.new()
	e2.from_dict(e.to_dict())
	assert_eq(e2.carried_clippings, 2, "carried clippings saved")
	assert_true(_close(e2.queued_clippings, 3.0), "queued clippings saved")


func test_meadow_pacing_targets() -> void:
	# Guards the 5a Meadow pacing; rerun scripts/dev/run_balance.gd after retuning.
	var sim := BalanceSim.new()
	sim.run(4.0 * 3600.0, "meadow")
	var m := sim.meadow_summary()
	assert_true(m.gate_at < INF, "the sim grows the Backyard to 100%")
	var length: float = m.done_at - m.gate_at
	assert_true(length > 40.0 * 60.0 and length < 75.0 * 60.0, "Meadow lasts 40–75 min after it opens (got %s)" % NumberFormat.duration(length))
	assert_true(m.chute_at - m.gate_at > 3.0 * 60.0, "Compost Chute not bought at once (got %s)" % NumberFormat.duration(m.chute_at - m.gate_at))
	assert_true(m.max_gap < 180.0, "never more than 3 min without a Meadow purchase (got %s)" % NumberFormat.duration(m.max_gap))
	assert_true(m.moss_level >= 4, "Mossback reaches level 4–5 by the end of the Meadow (got %d)" % m.moss_level)
	assert_true(m.moss_share > 0.1 and m.moss_share < 0.45, "Mossback hauls a real but not dominant share (got %s)" % m.moss_share)
