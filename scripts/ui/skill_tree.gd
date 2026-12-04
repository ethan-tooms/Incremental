extends Control
## Tab menu: Skill Tree page (Hands · Critters · Heap) and Stats page. Tab anywhere or E at
## the stand opens it; Tab / E / Esc closes; Q or the page buttons switch pages.
## Click a node (or focus it and press Enter) to buy.
## Hover or focus a node to see what it does, its price and how long until you can afford it.

signal bought(id: String)

const STEP := Vector2(140, 100)
const NODE_SIZE := Vector2(128, 60)
const TOP := 34.0  # room for branch titles

const COL_OWNED := Color(0.32, 0.5, 0.22)
const COL_READY := Color(0.62, 0.48, 0.18)
const COL_OPEN := Color(0.27, 0.22, 0.17)
const COL_LOCKED := Color(0.13, 0.11, 0.09)
const COL_LINE_ON := Color(0.6, 0.85, 0.4)
const COL_LINE_OFF := Color(1, 1, 1, 0.18)

var _buttons: Dictionary = {}  # id -> Button
var _canvas: Control
var _soil: Label
var _info_title: Label
var _info_body: Label
var _info_cost: Label
var _selected := "carry"
var _info_timer := 0.0
var _tree_page: VBoxContainer
var _stats_page: VBoxContainer
var _tab_tree: Button
var _tab_stats: Button
var _footer: Label
var page := "tree"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.12, 0.09, 1.0)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	_tab_tree = _tab_button("Skill Tree", "tree")
	_tab_stats = _tab_button("Stats", "stats")
	header.add_child(_tab_tree)
	header.add_child(_tab_stats)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_soil = _label("", 22)
	_soil.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_soil)
	box.add_child(header)

	_canvas = Control.new()
	var max_grid := Vector2.ZERO
	for id in Upgrades.ORDER:
		max_grid = max_grid.max(Upgrades.DEFS[id].grid)
	_canvas.custom_minimum_size = Vector2(max_grid.x * STEP.x + NODE_SIZE.x, TOP + max_grid.y * STEP.y + NODE_SIZE.y)
	_canvas.draw.connect(_draw_lines)
	_tree_page = VBoxContainer.new()
	_tree_page.add_theme_constant_override("separation", 10)
	box.add_child(_tree_page)
	_tree_page.add_child(_canvas)

	for branch in Upgrades.BRANCHES:
		var xs: Array[float] = []
		for id in Upgrades.ORDER:
			if Upgrades.DEFS[id].branch == branch:
				xs.append(Upgrades.DEFS[id].grid.x)
		var center: float = (xs.min() + xs.max()) / 2.0 * STEP.x + NODE_SIZE.x / 2.0
		var bl := _label(Upgrades.BRANCH_NAMES[branch].to_upper(), 16)
		bl.modulate = Color(1, 1, 1, 0.55)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.position = Vector2(center - 100, 0)
		bl.size = Vector2(200, 24)
		_canvas.add_child(bl)

	for id in Upgrades.ORDER:
		var b := Button.new()
		b.position = Vector2(0, TOP) + Upgrades.DEFS[id].grid * STEP
		b.size = NODE_SIZE
		b.pivot_offset = NODE_SIZE / 2.0
		b.add_theme_font_size_override("font_size", 14)
		b.clip_text = true
		b.pressed.connect(_try_buy.bind(id))
		b.focus_entered.connect(_select.bind(id))
		b.mouse_entered.connect(func(): b.grab_focus())
		_canvas.add_child(b)
		_buttons[id] = b

	var info := PanelContainer.new()
	var info_style := StyleBoxFlat.new()
	info_style.bg_color = Color(0, 0, 0, 0.3)
	info_style.set_corner_radius_all(6)
	info_style.set_content_margin_all(12)
	info.add_theme_stylebox_override("panel", info_style)
	info.custom_minimum_size = Vector2(0, 108)
	var info_box := VBoxContainer.new()
	info.add_child(info_box)
	_info_title = _label("", 20)
	_info_body = _label("", 16)
	_info_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_cost = _label("", 16)
	info_box.add_child(_info_title)
	info_box.add_child(_info_body)
	info_box.add_child(_info_cost)
	_tree_page.add_child(info)

	_stats_page = preload("res://scripts/ui/stats_page.gd").new()
	_stats_page.visible = false
	box.add_child(_stats_page)
	_stats_page.custom_minimum_size.y = _canvas.custom_minimum_size.y + info.custom_minimum_size.y + 10

	_footer = _label("", 14)
	_footer.modulate = Color(1, 1, 1, 0.5)
	box.add_child(_footer)
	show_page("tree")

	Game.economy.soil_changed.connect(func(_t): _refresh())
	Game.economy.upgrade_bought.connect(func(_id, _lv): _refresh())
	_refresh()


