extends SceneTree
## Runs the Backyard balance simulation and writes the spreadsheet.
## Usage: godot --headless --path . --script res://scripts/dev/run_balance.gd
## Output: docs/balance/backyard_purchases.csv and backyard_timeline.csv (open in Excel/Sheets).


func _initialize() -> void:
	var sim := BalanceSim.new()
	sim.run(4.0 * 3600.0, "meadow")
	_write("res://docs/balance/backyard_purchases.csv", sim.purchases_csv())
	_write("res://docs/balance/backyard_timeline.csv", sim.timeline_csv())
	var s := sim.summary()
	print("Mystery Egg at:   ", NumberFormat.duration(s.egg_at) if is_finite(s.egg_at) else "never (4 h cap)")
	print("First purchase:   ", NumberFormat.duration(s.first_buy))
	print("Longest wait:     %s (ending at %s)" % [NumberFormat.duration(s.max_gap), NumberFormat.duration(s.max_gap_at)])
	print("Nodes bought:     ", s.bought)
	print("Keystones:        ", ", ".join(s.keystones))
	print("Critter share:    %d%% of all Soil (whole run)" % roundi(s.critter_share * 100.0))
	var m := sim.meadow_summary()
	var bits: Array[String] = []
	for sector in sim.SECTOR_PLAN:
		bits.append("%s @ %s" % [Garden.SECTORS[sector].name,
			NumberFormat.duration(sim.sector_done_at[sector]) if sim.sector_done_at.has(sector) else "never"])
	print("Garden sectors:   ", ", ".join(bits))
	print("Garden time:      %s spent sowing and watering" % NumberFormat.duration(sim.garden_time))
	print("Yard events:      %d golden leaves, %.0f%% of all Soil from golden leaves and gifts" % [sim.e.stats.get("golden_leaves", 0),
		100.0 * sim.e.events_bonus_total / maxf(sim.e.lifetime_soil(), 1.0)])
	print("Finds:            %d of 16 by the end, best streak %d, streaks paid %.0f%% of all Soil" % [sim.e.found.size(),
		sim.e.stats.best_streak, 100.0 * sim.e.streak_bonus_total / maxf(sim.e.lifetime_soil(), 1.0)])
	print("Backyard 100%:    ", NumberFormat.duration(m.gate_at) if is_finite(m.gate_at) else "never")
	print("Compost Chute at: ", NumberFormat.duration(m.chute_at) if is_finite(m.chute_at) else "never")
	print("Meadow maxed at:  ", NumberFormat.duration(m.done_at) if is_finite(m.done_at) else "not within 4 h")
	print("Meadow purchases: %d, longest wait %s" % [m.bought_after_gate, NumberFormat.duration(m.max_gap)])
	print("Mossback:         level %d, hauled %d, %d%% of all Soil" % [m.moss_level, m.moss_hauled, roundi(m.moss_share * 100.0)])
	quit()


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
