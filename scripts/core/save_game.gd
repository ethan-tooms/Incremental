class_name SaveGame
## Save-file format, crash-safe writing, versioned loading and offline-time maths.
## Pure logic (no scene dependencies) so it can be tested headless.
##
## File layout (JSON):
##   { "version": 2, "saved_at": <unix seconds>, "economy": {...Economy.to_dict()},
##     "player": { "pos": [x, y, z], "yaw": r, "pitch": r } }
##
## Writes go to <path>.tmp first, the previous save is kept as <path>.bak, then the temp file
## is renamed into place. A crash mid-save leaves either the old save or the backup intact.

## Bump this whenever the shape of the save changes, and add a step to _migrate_step().
const VERSION := 2
## Offline progress counts at most this many seconds away (D-decision: 8 hours).
const MAX_OFFLINE_SECONDS := 8.0 * 3600.0


## Builds the save Dictionary.
static func build(economy_state: Dictionary, player_state: Dictionary, now_unix: float) -> Dictionary:
	return {
		"version": VERSION,
		"saved_at": now_unix,
		"economy": economy_state,
		"player": player_state,
	}


## Writes data atomically. Returns OK or the error.
static func write(path: String, data: Dictionary) -> Error:
	var abs_path := ProjectSettings.globalize_path(path)
	var tmp := abs_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	# full_precision keeps every digit of big numbers (default rounds to ~6 digits).
	if not f.store_string(JSON.stringify(data, "\t", true, true)):
		f.close()
		return ERR_FILE_CANT_WRITE
	f.close()
	if FileAccess.file_exists(abs_path):
		var bak := abs_path + ".bak"
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		var err := DirAccess.rename_absolute(abs_path, bak)
		if err != OK:
			return err
	return DirAccess.rename_absolute(tmp, abs_path)


## Reads, migrates and checks a save. Tries the main file, then the backup.
## Returns { ok, data, error, from_backup, newer }.
##   ok=false with error="" means there is simply no save yet (first launch).
##   newer=true means the save came from a newer version of the game: don't overwrite it.
static func read(path: String) -> Dictionary:
	var abs_path := ProjectSettings.globalize_path(path)
	var result := {"ok": false, "data": {}, "error": "", "from_backup": false, "newer": false}
	var problems: Array[String] = []
	for candidate in [abs_path, abs_path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var parsed := parse(FileAccess.get_file_as_string(candidate))
		if parsed.newer:
			result.newer = true
			result.error = parsed.error
			return result
		if parsed.ok:
			result.ok = true
			result.data = parsed.data
			result.from_backup = candidate != abs_path
			if result.from_backup:
				result.error = "Main save was damaged (%s); loaded the backup." % ", ".join(problems)
			return result
		problems.append(parsed.error)
	if not problems.is_empty():
		result.error = "Save could not be read: " + ", ".join(problems)
	return result


## Parses save text and migrates it to VERSION. Returns { ok, data, error, newer }.
static func parse(text: String) -> Dictionary:
	var out := {"ok": false, "data": {}, "error": "", "newer": false}
	var json := JSON.new()
	if json.parse(text) != OK:
		out.error = "bad JSON at line %d (%s)" % [json.get_error_line(), json.get_error_message()]
		return out
	if not json.data is Dictionary:
		out.error = "not a save object"
		return out
	var data: Dictionary = json.data
	var v := int(data.get("version", 1))  # JSON numbers load as floats
	if v > VERSION:
		out.newer = true
		out.error = "save is from a newer version of the game (v%d, this build reads up to v%d)" % [v, VERSION]
		return out
	while v < VERSION:
		data = _migrate_step(v, data)
		v += 1
	data.version = VERSION
	if not data.get("economy") is Dictionary:
		out.error = "save has no economy section"
		return out
	out.ok = true
	out.data = data
	return out


## Converts a save from version v to v + 1. Keep every step forever: deleting one strands
## every save of that version.
static func _migrate_step(v: int, data: Dictionary) -> Dictionary:
	match v:
		1:
			# v1 -> v2 (Bucket 4): the bin had one shared progress value; now each slot rots its
			# own leaf. The old progress becomes the first slot's progress.
			if data.get("economy") is Dictionary:
				var econ: Dictionary = data.economy
				econ["slot_progress"] = [econ.get("rot_progress", 0.0)]
				econ.erase("rot_progress")
		_:
			push_error("No save migration from v%d" % v)
	return data


## Seconds of offline progress to grant: never negative (clock moved back), at most the cap.
static func offline_seconds(saved_at: float, now_unix: float) -> float:
	if not is_finite(saved_at) or not is_finite(now_unix):
		return 0.0
	return clampf(now_unix - saved_at, 0.0, MAX_OFFLINE_SECONDS)


## Runs offline catch-up on an Economy: leaves in the bin keep rotting, and critters keep
## bringing leaves at their modelled rate (D22 as revised in Bucket 4b). You gather nothing.
## Returns a report for the "while you were away" panel.
static func apply_offline(e: Economy, saved_at: float, now_unix: float) -> Dictionary:
	var raw := now_unix - saved_at if is_finite(now_unix - saved_at) else 0.0
	var counted := offline_seconds(saved_at, now_unix)
	var composted_before: int = e.stats.leaves_composted
	var soil_earned := 0.0
	var brought := {"mulchbug": 0, "wiggler": 0}
	var rates := {"mulchbug": e.critter_rate("mulchbug"), "wiggler": e.critter_rate("wiggler")}
	var total_rate: float = rates.mulchbug + rates.wiggler
	if counted <= 0.0:
		pass
	elif total_rate <= 0.0:
		soil_earned = e.tick(counted, true)
	else:
		# Critters can't bring leaves faster than they fall from the trees.
		var scale := minf(1.0, (1.0 / e.spawn_interval()) / total_rate)
		var steps := clampi(ceili(counted / 5.0), 1, 6000)
		var dt := counted / steps
		var owed := {"mulchbug": 0.0, "wiggler": 0.0}
		for i in steps:
			for s in owed:
				owed[s] += rates[s] * scale * dt
				var n := int(owed[s])
				if n > 0:
					owed[s] -= n
					brought[s] += n
					e.add_to_bin(n, s)
			soil_earned += e.tick(dt, true)
	return {
		"away": maxf(raw, 0.0),
		"counted": counted,
		"capped": raw > MAX_OFFLINE_SECONDS,
		"leaves": e.stats.leaves_composted - composted_before,
		"critter_leaves": brought,
		"soil": soil_earned,
	}
