extends Control
## Tab menu: Skill Tree page, Stats page, Creatures page, Map page and Collection Book. Tab anywhere or E at
## the stand opens it; Tab / E / Esc closes; Q or the page buttons switch pages.
## Click a node (or focus it and press Enter) to buy.
## Hover or focus a node to see what it does, its price and how long until you can afford it.
## The tree pans and zooms (D38): drag empty space or WASD to pan, mouse wheel to zoom, Home to
## fit everything; branch buttons jump to a branch. It grows with every zone.

signal bought(id: String)

const STEP := Vector2(132, 90)
const NODE_SIZE := Vector2(118, 52)
const TOP := 34.0  # room for branch titles
const VIEW_SIZE := Vector2(1108, 372)
const ZOOM_MIN := 0.45
const ZOOM_MAX := 1.6
const PAN_SPEED := 700.0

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
var _creatures_page: VBoxContainer
var _tab_creatures: Button
var _map_page: VBoxContainer
var _tab_map: Button
var _book_page: VBoxContainer
var _tab_book: Button
var _footer: Label
var page := "tree"
const PAGES := ["tree", "stats", "creatures", "map", "book"]
var _view: Control  # clipping window onto the tree canvas
var pan := Vector2.ZERO
var zoom := 1.0
var _dragging := false
var _pan_tween: Tween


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
	_tab_creatures = _tab_button("Creatures", "creatures")
	header.add_child(_tab_creatures)
	_tab_map = _tab_button("Map", "map")
	header.add_child(_tab_map)
	_tab_book = _tab_button("Collection", "book")
	header.add_child(_tab_book)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_soil = _label("", 22)
	_soil.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_soil)
	box.add_child(header)

	_tree_page = VBoxContainer.new()
	_tree_page.add_theme_constant_override("separation", 8)
	box.add_child(_tree_page)

	var jumps := HBoxContainer.new()
	jumps.add_theme_constant_override("separation", 6)
	var jl := _label("Jump to:", 14)
	jl.modulate = Color(1, 1, 1, 0.55)
	jumps.add_child(jl)
	for branch in Upgrades.BRANCHES:
		var jb := Button.new()
		jb.text = Upgrades.BRANCH_NAMES[branch]
		jb.add_theme_font_size_override("font_size", 14)
		jb.focus_mode = Control.FOCUS_NONE  # keep keyboard focus on the tree
		jb.pressed.connect(func(): center_on(branch_center(branch), 1.0))
		jumps.add_child(jb)
	var fit := Button.new()
	fit.text = "Show all (Home)"
	fit.add_theme_font_size_override("font_size", 14)
	fit.focus_mode = Control.FOCUS_NONE
	fit.pressed.connect(fit_all)
	jumps.add_child(fit)
	_tree_page.add_child(jumps)

	_view = Control.new()
	_view.custom_minimum_size = VIEW_SIZE
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_view.gui_input.connect(_on_view_input)
	var view_bg := ColorRect.new()
	view_bg.color = Color(0, 0, 0, 0.18)
	view_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(view_bg)
	_tree_page.add_child(_view)
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_lines)
	_view.add_child(_canvas)

	for branch in Upgrades.BRANCHES:
		var c := branch_center(branch)
		var top_row := INF
		for id in Upgrades.ORDER:
			if Upgrades.DEFS[id].branch == branch:
				top_row = minf(top_row, Upgrades.DEFS[id].grid.y)
		var bl := _label(Upgrades.BRANCH_NAMES[branch].to_upper(), 16)
		bl.modulate = Color(1, 1, 1, 0.55)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.position = Vector2(c.x - 100, TOP + top_row * STEP.y - 28)
		bl.size = Vector2(200, 24)
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_canvas.add_child(bl)

	for id in Upgrades.ORDER:
		var b := Button.new()
		b.position = Vector2(0, TOP) + Upgrades.DEFS[id].grid * STEP
		b.size = NODE_SIZE
		b.pivot_offset = NODE_SIZE / 2.0
		b.add_theme_font_size_override("font_size", 13)
		b.mouse_filter = Control.MOUSE_FILTER_PASS  # wheel/drag still reach the view
		b.clip_text = true
		b.pressed.connect(_try_buy.bind(id))
		b.focus_entered.connect(_select.bind(id))
		b.focus_entered.connect(_keep_visible.bind(b))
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
	_stats_page.custom_minimum_size.y = VIEW_SIZE.y + 30 + info.custom_minimum_size.y + 16
	_creatures_page = preload("res://scripts/ui/creatures_page.gd").new()
	_creatures_page.visible = false
	box.add_child(_creatures_page)
	_creatures_page.custom_minimum_size.y = _stats_page.custom_minimum_size.y
	_map_page = preload("res://scripts/ui/map_page.gd").new()
	_map_page.visible = false
	box.add_child(_map_page)
	_map_page.custom_minimum_size.y = _stats_page.custom_minimum_size.y
	_book_page = preload("res://scripts/ui/book_page.gd").new()
	_book_page.visible = false
	box.add_child(_book_page)
	_book_page.custom_minimum_size.y = _stats_page.custom_minimum_size.y

	_footer = _label("", 14)
	_footer.modulate = Color(1, 1, 1, 0.5)
	box.add_child(_footer)
	show_page("tree")
	center_on(Vector2(VIEW_SIZE.x / 2.0, VIEW_SIZE.y / 2.0), 1.0, false)  # start on the Backyard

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
	_creatures_page.visible = p == "creatures"
	_tab_creatures.button_pressed = p == "creatures"
	_map_page.visible = p == "map"
	_tab_map.button_pressed = p == "map"
	_book_page.visible = p == "book"
	_tab_book.button_pressed = p == "book"
	_tab_tree.button_pressed = p == "tree"
	_tab_stats.button_pressed = p == "stats"
	if p == "tree":
		_footer.text = "Click / Enter: buy  ·  Drag or WASD: pan  ·  Wheel: zoom  ·  Home: show all  ·  Q: next page  ·  Tab / E / Esc: close  ·  ★ keystone"
	else:
		_footer.text = "Q: next page  ·  Tab / E / Esc: close"
	_refresh()
	if not visible:
		return
	if p == "tree":
		_buttons[_selected].grab_focus()
	elif p == "stats":
		_tab_stats.grab_focus()
	elif p == "creatures":
		_tab_creatures.grab_focus()
	elif p == "map":
		_tab_map.grab_focus()
	else:
		_tab_book.grab_focus()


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
		show_page(PAGES[(PAGES.find(page) + 1) % PAGES.size()])
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_HOME and page == "tree":
		fit_all()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	if page == "tree":  # WASD pans (arrow keys stay for moving focus between nodes)
		var dir := Vector2.ZERO
		if Input.is_physical_key_pressed(KEY_A): dir.x += 1
		if Input.is_physical_key_pressed(KEY_D): dir.x -= 1
		if Input.is_physical_key_pressed(KEY_W): dir.y += 1
		if Input.is_physical_key_pressed(KEY_S): dir.y -= 1
		if dir != Vector2.ZERO:
			_set_view(pan + dir * PAN_SPEED * delta, zoom)
	_info_timer += delta
	if _info_timer >= 0.5:  # keep "time to afford" ticking
		_info_timer = 0.0
		_refresh()


