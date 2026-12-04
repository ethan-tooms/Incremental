extends Control
## "While you were away" summary shown after loading a save that earned offline Soil.
## Continue button, E, Enter, Space or Esc closes it.

var _body: Label
var _note: Label
var _button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(520, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.12, 0.09, 1.0)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var title := Label.new()
	title.text = "While you were away…"
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)

	_body = Label.new()
	_body.add_theme_font_size_override("font_size", 20)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_body)

	_note = Label.new()
	_note.modulate = Color(1, 1, 1, 0.6)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_note)

	_button = Button.new()
	_button.text = "Continue"
	_button.custom_minimum_size = Vector2(180, 46)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_button.pressed.connect(close)
	box.add_child(_button)

	Game.welcome_back.connect(show_report)
	if not Game.pending_report.is_empty():
		show_report.call_deferred(Game.pending_report)


func show_report(report: Dictionary) -> void:
	Game.pending_report = {}
	var leaves: int = report.leaves
	var lines: Array[String] = ["You were gone for %s." % NumberFormat.duration(report.away)]
	var helpers: Dictionary = report.get("critter_leaves", {})
	var helper_bits: Array[String] = []
	for s in ["mulchbug", "wiggler"]:
		if helpers.get(s, 0) > 0:
			helper_bits.append("%s from %s" % [NumberFormat.format(helpers[s]), Upgrades.SOURCE_NAMES[s]])
	if not helper_bits.is_empty():
		lines.append("Your critters brought in leaves: %s." % ", ".join(helper_bits))
	lines.append("Your heap rotted %s %s into  +%s Soil." % [NumberFormat.format(leaves),
		"leaf" if leaves == 1 else "leaves", NumberFormat.format(report.soil)])
	_body.text = "\n".join(lines)
	var notes: Array[String] = []
	if report.capped:
		notes.append("Offline time counts up to %s." % NumberFormat.duration(SaveGame.MAX_OFFLINE_SECONDS))
	if Game.economy.queued == 0 and Game.economy.mulchbug_count() + Game.economy.wiggler_count() == 0:
		notes.append("The bin is empty now. Only leaves already in the bin rot while you're away. Critters can keep gathering for you.")
	_note.text = " ".join(notes)
	_note.visible = not notes.is_empty()
	visible = true
	Game.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_button.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	Game.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("release_mouse") \
			or event.is_action_pressed("ui_accept"):
		close()
		get_viewport().set_input_as_handled()
