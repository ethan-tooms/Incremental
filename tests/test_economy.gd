extends "res://tests/test_case.gd"


func test_starting_values() -> void:
	var e := Economy.new()
	assert_eq(e.soil, 0.0, "soil")
	assert_eq(e.carry_capacity(), 5, "capacity")
	assert_eq(e.bin_slots(), 1, "slots")


func test_pick_up_respects_capacity() -> void:
	var e := Economy.new()
	assert_eq(e.pick_up(3), 3, "first pickup")
	assert_eq(e.pick_up(10), 2, "only 2 more fit")
	assert_true(not e.can_pick_up(), "full")
	assert_eq(e.pick_up(), 0, "nothing fits")


func test_dump_moves_hands_to_queue() -> void:
	var e := Economy.new()
	e.pick_up(4)
	assert_eq(e.dump(), 4, "dumped")
	assert_eq(e.carried, 0, "hands empty")
	assert_eq(e.queued, 4, "queued")
	assert_eq(e.dump(), 0, "empty dump")


func test_rotting_turns_leaves_into_soil() -> void:
	var e := Economy.new()
	e.pick_up(3)
	e.dump()
	var t := e.rot_time()
	e.tick(t * 0.5)
	assert_eq(e.soil, 0.0, "half a leaf: nothing yet")
	e.tick(t * 0.5 + 0.0001)
	assert_eq(e.soil, 1.0, "one leaf done")
	e.tick(t * 10)
	assert_eq(e.soil, 3.0, "can't earn more than queued")
	assert_eq(e.queued, 0, "queue empty")
	assert_true(e.slot_progress.is_empty(), "no leaves rotting")


func test_extra_slots_rot_in_parallel() -> void:
	var e := Economy.new()
	e.levels.bin = 1
	e.pick_up(4)
	e.dump()
	e.tick(e.rot_time() + 0.0001)
	assert_eq(e.soil, 2.0, "two slots → two leaves per rot_time")


func test_buying_upgrades() -> void:
	var e := Economy.new()
	assert_true(not e.buy("carry"), "can't afford")
	e.add_soil(100)
	var cost := e.upgrade_cost("carry")
	assert_true(e.buy("carry"), "bought")
	assert_eq(e.soil, 100 - cost, "paid")
	assert_eq(e.carry_capacity(), 7, "capacity +2")
	assert_true(e.upgrade_cost("carry") > cost, "price rises")


func test_upgrade_max_level() -> void:
	var e := Economy.new()
	e.add_soil(1e12)
	e.buy("rot")  # Extra Bin Slot needs Hot Heap first
	for i in 10:
		e.buy("bin")
	assert_eq(e.levels.bin, 3, "capped at max")
	assert_eq(e.bin_slots(), 4, "4 slots")


func test_costs_and_values() -> void:
	assert_eq(Upgrades.cost("carry", 0), 8.0, "carry L0")
	assert_eq(Upgrades.cost("carry", 1), 13.0, "carry L1 = ceil(12.4)")
	assert_true(absf(Upgrades.value("rot", 2) - 2.0 * 0.85 * 0.85) < 1e-6, "rot L2")


func test_each_slot_rots_its_own_leaf() -> void:
	var e := Economy.new()
	e.levels.bin = 2  # 3 slots
	e.queued = 3
	e.tick(e.rot_time() * 0.5)
	assert_eq(e.slot_progress.size(), 3, "three leaves rotting side by side")
	assert_eq(e.soil, 0.0, "none done at half time")
	e.tick(e.rot_time() * 0.5 + 0.0001)
	assert_eq(e.soil, 3.0, "all three finish together")


func test_new_leaf_starts_fresh_in_free_slot() -> void:
	var e := Economy.new()
	e.levels.bin = 1  # 2 slots
	e.queued = 1
	e.tick(e.rot_time() * 0.75)
	e.carried = 1
	e.dump()  # second leaf takes the free slot at 0 progress
	e.tick(e.rot_time() * 0.25 + 0.0001)
	assert_eq(e.soil, 1.0, "first leaf done")
	assert_eq(e.queued, 1, "second still rotting")
	assert_eq(e.slot_progress.size(), 1, "one slot busy")
	assert_true(absf(e.slot_progress[0] - 0.25) < 0.001, "second leaf a quarter done")
