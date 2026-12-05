extends VBoxContainer
## Map page (fourth page of the Tab menu, Bucket 5c): the Backyard's 9 sectors laid out as they
## sit in the yard, each with how grown it is and the perk it gives when finished. Built in
## code; refresh() is called by the menu.

var _total: Label
var _cards: Dictionary = {}  # sector -> {panel, style, name, bar, pct, perk}


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	custom_minimum_size = Vector2(1108, 0)
	var heading := _label("BACKYARD MAP  ·  back fence at the top, the Meadow gate on the right", 15)
	heading.modulate = Color(1, 1, 1, 0.55)
	add_child(heading)
	_total = _label("", 22)
	add_child(_total)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	add_child(grid)
	for row in Garden.SECTOR_GRID:
		for sector in row:
			grid.add_child(_build_card(sector))


func _build_card(sector: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(362, 140)
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	style.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var top := HBoxContainer.new()
	var name := _label(Garden.SECTORS[sector].name, 22)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name)
	var pct := _label("", 22)
	top.add_child(pct)
	box.add_child(top)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 14)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Garden.SECTORS[sector].grass
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.36, 0.26, 0.17)
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	box.add_child(bar)
	var perk := _label("", 16)
	perk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(perk)
	_cards[sector] = {"style": style, "bar": bar, "pct": pct, "perk": perk}
	return card


func refresh() -> void:
	var g := Game.economy.garden
	_total.text = "Backyard growth  %d%%   ·   %d of 9 sectors grown   ·   grow every sector to open the Meadow" % [
		floori(g.growth("backyard") * 100.0 + 0.0001), g.completed.size()]
	var here := Garden.sector_at(Game.player.global_position) if Game.player else ""
	for sector in _cards:
		var c: Dictionary = _cards[sector]
		var done := g.is_complete(sector)
		var p := g.sector_progress(sector)
		c.bar.value = p * 100.0
		c.pct.text = "✓" if done else "%d%%" % floori(p * 100.0)
		var perk: String = Garden.SECTORS[sector].perk
		c.perk.text = ("✓ " + perk) if done else ("When grown: " + perk)
		c.perk.modulate = Color(0.75, 1.0, 0.55) if done else Color(1, 1, 1, 0.6)
		c.style.bg_color = Color(0.2, 0.26, 0.14) if done else Color(0.22, 0.17, 0.12)
		c.style.border_color = Color(1, 1, 1, 0.85) if sector == here else Color(0, 0, 0, 0)
	if here != "":
		_total.text += "\n(white border: where you are standing)"


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l