# --- Pan and zoom ---------------------------------------------------------------------------

## Where a branch's nodes sit (canvas coordinates, unzoomed).
func branch_center(branch: String) -> Vector2:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for id in Upgrades.ORDER:
		if Upgrades.DEFS[id].branch == branch:
			var p := _node_pos(id) + NODE_SIZE / 2.0
			lo = lo.min(p)
			hi = hi.max(p)
	return (lo + hi) / 2.0


func _node_pos(id: String) -> Vector2:
	return Vector2(0, TOP) + Upgrades.DEFS[id].grid * STEP


## Bounds of the whole tree (canvas coordinates).
func tree_bounds() -> Rect2:
	var r := Rect2(_node_pos(Upgrades.ORDER[0]), NODE_SIZE)
	for id in Upgrades.ORDER:
		r = r.merge(Rect2(_node_pos(id), NODE_SIZE))
	return r.grow_individual(0, 30, 0, 0)  # room for branch titles


## Zooms out (or in) so every node fits in the view.
func fit_all() -> void:
	var b := tree_bounds().grow(16)
	var z := clampf(minf(VIEW_SIZE.x / b.size.x, VIEW_SIZE.y / b.size.y), ZOOM_MIN, ZOOM_MAX)
	center_on(b.get_center(), z)


## Moves the view so `point` (canvas coordinates) is in the middle.
func center_on(point: Vector2, z: float, animate := true) -> void:
	var target := VIEW_SIZE / 2.0 - point * z
	if _pan_tween:
		_pan_tween.kill()
	if not animate or not is_inside_tree():
		_set_view(target, z)
		return
	_pan_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pan_tween.tween_method(func(v: Vector2): _set_view(v, zoom), pan, target, 0.3)
	_pan_tween.tween_method(func(v: float): _set_view(pan, v), zoom, z, 0.3)


func _set_view(p: Vector2, z: float) -> void:
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)
	# Keep at least part of the tree on screen.
	var b := tree_bounds()
	var lo := VIEW_SIZE * 0.5 - b.end * zoom
	var hi := VIEW_SIZE * 0.5 - b.position * zoom
	pan = p.clamp(lo, hi)
	_canvas.position = pan
	_canvas.scale = Vector2(zoom, zoom)


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var factor := 1.12 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12
			var new_zoom := clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)
			var anchor := (mb.position - pan) / zoom  # keep the point under the cursor still
			_set_view(mb.position - anchor * new_zoom, new_zoom)
		_view.accept_event()
	elif event is InputEventMouseMotion and _dragging:
		if _pan_tween:
			_pan_tween.kill()
		_set_view(pan + (event as InputEventMouseMotion).relative, zoom)
		_view.accept_event()


## When keyboard/gamepad focus moves to a node off-screen, glide it into view.
func _keep_visible(b: Button) -> void:
	var r := Rect2(pan + b.position * zoom, NODE_SIZE * zoom)
	if not Rect2(Vector2.ZERO, VIEW_SIZE).grow(-12).encloses(r):
		center_on(b.position + NODE_SIZE / 2.0, zoom)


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
	if _creatures_page and _creatures_page.visible:
		_creatures_page.refresh()
	if _map_page and _map_page.visible:
		_map_page.refresh()
	if _book_page and _book_page.visible:
		_book_page.refresh()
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
		_fit_font(b, star + name_text)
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


## Shrinks a node's font until its longest line fits (e.g. "★ Compost Chute").
func _fit_font(b: Button, line: String) -> void:
	var font := b.get_theme_font("font")
	var size := 13
	while size > 9 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > NODE_SIZE.x - 14:
		size -= 1
	b.add_theme_font_size_override("font_size", size)
