extends "res://tests/test_case.gd"
## Bucket 5b: creature levels, hand-over hauling and saving.


func _hatched_economy() -> Economy:
	var e := Economy.new()
	e.levels.egg = 1
	e.garden.grow_all("backyard")
	e.hatch("mossback")
	return e


func test_egg_hatches_once_the_meadow_opens() -> void:
	var e := Economy.new()
	assert_true(not e.egg_ready_to_hatch(), "no egg at start")
	e.levels.egg = 1
	assert_true(not e.egg_ready_to_hatch(), "egg waits for the Meadow")
	e.garden.grow_all("backyard")
	assert_true(e.egg_ready_to_hatch(), "egg ready once the Meadow is open")
	e.hatch("mossback")
	assert_true(not e.egg_ready_to_hatch(), "the egg hatches only once")
	assert_eq(e.creatures[0].level, 1, "starts at level 1")


func test_levels_from_xp() -> void:
	var need: Array = Creatures.SPECIES.mossback.xp_for_level
	assert_eq(Creatures.level_for_xp("mossback", 0), 1, "level 1 at 0 xp")
	assert_eq(Creatures.level_for_xp("mossback", need[1] - 1), 1, "just short of level 2")
	assert_eq(Creatures.level_for_xp("mossback", need[1]), 2, "level 2")
	assert_eq(Creatures.level_for_xp("mossback", 1e9), Creatures.MAX_LEVEL, "capped at 5")
	assert_eq(Creatures.xp_to_next("mossback", 1e9), 0, "nothing to go at max")
	assert_true(absf(Creatures.level_progress("mossback", need[1] / 2.0) - 0.5) < 0.001, "halfway to level 2")
	for lv in range(1, Creatures.MAX_LEVEL):
		assert_true(Creatures.capacity("mossback", lv + 1) > Creatures.capacity("mossback", lv), "capacity grows at level %d" % (lv + 1))
		assert_true(Creatures.speed("mossback", lv + 1) > Creatures.speed("mossback", lv), "speed grows at level %d" % (lv + 1))


func test_capacity_is_fixed_not_a_share_of_your_hands() -> void:
	# D46: the Mossback carries a set amount per level, whatever your hands hold.
	var e := _hatched_economy()
	var before := e.creature_capacity(0)
	e.levels.carry = 20
	e.levels.barrow = 1
	assert_eq(e.creature_capacity(0), before, "hand upgrades don't change Mossback capacity")


func test_hand_over_and_deliver() -> void:
	var e := _hatched_economy()
	e.levels.carry = 20  # hands hold 45
	e.pick_up(45, 15)
	var cap := e.creature_capacity(0)
	var moved := e.give_to_creature(0)
	assert_eq(moved, cap, "gives as much as fits")
	assert_eq(e.carried, 45 - cap, "the rest stays in your hands")
	assert_eq(e.creatures[0].carrying_clips + e.carried_clippings, 15, "clippings are not lost or made up")
	assert_eq(e.give_to_creature(0), 0, "a full Mossback takes no more")
	var queued := e.queued
	assert_eq(e.creature_deliver(0), cap, "delivers its whole load")
	assert_eq(e.queued, queued + cap, "load goes in the bin")
	assert_eq(e.stats.leaves_by.mossback, cap, "credited to the Mossback")
	assert_eq(e.creatures[0].hauled, cap, "counts what it hauled")
	assert_eq(e.creatures[0].carrying, 0, "empty after delivering")


func test_delivering_levels_up() -> void:
	var e := _hatched_economy()
	var got := []
	e.creature_leveled.connect(func(i, lv): got.append(lv))
	e.creatures[0].xp = Creatures.SPECIES.mossback.xp_for_level[1] - 1
	e.creatures[0].carrying = 5
	e.creature_deliver(0)
	assert_eq(e.creatures[0].level, 2, "levelled up to 2")
	assert_eq(got, [2], "level-up signal fired once")


func test_creatures_survive_save() -> void:
	var e := _hatched_economy()
	e.creatures[0].xp = 2500.0
	e.creatures[0].level = Creatures.level_for_xp("mossback", 2500.0)
	e.creatures[0].hauled = 2500
	e.creatures[0].carrying = 10
	e.creatures[0].carrying_clips = 4
	var e2 := Economy.new()
	e2.from_dict(JSON.parse_string(JSON.stringify(e.to_dict())))
	assert_eq(e2.creatures.size(), 1, "one creature saved")
	assert_eq(e2.creatures[0].species, "mossback", "species saved")
	assert_eq(e2.creatures[0].level, 3, "level rebuilt from xp")
	assert_eq(e2.creatures[0].carrying, 0, "a load in transit is delivered on load")
	assert_eq(e2.queued, 10, "the load is in the bin")
	assert_true(absf(e2.queued_clippings - 4.0) < 0.001, "its clippings too")


func test_bad_creature_data_is_ignored() -> void:
	var e := Economy.new()
	e.from_dict({"creatures": [{"species": "dragon"}, "junk", {"species": "mossback", "xp": -5, "carrying": 1e9}]})
	assert_eq(e.creatures.size(), 1, "unknown species and junk dropped")
	assert_eq(e.creatures[0].level, 1, "negative xp clamps to level 1")
	assert_true(e.queued <= Creatures.capacity("mossback", 1), "carrying clamped to capacity")


func test_old_saves_have_no_creatures() -> void:
	var e := Economy.new()
	e.from_dict({"soil": 5.0, "levels": {"egg": 1}})
	assert_true(e.creatures.is_empty(), "pre-5b save loads with no creatures")
