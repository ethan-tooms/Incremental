extends Control
## Heads-up display: Soil, carry meter, bin status, interaction prompt, toasts.

var player: Node  # set by main.gd

var _soil: Label
var _carry: Label
var _carry_bar: ProgressBar
var _bin: Label
var _bin_bar: ProgressBar
var _prompt: Label
var _toast: Label
var _toast_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var crosshair := _label("+", 26)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -20
	crosshair.offset_right = 20
	crosshair.offset_top = -20
	crosshair.offset_bottom = 20
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_soil = _label("", 34)
	_soil.position = Vector2(24, 16)

	_bin = _label("", 18)
	_bin.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_bin.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bin.offset_left = -520
	_bin.offset_right = -28
	_bin.offset_top = 18
	_bin_bar = _bar(Vector2(-324, 48), Control.PRESET_TOP_RIGHT, Color(0.55, 0.38, 0.2))

	_carry = _label("", 22)
	_carry.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_carry.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_carry.offset_left = -200
	_carry.offset_right = 200
	_carry.offset_top = -86
	_carry.offset_bottom = -58
	_carry_bar = _bar(Vector2(-150, -52), Control.PRESET_CENTER_BOTTOM, Color(0.6, 0.75, 0.3))

	_prompt = _label("", 22)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.offset_left = -300
	_prompt.offset_right = 300
	_prompt.offset_top = 40
	_prompt.offset_bottom = 70

	_toast = _label("", 20)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.offset_left = -300
	_toast.offset_right = 300
	_toast.offset_top = 80
	_toast.offset_bottom = 110
	_toast.modulate = Color(1, 0.6, 0.5, 0)

	var help := _label("WASD/Arrows move · Mouse look · Click leaf: pick up · E: use · Esc: free mouse", 14)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help.offset_left = 16
	help.offset_top = -30
	help.offset_right = 900
	help.modulate = Color(1, 1, 1, 0.6)

	var e := Game.economy
	e.soil_changed.connect(func(_t): _refresh())
	e.carry_changed.connect(func(_c, _cap): _refresh())
	e.queue_changed.connect(func(_q): _refresh())
	_refresh()


func _process(_delta: float) -> void:
	var e := Game.economy
	_bin_bar.value = e.rot_progress * 100.0
	var prompt := ""
	if player and player.nearby and not Game.ui_open:
		prompt = player.nearby.get_prompt()
	_prompt.text = prompt


func toast(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.2)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func _refresh() -> void:
	var e := Game.economy
	_soil.text = "Soil  %s" % NumberFormat.format(e.soil)
	_carry.text = "Carrying  %d / %d" % [e.carried, e.carry_capacity()]
	_carry_bar.value = 100.0 * e.carried / e.carry_capacity()
	_bin.text = "Bin: %d rotting  (%s s each, %d at a time)" % [e.queued, String.num(e.rot_time(), 2), e.bin_slots()]


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _bar(offset: Vector2, preset: int, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.set_anchors_and_offsets_preset(preset)
	b.offset_left = offset.x
	b.offset_top = offset.y
	b.offset_right = offset.x + (296 if preset == Control.PRESET_TOP_RIGHT else 300)
	b.offset_bottom = offset.y + 12
	b.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.45)
	bg.set_corner_radius_all(4)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b)
	return b
