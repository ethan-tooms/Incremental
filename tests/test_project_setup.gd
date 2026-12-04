extends "res://tests/test_case.gd"


func test_input_actions_exist() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right", "jump", "pick_up", "interact", "release_mouse"]:
		assert_true(InputMap.has_action(action), "action " + action)
		assert_true(InputMap.action_get_events(action).size() > 0, "binding for " + action)


func test_main_scene_loads() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	assert_true(scene != null, "main.tscn loads")
	var root := scene.instantiate()
	assert_true(root.has_node("Player/Head/Camera3D"), "player camera")
	assert_true(root.has_node("Bin"), "bin")
	root.free()