func open() -> void:
	if Game.ui_open:
		return
	visible = true
	Game.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_page(page)


func show_page(p: String) -> void:
	page = p
	_tree_page.visible = p == "tree"
	_stats_page.visible = p == "stats"
	_tab_tree.button_pressed = p == "tree"
	_tab_stats.button_pressed = p == "stats"
	if p == "tree":
		_footer.text = "Click or Enter: buy  ·  Q: Stats  ·  Tab / E / Esc: close  ·  ★ = keystone (bought once, changes how you play)"
	else:
		_footer.text = "Q: Skill Tree  ·  Tab / E / Esc: close"
	_refresh()
	if not visible:
		return
	if p == "tree":
		_buttons[_selected].grab_focus()
	else:
		_tab_stats.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	Game.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		if event.is_action_pressed("open_tree") and not Game.ui_open:
			open()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("open_tree") or event.is_action_pressed("interact") \
			or event.is_action_pressed("release_mouse"):
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_Q:
		show_page("stats" if page == "tree" else "tree")
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_info_timer += delta
	if _info_timer >= 0.5:  # keep "time to afford" ticking
		_info_timer = 0.0
		_refresh()


func _tab_button(text: String, p: String) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.add_theme_font_size_override("font_size", 24)
	b.custom_minimum_size = Vector2(150, 44)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(6)
		if state == "focus":
			sb.draw_center = false
			sb.border_color = Color(1, 1, 1, 0.8)
			sb.set_border_width_all(2)
		else:
			sb.bg_color = Color(0.45, 0.34, 0.2) if state.contains("pressed") else Color(0.22, 0.17, 0.12)
		b.add_theme_stylebox_override(state, sb)
	b.pressed.connect(func(): show_page(p))
	return b


func _try_buy(id: String) -> void:
	var b: Button = _buttons[id]
	if Game.economy.buy(id):
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(1.12, 1.12), 0.07)
		tw.tween_property(b, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK)
		bought.emit(id)
	else:
		var tw := b.create_tween()
		var x := b.position.x
		for dx in [6.0, -6.0, 3.0, 0.0]:
			tw.tween_property(b, "position:x", x + dx, 0.04)


func _select(id: String) -> void:
	_selected = id
	_refresh_info()


## State of a node: "owned" (maxed or keystone bought), "ready" (affordable), "open", "locked".
func _state(id: String) -> String:
	var e := Game.economy
	var lv: int = e.levels[id]
	if Upgrades.is_maxed(id, lv):
		return "owned"
	if not e.is_unlocked(id):
		return "locked"
	if e.can_buy(id):
		return "ready"
	return "open"


