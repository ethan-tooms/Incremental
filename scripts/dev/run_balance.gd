extends SceneTree
## Runs the Backyard balance simulation and writes the spreadsheet.
## Usage: godot --headless --path . --script res://scripts/dev/run_balance.gd
## Output: docs/balance/backyard_purchases.csv and backyard_timeline.csv (open in Excel/Sheets).


func _initialize() -> void:
	var sim := BalanceSim.new()
	sim.run()
	_write("res://docs/balance/backyard_purchases.csv", sim.purchases_csv())
	_write("res://docs/balance/backyard_timeline.csv", sim.timeline_csv())
	var s := sim.summary()
	print("Mystery Egg at:   ", NumberFormat.duration(s.egg_at) if is_finite(s.egg_at) else "never (4 h cap)")
	print("First purchase:   ", NumberFormat.duration(s.first_buy))
	print("Longest wait:     %s (ending at %s)" % [NumberFormat.duration(s.max_gap), NumberFormat.duration(s.max_gap_at)])
	print("Nodes bought:     ", s.bought)
	print("Keystones:        ", ", ".join(s.keystones))
	print("Critter share:    %d%% of all Soil by the Egg" % roundi(s.critter_share * 100.0))
	quit()


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
