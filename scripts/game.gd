extends Node
## Autoload "Game": owns the live Economy, global UI state, and saving/loading.
##
## Saving: every AUTOSAVE_INTERVAL seconds, after each upgrade purchase, and on quit.
## Loading happens in _ready (before the yard exists), including offline catch-up.
## Any dev flag (--smoke, --screenshot, --fresh) uses a separate dev save so tests never
## touch the real one; --fresh also deletes the dev save first.

## Emitted when a load produced a "while you were away" report worth showing.
signal welcome_back(report: Dictionary)
## Emitted when the hotbar tool changes (hands, seed bag, watering can).
signal tool_changed(tool: String)
## Emitted when saving fails, or when a save problem should be shown to the player.
signal save_problem(message: String)

const SAVE_PATH := "user://save.json"
const DEV_SAVE_PATH := "user://save_dev.json"
const AUTOSAVE_INTERVAL := 30.0
## Only show the away panel after at least this long away.
const MIN_AWAY_SECONDS := 60.0

var economy := Economy.new()
## True while a menu (e.g. the upgrade stand) has the mouse.
var ui_open := false
## The hotbar (1/2/3 or the mouse wheel): what left click does. Not saved.
const TOOLS := ["hands", "seeds", "water"]
const TOOL_NAMES := {"hands": "Hands", "seeds": "Seed bag", "water": "Watering can"}
var tool := "hands"
## Set by main.gd so the save can include where the player stands.
var player: Node3D
## Player position/look from the last load, applied by main.gd. Empty = default spawn.
var loaded_player_state: Dictionary = {}
## The last meaningful away report (cleared once the panel shows it).
var pending_report: Dictionary = {}

var save_path := SAVE_PATH
## True if the save on disk came from a newer build: never overwrite it.
var save_blocked := false
var _autosave_timer := 0.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var dev := false
	for a in args:
		if a == "--smoke" or a == "--fresh" or a.begins_with("--screenshot"):
			dev = true
	dev = dev or "--script" in OS.get_cmdline_args()  # headless test runner
	if dev:
		save_path = DEV_SAVE_PATH
	if "--fresh" in args or "--smoke" in args:
		delete_save()
	economy.upgrade_bought.connect(func(_id, _lv): save_game())
	load_game()


func _process(delta: float) -> void:
	economy.tick(delta)
	economy.stats.play_time += delta
	_autosave_timer += delta
	if _autosave_timer >= AUTOSAVE_INTERVAL:
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func now() -> float:
	return Time.get_unix_time_from_system()


## Writes the save. now_override lets tests pretend the save happened earlier.
func save_game(now_override := -1.0) -> Error:
	_autosave_timer = 0.0
	if save_blocked:
		return ERR_LOCKED
	var stamp := now() if now_override < 0.0 else now_override
	var data := SaveGame.build(economy.to_dict(), _player_state(), stamp)
	var err := SaveGame.write(save_path, data)
	if err != OK:
		save_problem.emit("Couldn't save the game (error %d)" % err)
	return err


## Reads the save (if any), restores state and applies offline progress.
## Returns the away report ({} if there was no save).
func load_game(now_override := -1.0) -> Dictionary:
	var result := SaveGame.read(save_path)
	if result.newer:
		save_blocked = true
		push_warning(result.error)
		save_problem.emit("This save is from a newer version of Compost. It won't be overwritten.")
		return {}
	if result.error != "":
		push_warning(result.error)
		save_problem.emit("Save was damaged; restored the backup." if result.from_backup else "Save was damaged; starting fresh.")
		if not result.ok:
			_keep_corrupt_copy()
	if not result.ok:
		return {}
	var data: Dictionary = result.data
	economy.from_dict(data.economy)
	loaded_player_state = data.get("player", {}) if data.get("player") is Dictionary else {}
	var stamp := now() if now_override < 0.0 else now_override
	var saved_at := Economy._num(data.get("saved_at", stamp))
	var report := SaveGame.apply_offline(economy, saved_at, stamp)
	if report.away >= MIN_AWAY_SECONDS and report.soil > 0.0:
		pending_report = report
		welcome_back.emit(report)
	return report


func delete_save() -> void:
	var p := ProjectSettings.globalize_path(save_path)
	for f in [p, p + ".bak", p + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


## Before starting fresh over an unreadable save, keep it aside so nothing is lost for good.
func _keep_corrupt_copy() -> void:
	var p := ProjectSettings.globalize_path(save_path)
	if FileAccess.file_exists(p):
		DirAccess.copy_absolute(p, p.get_basename() + ".corrupt.json")


func _player_state() -> Dictionary:
	if is_instance_valid(player):
		var head: Node3D = player.get_node_or_null("Head")
		var p := player.global_position
		return {"pos": [p.x, p.y, p.z], "yaw": player.rotation.y, "pitch": head.rotation.x if head else 0.0}
	return loaded_player_state


func set_tool(t: String) -> void:
	if t == tool or not TOOLS.has(t):
		return
	tool = t
	tool_changed.emit(t)


## Moves along the hotbar (the mouse wheel), wrapping round.
func cycle_tool(step: int) -> void:
	set_tool(TOOLS[posmod(TOOLS.find(tool) + step, TOOLS.size())])
