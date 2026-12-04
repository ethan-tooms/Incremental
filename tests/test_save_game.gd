extends "res://tests/test_case.gd"

const PATH := "user://test_save.json"


func _cleanup() -> void:
	var p := ProjectSettings.globalize_path(PATH)
	for f in [p, p + ".bak", p + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _sample_economy() -> Economy:
	var e := Economy.new()
	e.levels.carry = 3
	e.levels.rot = 2
	e.add_soil(1234.5)
	e.pick_up(4)
	e.queued = 9
	e.slot_progress = [0.4]
	return e


func test_economy_dict_round_trip() -> void:
	var e := _sample_economy()
	var e2 := Economy.new()
	e2.from_dict(e.to_dict())
	assert_eq(e2.soil, 1234.5, "soil")
	assert_eq(e2.carried, 4, "carried")
	assert_eq(e2.queued, 9, "queued")
	assert_eq(e2.slot_progress, [0.4] as Array[float], "slot progress")
	assert_eq(e2.levels.carry, 3, "carry level")
	assert_eq(e2.levels.rot, 2, "rot level")


func test_file_round_trip_survives_json() -> void:
	_cleanup()
	var e := _sample_economy()
	var data := SaveGame.build(e.to_dict(), {"pos": [1.5, 1.0, -2.0], "yaw": 0.5, "pitch": 0.0}, 1000.0)
	assert_eq(SaveGame.write(PATH, data), OK, "write")
	var r := SaveGame.read(PATH)
	assert_true(r.ok, "read ok")
	assert_eq(r.data.version, SaveGame.VERSION, "version")
	var e2 := Economy.new()
	e2.from_dict(r.data.economy)
	assert_eq(e2.levels.carry, 3, "levels are ints again after JSON")
	assert_eq(e2.carried, 4, "carried")
	assert_eq(e2.soil, 1234.5, "soil")
	assert_eq(r.data.player.pos, [1.5, 1.0, -2.0], "player pos")
	_cleanup()


func test_big_numbers_keep_full_precision() -> void:
	_cleanup()
	for n in [123456789012345.67, 1e15 + 1.0, 4.2e100, 1e300]:
		var e := Economy.new()
		e.soil = n
		SaveGame.write(PATH, SaveGame.build(e.to_dict(), {}, 0.0))
		var e2 := Economy.new()
		e2.from_dict(SaveGame.read(PATH).data.economy)
		assert_eq(e2.soil, n, "soil %s survives save/load" % n)
	_cleanup()


func test_damaged_save_falls_back_to_backup() -> void:
	_cleanup()
	var e := Economy.new()
	e.add_soil(7)
	SaveGame.write(PATH, SaveGame.build(e.to_dict(), {}, 0.0))
	e.add_soil(3)
	SaveGame.write(PATH, SaveGame.build(e.to_dict(), {}, 0.0))  # first save is now the .bak
	var f := FileAccess.open(PATH, FileAccess.WRITE)  # simulate a crash mid-write
	f.store_string("{\"version\": 2, \"econ")
	f.close()
	var r := SaveGame.read(PATH)
	assert_true(r.ok, "loaded something")
	assert_true(r.from_backup, "from backup")
	assert_eq(r.data.economy.soil, 7.0, "backup's soil")
	_cleanup()


func test_no_save_is_not_an_error() -> void:
	_cleanup()
	var r := SaveGame.read(PATH)
	assert_true(not r.ok, "nothing loaded")
	assert_eq(r.error, "", "no error on first launch")


func test_newer_save_is_refused() -> void:
	var r := SaveGame.parse(JSON.stringify({"version": SaveGame.VERSION + 1, "economy": {}}))
	assert_true(not r.ok, "not loaded")
	assert_true(r.newer, "flagged newer")


func test_missing_version_counts_as_first_format() -> void:
	var r := SaveGame.parse(JSON.stringify({"economy": {"soil": 3}}))
	assert_true(r.ok, "loads")
	assert_eq(r.data.version, SaveGame.VERSION, "stamped current version")


func test_bad_values_are_clamped() -> void:
	var e := Economy.new()
	e.from_dict({"soil": -50, "carried": 999, "queued": -3, "slot_progress": [7],
		"levels": {"carry": 500, "bin": "lots", "made_up": 3}})
	assert_eq(e.soil, 0.0, "soil not negative")
	assert_eq(e.levels.carry, 20, "carry clamped to max")
	assert_eq(e.levels.bin, 0, "non-number level -> 0")
	assert_eq(e.carried, e.carry_capacity(), "carried clamped to capacity")
	assert_eq(e.queued, 0, "queue not negative")
	assert_true(not e.levels.has("made_up"), "unknown upgrade ignored")


func test_non_finite_soil_is_rejected() -> void:
	var e := Economy.new()
	e.add_soil(5)
	e.add_soil(INF)
	e.add_soil(NAN)
	assert_eq(e.soil, 5.0, "INF/NaN ignored")


func test_offline_seconds_clamped() -> void:
	assert_eq(SaveGame.offline_seconds(1000.0, 1600.0), 600.0, "normal")
	assert_eq(SaveGame.offline_seconds(1000.0, 500.0), 0.0, "clock moved back")
	assert_eq(SaveGame.offline_seconds(0.0, 1e9), SaveGame.MAX_OFFLINE_SECONDS, "capped at 8 h")


func test_offline_rots_only_whats_in_the_bin() -> void:
	var e := Economy.new()
	e.queued = 10
	e.carried = 3
	var r := SaveGame.apply_offline(e, 0.0, 3600.0)
	assert_eq(r.leaves, 10, "all 10 queued leaves rotted")
	assert_eq(r.soil, 10.0, "10 soil")
	assert_eq(e.queued, 0, "bin empty")
	assert_eq(e.carried, 3, "hands untouched")
	assert_true(not r.capped, "1 h is under the cap")


func test_offline_partial_progress_matches_live_play() -> void:
	var live := Economy.new()
	var away := Economy.new()
	for e in [live, away]:
		e.queued = 50
	var seconds := 31.0  # 2 s per leaf -> 15 done, half of the 16th
	for i in 310:
		live.tick(0.1)
	SaveGame.apply_offline(away, 0.0, seconds)
	assert_eq(away.queued, live.queued, "same queue")
	assert_true(absf(away.soil - live.soil) < 1e-9, "same soil")
	assert_true(absf(away.slot_progress[0] - live.slot_progress[0]) < 1e-6, "same partial progress")


func test_capped_report() -> void:
	var e := Economy.new()
	e.queued = 1_000_000
	var r := SaveGame.apply_offline(e, 0.0, 24 * 3600.0)
	assert_true(r.capped, "flagged capped")
	assert_eq(r.counted, SaveGame.MAX_OFFLINE_SECONDS, "counted 8 h")
	assert_eq(r.leaves, int(SaveGame.MAX_OFFLINE_SECONDS / e.rot_time()), "8 h worth of leaves")


func test_duration_format() -> void:
	assert_eq(NumberFormat.duration(45), "45s")
	assert_eq(NumberFormat.duration(754), "12m 34s")
	assert_eq(NumberFormat.duration(8040), "2h 14m")
	assert_eq(NumberFormat.duration(190000), "2d 4h")


func test_v1_save_migrates_to_slots() -> void:
	var v1 := {"version": 1, "saved_at": 0, "economy": {"soil": 3, "queued": 4, "rot_progress": 0.6,
		"levels": {"rot": 1, "bin": 1}}}
	var r := SaveGame.parse(JSON.stringify(v1))
	assert_true(r.ok, "v1 loads")
	assert_eq(r.data.version, 2, "migrated to v2")
	assert_true(not r.data.economy.has("rot_progress"), "old field removed")
	var e := Economy.new()
	e.from_dict(r.data.economy)
	assert_eq(e.slot_progress.size(), 2, "both slots busy (4 queued, 2 slots)")
	assert_true(absf(e.slot_progress[0] - 0.6) < 1e-6, "old progress kept in first slot")
