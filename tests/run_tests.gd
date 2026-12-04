extends SceneTree
## Headless test runner. Usage:
##   godot --headless --path . --script res://tests/run_tests.gd
## Runs every `test_*` method in tests/test_*.gd; exit code 1 on any failure.


var _started := false


# Run on the first frame (not in _init) so autoloads like Game exist first.
func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	# A script error in an autoload doesn't stop Godot: it just leaves the autoload missing,
	# and pure-logic tests would still pass. Fail the whole run loudly instead.
	var broken := _broken_autoloads()
	if not broken.is_empty():
		print("  FAIL  autoloads failed to load: %s (look for SCRIPT ERROR above)" % ", ".join(broken))
		print("\n0 passed, 1 failed")
		quit(1)
		return

	var total := 0
	var failed := 0
	var dir := DirAccess.open("res://tests")
	for file in dir.get_files():
		if not (file.begins_with("test_") and file.ends_with(".gd")) or file == "test_case.gd":
			continue
		var suite: RefCounted = load("res://tests/" + file).new()
		for method in suite.get_method_list():
			var name: String = method.name
			if not name.begins_with("test_"):
				continue
			total += 1
			suite.failures.clear()
			suite.call(name)
			if suite.failures.is_empty():
				print("  PASS  %s :: %s" % [file, name])
			else:
				failed += 1
				print("  FAIL  %s :: %s" % [file, name])
				for f in suite.failures:
					print("        ", f)
	print("\n%d passed, %d failed" % [total - failed, failed])
	quit(1 if failed > 0 else 0)


## Names of autoloads listed in project.godot that aren't live, scripted nodes under /root.
func _broken_autoloads() -> Array[String]:
	var broken: Array[String] = []
	for prop in ProjectSettings.get_property_list():
		var key: String = prop.name
		if not key.begins_with("autoload/"):
			continue
		var name := key.trim_prefix("autoload/")
		var node := root.get_node_or_null(name)
		if node == null or node.get_script() == null:
			broken.append(name)
	return broken
