extends HBoxContainer
## The hotbar (Bucket 5c): three slots at the bottom of the screen, Hands (pick up), Seed bag
## (sow) and Watering can (water). 1/2/3 or the mouse wheel pick one (Game.tool); left click
## uses it. Each slot has a simple drawn symbol (placeholder until the art pass), its key
## number and what it holds.

const SLOT_SIZE := Vector2(92, 92)

var _slots: Dictionary = {}  # tool -> {style, count}


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in Game.TOOLS.size():
		add_child(_build_slot(Game.TOOLS[i], i + 1))
	Game.tool_changed.connect(func(_t): _refresh())
	_refresh()


func _build_slot(tool: String, key: int) -> PanelContainer:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = SLOT_SIZE
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(10)
	style.set_border_width_all(3)
	style.set_content_margin_all(4)
	slot.add_theme_stylebox_override("panel", style)
	var layer := Control.new()  # the icon fills the slot; labels sit in its corners
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(layer)
	var icon := ToolIcon.new()
	icon.tool = tool
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var number := _label(str(key), 15)
	layer.add_child(number)
	number.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	number.position = Vector2(2, -2)
	var count := _label("", 13)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layer.add_child(count)
	count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	count.grow_vertical = Control.GROW_DIRECTION_BEGIN
	count.offset_right = -2
	count.offset_bottom = 2
	_slots[tool] = {"style": style, "count": count}
	return slot


func _process(_delta: float) -> void:
	var e := Game.economy
	var g := e.garden
	_slots.hands.count.text = "%d/%d" % [e.carried, e.carry_capacity()]
	_slots.seeds.count.text = str(g.seeds)
	_slots.water.count.text = "%d/%d" % [g.water, g.water_capacity()]


func _refresh() -> void:
	for tool in _slots:
		var on: bool = tool == Game.tool
		var style: StyleBoxFlat = _slots[tool].style
		style.bg_color = Color(0.3, 0.24, 0.16, 0.92) if on else Color(0.12, 0.1, 0.08, 0.7)
		style.border_color = Color(1.0, 0.92, 0.6) if on else Color(1, 1, 1, 0.15)


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A tool's symbol, drawn with shapes: an open hand, a tied seed sack, a watering can.
class ToolIcon extends Control:
	var tool := "hands"

	func _draw() -> void:
		var c := size / 2.0
		var k := minf(size.x, size.y) / 100.0  # drawn for a 100 px box (room for the labels)
		match tool:
			"hands": _hand(c, k)
			"seeds": _sack(c, k)
			_: _can(c, k)

	func _hand(c: Vector2, k: float) -> void:
		var skin := Color(0.96, 0.78, 0.6)
		var line := Color(0.55, 0.38, 0.25)
		draw_circle(c + Vector2(0, 10) * k, 17 * k, skin)  # palm
		for f in 4:  # fingers
			var x := (-13 + f * 8.7) * k
			var h: float = [20.0, 25.0, 24.0, 18.0][f] * k
			var r := Rect2(c + Vector2(x - 3.6 * k, -h - 2 * k), Vector2(7.2 * k, h + 8 * k))
			draw_rect(r, skin)
			draw_circle(Vector2(r.position.x + r.size.x / 2.0, r.position.y), 3.6 * k, skin)
		draw_line(c + Vector2(-15, 14) * k, c + Vector2(-27, 0) * k, skin, 8 * k)  # thumb
		draw_circle(c + Vector2(-27, 0) * k, 4 * k, skin)
		draw_arc(c + Vector2(0, 10) * k, 17 * k, 0.3, PI - 0.3, 16, line, 1.5 * k)

	func _sack(c: Vector2, k: float) -> void:
		var cloth := Color(0.72, 0.55, 0.32)
		var dark := Color(0.5, 0.36, 0.2)
		var body := PackedVector2Array()
		for p in [Vector2(-10, -14), Vector2(10, -14), Vector2(22, 4), Vector2(22, 20), Vector2(14, 28),
				Vector2(-14, 28), Vector2(-22, 20), Vector2(-22, 4)]:
			body.append(c + p * k)
		draw_colored_polygon(body, cloth)
		draw_polyline(body + PackedVector2Array([body[0]]), dark, 1.5 * k)
		draw_rect(Rect2(c + Vector2(-9, -20) * k, Vector2(18, 6) * k), dark)  # tie
		draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -20) * k, c + Vector2(-14, -30) * k,
			c + Vector2(0, -24) * k, c + Vector2(14, -30) * k, c + Vector2(8, -20) * k]), cloth)  # open top
		for p in [Vector2(-8, 8), Vector2(4, 4), Vector2(10, 16), Vector2(-4, 18), Vector2(0, -26), Vector2(-6, -27), Vector2(6, -27)]:
			draw_circle(c + p * k, 2.2 * k, Color(0.95, 0.88, 0.6))  # seeds

	func _can(c: Vector2, k: float) -> void:
		var tin := Color(0.45, 0.65, 0.85)
		var dark := Color(0.25, 0.4, 0.55)
		draw_rect(Rect2(c + Vector2(-16, -8) * k, Vector2(28, 32) * k), tin)  # body
		draw_rect(Rect2(c + Vector2(-16, -8) * k, Vector2(28, 32) * k), dark, false, 1.5 * k)
		draw_line(c + Vector2(12, 14) * k, c + Vector2(30, -8) * k, tin, 6 * k)  # spout
		draw_rect(Rect2(c + Vector2(26, -12) * k, Vector2(8, 6) * k), dark)  # rose
		draw_arc(c + Vector2(-2, -8) * k, 13 * k, PI, TAU, 16, dark, 4 * k)  # handle
		for p in [Vector2(34, 0), Vector2(31, 8), Vector2(37, 9)]:
			draw_circle(c + p * k, 2.2 * k, Color(0.55, 0.8, 1.0))  # drops