func _refresh() -> void:
	var e := Game.economy
	if _stats_page and _stats_page.visible:
		_stats_page.refresh()
	_soil.text = "Soil  %s   (%s / s)" % [NumberFormat.format(e.soil), NumberFormat.format(e.soil_per_sec)]
	for id in _buttons:
		var b: Button = _buttons[id]
		var def: Dictionary = Upgrades.DEFS[id]
		var lv: int = e.levels[id]
		var st := _state(id)
		var star := "★ " if Upgrades.is_keystone(id) else ""
		var name_text: String = "???" if st == "locked" and id == "egg" else def.name
		var sub := ""
		if Upgrades.is_keystone(id):
			sub = "Owned" if lv > 0 else NumberFormat.format(e.upgrade_cost(id))
		else:
			sub = "Lv %d/%d" % [lv, def.max_level] if st == "owned" or st == "locked" \
				else "Lv %d · %s" % [lv, NumberFormat.format(e.upgrade_cost(id))]
		b.text = "%s%s\n%s" % [star, name_text, sub]
		var col: Color = {"owned": COL_OWNED, "ready": COL_READY, "open": COL_OPEN, "locked": COL_LOCKED}[st]
		if st != "owned" and st != "locked" and lv > 0:
			col = col.lerp(COL_OWNED, 0.35)  # partly levelled small nodes lean green
		_style_button(b, col, Upgrades.is_keystone(id))
		b.modulate = Color(0.6, 0.6, 0.6) if st == "locked" else Color.WHITE  # dim but opaque
	_canvas.queue_redraw()
	_refresh_info()


func _refresh_info() -> void:
	if _info_title == null:
		return
	var e := Game.economy
	var id := _selected
	var def: Dictionary = Upgrades.DEFS[id]
	var lv: int = e.levels[id]
	var st := _state(id)
	var key := Upgrades.is_keystone(id)
	var branch: String = Upgrades.BRANCH_NAMES[def.branch]
	if st == "locked" and id == "egg":
		_info_title.text = "??? · %s keystone" % branch
		_info_body.text = "Something is growing in the rich compost…"
	else:
		_info_title.text = "%s%s · %s %s" % ["★ " if key else "", def.name, branch, "keystone" if key else "· Lv %d/%d" % [lv, def.max_level]]
		var body: String = def.desc
		if not key and not Upgrades.is_maxed(id, lv):
			body += "      Now: %s  →  Next: %s" % [Upgrades.format_value(id, lv), Upgrades.format_value(id, lv + 1)]
		elif not key:
			body += "      Now: %s" % Upgrades.format_value(id, lv)
		_info_body.text = body
	match st:
		"owned":
			_info_cost.text = "Owned" if key else "Maxed"
		"locked":
			var names: Array[String] = []
			for req in def.requires:
				if e.levels[req] < 1:
					names.append(Upgrades.DEFS[req].name)
			_info_cost.text = "Locked: first buy %s.  Price %s Soil" % [" and ".join(names), NumberFormat.format(e.upgrade_cost(id))]
		"ready":
			_info_cost.text = "Price %s Soil  ·  Ready to buy!" % NumberFormat.format(e.upgrade_cost(id))
		_:
			var secs := e.seconds_to_afford(id)
			var wait := "≈ %s at your current rate" % NumberFormat.duration(secs) if is_finite(secs) else "fill the bin to start earning"
			_info_cost.text = "Price %s Soil  ·  need %s more  ·  %s" % [
				NumberFormat.format(e.upgrade_cost(id)), NumberFormat.format(e.upgrade_cost(id) - e.soil), wait]


func _draw_lines() -> void:
	var e := Game.economy
	for id in Upgrades.ORDER:
		var to: Button = _buttons[id]
		for req in Upgrades.DEFS[id].requires:
			var from: Button = _buttons[req]
			# Centre to centre; the buttons are drawn on top, so lines appear to join their edges.
			var a := from.position + NODE_SIZE / 2.0
			var b := to.position + NODE_SIZE / 2.0
			var on: bool = e.levels[req] > 0
			_canvas.draw_line(a, b, COL_LINE_ON if on else COL_LINE_OFF, 3.0 if on else 2.0, true)


func _style_button(b: Button, col: Color, keystone: bool) -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col.lightened(0.12) if state == "hover" or state == "focus" else col
		sb.set_corner_radius_all(14 if keystone else 6)
		sb.set_content_margin_all(4)
		if keystone:
			sb.border_color = Color(0.95, 0.8, 0.35)
			sb.set_border_width_all(2)
		if state == "focus":  # drawn on top of the normal box: outline only
			sb.draw_center = false
			sb.border_color = Color(1, 1, 1)
			sb.set_border_width_all(3)
		b.add_theme_stylebox_override(state, sb)


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l
