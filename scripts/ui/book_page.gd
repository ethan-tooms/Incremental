extends VBoxContainer
## Collection Book (fifth page of the Tab menu, Bucket 5d): every find, set by set. Finds you
## have show in colour with their name and a line about them; the rest are dark silhouettes.
## A finished set says so and gives +10% Soil. Built in code; refresh() is called by the menu.

var _summary: Label
var _sets: Dictionary = {}  # set id -> {title, cards: {id: {icon, name, desc, style}}}


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	custom_minimum_size = Vector2(1108, 0)
	var heading := _label("COLLECTION BOOK  ·  finds turn up now and then as you pick things up", 15)
	heading.modulate = Color(1, 1, 1, 0.55)
	add_child(heading)
	_summary = _label("", 20)
	add_child(_summary)
	for set_id in Finds.set_ids():
		var title := _label("", 20)
		add_child(title)
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		add_child(grid)
		var cards := {}
		for it in Finds.SETS[set_id].items:
			cards[it.id] = _build_card(it, grid)
		_sets[set_id] = {"title": title, "cards": cards}


func _build_card(it: Dictionary, grid: GridContainer) -> Dictionary:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(270, 74)
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(8)
	style.set_content_margin_all(6)
	card.add_theme_stylebox_override("panel", style)
	grid.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var icon := FindIcon.new()
	icon.shape = it.shape
	icon.color = it.color
	icon.custom_minimum_size = Vector2(62, 62)
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)
	var name := _label("", 17)
	text.add_child(name)
	var desc := _label("", 13)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.modulate = Color(1, 1, 1, 0.65)
	text.add_child(desc)
	return {"icon": icon, "name": name, "desc": desc, "style": style}


func refresh() -> void:
	var e := Game.economy
	_summary.text = "%d of 16 found   ·   your finds add +%d%% Soil from leaves and clippings   ·   a duplicate is traded for %d seeds" % [
		e.found.size(), roundi((Finds.bonus(e.found) - 1.0) * 100.0), Economy.DUPLICATE_SEEDS]
	for set_id in _sets:
		var entry: Dictionary = _sets[set_id]
		var n := Finds.count_in(e.found, set_id)
		var total: int = Finds.SETS[set_id].items.size()
		var done := n == total
		var where := "" if set_id == "backyard" or e.meadow_open() else "   ·   turns up once the Meadow opens"
		entry.title.text = "%s   %d/%d%s" % [Finds.SETS[set_id].name, n, total,
			"   ·   ✓ set complete: +%d%% Soil" % roundi(Finds.PER_SET * 100.0) if done else
			"   ·   finish the set for +%d%% Soil" % roundi(Finds.PER_SET * 100.0)] + where
		entry.title.modulate = Color(0.75, 1.0, 0.55) if done else Color.WHITE
		for id in entry.cards:
			var c: Dictionary = entry.cards[id]
			var have := e.found.has(id)
			var it := Finds.item(id)
			c.icon.found = have
			c.icon.queue_redraw()
			c.name.text = it.name if have else "???"
			c.desc.text = it.desc if have else "Not found yet"
			c.style.bg_color = Color(0.26, 0.2, 0.13) if have else Color(0.17, 0.13, 0.1)


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l


## A find's symbol, drawn with simple shapes; a dark silhouette until you find it.
class FindIcon extends Control:
	var shape := "orb"
	var color := Color.WHITE
	var found := false

	func _draw() -> void:
		var c := size / 2.0
		var k := minf(size.x, size.y) / 64.0
		var col := color if found else Color(0.08, 0.06, 0.05)
		var dark := col.darkened(0.35) if found else Color(0.05, 0.04, 0.03)
		draw_circle(c, 30 * k, Color(1, 1, 1, 0.06))
		match shape:
			"spiral":
				var pts := PackedVector2Array()
				for i in 60:
					var a := i * 0.32
					pts.append(c + Vector2(cos(a), sin(a)) * (2.0 + i * 0.36) * k)
				draw_circle(c, 22 * k, col)
				draw_polyline(pts, dark, 2.5 * k)
			"cap":
				draw_arc(c + Vector2(0, 6) * k, 18 * k, PI, TAU, 24, col, 14 * k)
				draw_line(c + Vector2(0, -6) * k, c + Vector2(0, -14) * k, dark, 3 * k)
			"feather":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-16, 18) * k, c + Vector2(-6, -4) * k,
					c + Vector2(12, -20) * k, c + Vector2(6, 2) * k]), col)
				draw_line(c + Vector2(-20, 22) * k, c + Vector2(12, -20) * k, dark, 2 * k)
			"orb":
				draw_circle(c, 18 * k, col)
				draw_circle(c + Vector2(-6, -6) * k, 5 * k, col.lightened(0.5) if found else col)
			"ring":
				draw_arc(c, 16 * k, 0, TAU, 28, col, 8 * k)
				for i in 12:
					var a := TAU * i / 12.0
					draw_circle(c + Vector2(cos(a), sin(a)) * 20 * k, 2.5 * k, col)
			"button":
				draw_circle(c, 20 * k, col)
				draw_arc(c, 16 * k, 0, TAU, 28, dark, 2 * k)
				for p in [Vector2(-5, -5), Vector2(5, -5), Vector2(-5, 5), Vector2(5, 5)]:
					draw_circle(c + p * k, 2.6 * k, dark)
			"cone":
				for row in 5:
					for i in row + 1:
						draw_circle(c + Vector2((i - row / 2.0) * 7, -16 + row * 8) * k, 4.5 * k, col)
				draw_circle(c + Vector2(0, 24) * k, 3 * k, dark)
			"bug":
				draw_circle(c + Vector2(0, 3) * k, 16 * k, col)
				draw_circle(c + Vector2(0, -14) * k, 7 * k, dark)
				draw_line(c + Vector2(0, -10) * k, c + Vector2(0, 19) * k, dark, 2 * k)
				for p in [Vector2(-7, -2), Vector2(7, 4), Vector2(-6, 10), Vector2(6, -6)]:
					draw_circle(c + p * k, 2.8 * k, dark)
			"clover":
				for p in [Vector2(-7, -7), Vector2(7, -7), Vector2(-7, 7), Vector2(7, 7)]:
					draw_circle(c + p * k, 9 * k, col)
				draw_line(c + Vector2(4, 8) * k, c + Vector2(14, 24) * k, dark, 2.5 * k)
			"puff":
				for i in 16:
					var a := TAU * i / 16.0
					draw_line(c + Vector2(0, -4) * k, c + Vector2(0, -4) * k + Vector2(cos(a), sin(a)) * 16 * k, col, 1.5 * k)
				draw_line(c + Vector2(0, -4) * k, c + Vector2(0, 26) * k, Color(0.4, 0.6, 0.3) if found else dark, 2 * k)
			"horseshoe":
				draw_arc(c, 17 * k, PI * 0.85, PI * 2.15, 24, col, 8 * k)
			"drop":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, 20) * k, c + Vector2(-16, -2) * k,
					c + Vector2(-10, -14) * k, c + Vector2(10, -14) * k, c + Vector2(16, -2) * k]), col)
				draw_circle(c + Vector2(0, -16) * k, 5 * k, Color(0.3, 0.6, 0.25) if found else dark)
