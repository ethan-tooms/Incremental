extends "res://tests/test_case.gd"
## Bucket 5d: gathering streaks and finds (Collection Book).


func _streaky() -> Economy:
	var e := Economy.new()
	e.levels.streak = 1
	return e


func test_no_streak_until_unlocked() -> void:
	var e := Economy.new()
	e.pick_up(1)
	e.pick_up(1)
	assert_eq(e.streak, 0, "no streak before the Gathering Streak keystone")
	e.dump()
	assert_eq(e.soil, 0.0, "and no bonus")


func test_streak_upgrades() -> void:
	var e := _streaky()
	assert_true(absf(e.streak_bonus_max() - 0.5) < 0.0001, "the keystone gives +50%")
	var window := e.streak_window()
	e.levels.hot_streak = 2
	e.levels.rhythm = 2
	assert_true(absf(e.streak_bonus_max() - 0.7) < 0.0001, "Hot Streak raises the top bonus")
	assert_true(e.streak_window() > window, "Steady Rhythm makes it last longer")


func test_streak_builds_and_runs_out() -> void:
	var e := _streaky()
	e.pick_up(1)
	assert_eq(e.streak, 1, "one pickup")
	assert_eq(e.streak_mult(), 1.0, "one pickup is no streak yet")
	e.tick(e.streak_window() * 0.5)
	e.pick_up(1)
	assert_eq(e.streak, 2, "a quick second pickup grows it")
	assert_true(e.streak_mult() > 1.0, "and makes items worth more")
	e.tick(e.streak_window() + 0.1)
	assert_eq(e.streak, 0, "a pause ends the streak")


func test_streak_bonus_is_capped() -> void:
	var e := _streaky()
	e.levels.carry = 20
	for k in Economy.STREAK_MAX + 20:
		e.pick_up(1)
	assert_true(absf(e.streak_mult() - (1.0 + e.streak_bonus_max())) < 0.0001, "capped at the top bonus")


func test_streak_bonus_paid_at_the_bin() -> void:
	var e := _streaky()
	for k in 5:
		e.pick_up(1)
	var expected := 0.0
	for s in range(1, 6):
		expected += e.streak_bonus_max() * clampf(s - 1, 0, Economy.STREAK_MAX) / Economy.STREAK_MAX
	e.dump()
	assert_true(absf(e.soil - expected * e.leaf_value()) < 0.0001, "bonus Soil when you dump")
	assert_true(absf(e.streak_bonus_total - e.soil) < 0.0001, "tracked apart from Soil/sec")
	assert_eq(e.carried_extra, 0.0, "nothing left riding on empty hands")
	assert_eq(e.streak, 0, "cashing in starts the streak again")


func test_streak_bonus_shared_with_creature_hand_over() -> void:
	var e := _streaky()
	e.hatch("mossback")
	e.levels.carry = 20
	for k in 10:
		e.pick_up(1)
	var extra := e.carried_extra
	e.give_to_creature(0)
	assert_true(e.soil > 0.0, "a hand-over pays the bonus on what it took")
	assert_true(e.carried_extra < extra, "and only that share")


func test_new_find_and_duplicate() -> void:
	var e := Economy.new()
	var leaf := e.leaf_value()
	assert_eq(e.add_find("snail_shell"), "snail_shell", "a new find")
	assert_true(e.found.has("snail_shell"), "goes in the book")
	assert_true(absf(e.leaf_value() - leaf * (1.0 + Finds.PER_FIND)) < 0.0001, "+1% Soil")
	var seeds := e.garden.seeds
	e.add_find("snail_shell")
	assert_eq(e.garden.seeds, seeds + Economy.DUPLICATE_SEEDS, "a duplicate is traded for seeds")
	assert_eq(e.found.size(), 1, "still one find")
	assert_eq(e.add_find("not_a_thing"), "", "unknown ids are ignored")


func test_set_completion_bonus() -> void:
	var e := Economy.new()
	for it in Finds.SETS.backyard.items:
		e.add_find(it.id)
	assert_true(Finds.set_complete(e.found, "backyard"), "set complete")
	var expected := 1.0 + Finds.PER_FIND * 8 + Finds.PER_SET
	assert_true(absf(Finds.bonus(e.found) - expected) < 0.0001, "8 finds plus the set bonus")


func test_finds_roll_from_the_zone() -> void:
	var e := Economy.new()
	e.rng.seed = 7
	var got := {}
	for k in 20000:
		var id := e.roll_find("meadow")
		if id != "":
			got[id] = true
	for id in got:
		assert_eq(Finds.set_of(id), "meadow", "meadow pickups find meadow things")
	var rolls := 0
	for k in 60000:
		if e.roll_find("backyard") != "":
			rolls += 1
	assert_true(absf(rolls / 60000.0 - Finds.CHANCE) < Finds.CHANCE * 0.2, "about CHANCE per pickup (%d)" % rolls)


func test_finds_survive_save() -> void:
	var e := _streaky()
	e.add_find("ladybug")
	e.add_find("horseshoe")
	for k in 4:
		e.pick_up(1)
	var e2 := Economy.new()
	e2.from_dict(JSON.parse_string(JSON.stringify(e.to_dict())))
	assert_true(e2.found.has("ladybug") and e2.found.has("horseshoe"), "finds saved")
	assert_eq(e2.stats.best_streak, 4, "best streak saved")
	e2.from_dict({"finds": ["ladybug", 5, "nope"]})
	assert_eq(e2.found.keys(), ["ladybug"], "bad find ids dropped")
