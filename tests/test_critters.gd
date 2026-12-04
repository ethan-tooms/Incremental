extends "res://tests/test_case.gd"


func test_counts_follow_the_tree() -> void:
	var e := Economy.new()
	assert_eq(e.mulchbug_count(), 0, "no bugs before the Nest")
	e.levels.nest = 1
	assert_eq(e.mulchbug_count(), 1, "Nest gives one")
	e.levels.bugs = 2
	assert_eq(e.mulchbug_count(), 3, "More Mulchbugs")
	e.levels.mandibles = 1
	assert_eq(e.mulchbug_carry(), 2, "Strong Mandibles")
	e.levels.burrow = 3
	assert_eq(e.wiggler_count(), 3, "Wiggler burrows")
	assert_true(e.critter_rate("mulchbug") > 0.0, "bugs bring leaves")
	assert_true(absf(e.critter_rate("wiggler") - 3 * Upgrades.WIGGLER_UPTIME / Upgrades.WIGGLER_INTERVAL) < 1e-9, "wiggler rate")


func test_soil_is_credited_to_who_brought_the_leaves() -> void:
	var e := Economy.new()
	e.add_to_bin(3, "you")
	e.add_to_bin(1, "mulchbug")
	e.tick(e.rot_time() * 4 + 0.001)
	assert_eq(e.soil, 4.0, "all four rotted")
	assert_true(absf(e.stats.soil_by.you - 3.0) < 1e-6, "3 Soil credited to you")
	assert_true(absf(e.stats.soil_by.mulchbug - 1.0) < 1e-6, "1 Soil credited to Mulchbugs")
	assert_eq(e.stats.leaves_by.mulchbug, 1, "leaves counted")
	assert_eq(e.stats.leaves_composted, 4, "composted count")
	assert_true(absf(e.lifetime_soil() - 4.0) < 1e-6, "lifetime total")


func test_stats_survive_save_and_load() -> void:
	var e := Economy.new()
	e.add_to_bin(2, "wiggler")
	e.add_to_bin(2, "you")
	e.tick(e.rot_time() + 0.001)
	e.stats.play_time = 123.0
	var e2 := Economy.new()
	e2.from_dict(SaveGame.parse(JSON.stringify(SaveGame.build(e.to_dict(), {}, 0.0))).data.economy)
	assert_true(absf(e2.stats.soil_by.wiggler - e.stats.soil_by.wiggler) < 1e-9, "soil by source")
	assert_eq(e2.stats.leaves_by.wiggler, 2, "leaves by source")
	assert_eq(e2.stats.play_time, 123.0, "play time")
	assert_true(absf(e2.queue_share.wiggler - e.queue_share.wiggler) < 1e-9, "who is still in the bin")


func test_old_save_counts_queued_leaves_as_yours() -> void:
	var e := Economy.new()
	e.from_dict({"queued": 5})
	assert_eq(e.queue_share.you, 5.0, "old queue belongs to you")
	e.tick(e.rot_time() * 5 + 0.001)
	assert_true(absf(e.stats.soil_by.you - 5.0) < 1e-6, "credited to you")


func test_offline_critters_keep_gathering() -> void:
	var e := Economy.new()
	e.levels.nest = 1
	e.levels.burrow = 2
	var r := SaveGame.apply_offline(e, 0.0, 600.0)
	var expected_bugs := e.critter_rate("mulchbug") * 600.0
	assert_true(absf(r.critter_leaves.mulchbug - expected_bugs) <= 1.0, "bugs ~rate × time (got %s, want %s)" % [r.critter_leaves.mulchbug, expected_bugs])
	assert_true(r.critter_leaves.wiggler > 0, "wigglers brought leaves")
	assert_true(r.soil > 0.0, "and the heap rotted them")
	assert_eq(r.leaves, e.stats.leaves_composted, "report counts composted leaves")


func test_offline_critters_limited_by_falling_leaves() -> void:
	var e := Economy.new()
	e.levels.nest = 1
	e.levels.bugs = 30  # far beyond the cap: a swarm (future zones may get there)
	e.levels.mandibles = 4
	e.levels.burrow = 4
	var cap := 1.0 / e.spawn_interval()
	assert_true(e.critter_rate("mulchbug") + e.critter_rate("wiggler") > cap, "setup: critters faster than leaves fall")
	var r := SaveGame.apply_offline(e, 0.0, 1000.0)
	var total: int = r.critter_leaves.mulchbug + r.critter_leaves.wiggler
	assert_true(total <= ceili(cap * 1000.0) + 2, "no more leaves than fell (%d > %s)" % [total, cap * 1000.0])


func test_no_critters_offline_is_unchanged() -> void:
	var e := Economy.new()
	e.queued = 10
	var r := SaveGame.apply_offline(e, 0.0, 3600.0)
	assert_eq(r.leaves, 10, "bin rots as before")
	assert_eq(r.critter_leaves.mulchbug + r.critter_leaves.wiggler, 0, "no critter leaves")
