extends Control
## Upgrade stand menu. Opens with E at the stand; E or Esc closes. Click "Buy" or press 1–4.

var _panel: PanelContainer
var _rows: Dictionary = {}  # id -> {level: Label, button: Button}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(620, 0)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.12, 0.09, 0.96)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_panel.add_child(box)

	var title := Label.new()
	title.text = "Upgrade Stand"
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)

	var i := 1
	for id in Upgrades.ORDER:
		var def: Dictionary = Upgrades.DEFS[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_l := Label.new()
		name_l.text = "%d.  %s" % [i, def.name]
		name_l.add_theme_font_size_override("font_size", 20)
		var desc_l := Label.new()
		desc_l.text = def.desc
		desc_l.modulate = Color(1, 1, 1, 0.65)
		info.add_child(name_l)
		info.add_child(desc_l)
		var level_l := Label.new()
		level_l.custom_minimum_size = Vector2(70, 0)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(170, 44)
		btn.pressed.connect(_buy.bind(id))
		row.add_child(info)
		row.add_child(level_l)
		row.add_child(btn)
		box.add_child(row)
		_rows[id] = {"level": level_l, "button": btn}
		i += 1

	var footer := Label.new()
	footer.text = "E / Esc to close"
	footer.modulate = Color(1, 1, 1, 0.5)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(footer)

	Game.economy.soil_changed.connect(func(_t): _refresh())
	Game.economy.upgrade_bought.connect(func(_id, _lv): _refresh())
	_refresh()


func open() -> void:
	visible = true
	Game.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func close() -> void:
	visible = false
	Game.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("release_mouse"):
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var n: int = event.keycode - KEY_1
		if n >= 0 and n < Upgrades.ORDER.size():
			_buy(Upgrades.ORDER[n])
			get_viewport().set_input_as_handled()


func _buy(id: String) -> void:
	Game.economy.buy(id)


func _refresh() -> void:
	var e := Game.economy
	for id in _rows:
		var row: Dictionary = _rows[id]
		var lv: int = e.levels[id]
		row.level.text = "Lv %d" % lv
		var btn: Button = row.button
		if Upgrades.is_maxed(id, lv):
			btn.text = "MAX"
			btn.disabled = true
		else:
			btn.text = "Buy — %s Soil" % NumberFormat.format(e.upgrade_cost(id))
			btn.disabled = not e.can_buy(id)
