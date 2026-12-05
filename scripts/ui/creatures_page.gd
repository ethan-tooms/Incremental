extends VBoxContainer
## Creatures page (third page of the Tab menu): one card per hatched creature with its level,
## progress to the next level, stats and skill. Built in code; refresh() is called by the menu.

const CARD_COLORS := {"mossback": Color(0.32, 0.52, 0.24)}

var _empty: Label
var _cards: VBoxContainer
var _card_count := -1


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	custom_minimum_size = Vector2(1108, 0)
	var heading := _label("YOUR CREATURES", 15)
	heading.modulate = Color(1, 1, 1, 0.55)
	add_child(heading)
	_empty = _label("", 20)
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_empty)
	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override("separation", 10)
	add_child(_cards)


func refresh() -> void:
	var e := Game.economy
	_empty.visible = e.creatures.is_empty()
	if e.creatures.is_empty():
		if e.levels.egg == 0:
			_empty.text = "No creatures yet. Rich compost is said to hatch strange things…"
		elif not e.meadow_open():
			_empty.text = "The Mystery Egg sits by the bin, warm and wobbling. Grow the Backyard to 100% to open the Meadow: it will hatch when you first step in."
		else:
			_empty.text = "The Mystery Egg is ready. Step into the Meadow and it will hatch!"
	if _card_count != e.creatures.size():
		for c in _cards.get_children():
			c.queue_free()
		for i in e.creatures.size():
			_cards.add_child(_build_card(e.creatures[i].species))
		_card_count = e.creatures.size()
	for i in e.creatures.size():
		_fill_card(_cards.get_child(i), i)


func _build_card(species: String) -> PanelContainer:
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.22, 0.17, 0.12)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(14)
	card.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)
	var icon := PanelContainer.new()  # placeholder portrait (art pass later)
	icon.custom_minimum_size = Vector2(96, 96)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var isb := StyleBoxFlat.new()
	isb.bg_color = CARD_COLORS.get(species, Color(0.4, 0.4, 0.4))
	isb.set_corner_radius_all(48)
	icon.add_theme_stylebox_override("panel", isb)
	var initial := _label(Creatures.species_name(species).left(1), 44)
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.add_child(initial)
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(_label("", 26))  # 0 title
	col.add_child(_label("", 16))  # 1 subtitle
	var bar := ProgressBar.new()  # 2 level progress
	bar.custom_minimum_size = Vector2(0, 18)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.6, 0.8, 0.35)
	fill.set_corner_radius_all(4)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.35)
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)
	col.add_child(bar)
	col.add_child(_label("", 16))  # 3 progress text
	col.add_child(_label("", 18))  # 4 stats
	var skill := _label("", 16)  # 5 skill
	skill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skill.modulate = Color(1, 1, 1, 0.8)
	col.add_child(skill)
	return card


func _fill_card(card: PanelContainer, i: int) -> void:
	var e := Game.economy
	var c: Dictionary = e.creatures[i]
	var sp: Dictionary = Creatures.SPECIES[c.species]
	var col := card.get_child(0).get_child(1)
	var lv: int = c.level
	col.get_child(0).text = "%s   Lv %d" % [sp.name, lv]
	col.get_child(1).text = "%s creature  ·  %s  ·  hauled %s items" % [sp.biome, sp.skill, NumberFormat.format(c.hauled)]
	col.get_child(2).value = Creatures.level_progress(c.species, c.xp) * 100.0
	if lv >= Creatures.MAX_LEVEL:
		col.get_child(3).text = "Max level!"
	else:
		col.get_child(3).text = "%s more deliveries to level %d (levels up by hauling)" % [
			NumberFormat.format(Creatures.xp_to_next(c.species, c.xp)), lv + 1]
	var stats := "Carries %d  ·  Speed %s m/s" % [e.creature_capacity(i), String.num(e.creature_speed(i), 1)]
	if lv < Creatures.MAX_LEVEL:
		stats += "      Next level: carries %d, %s m/s" % [Creatures.capacity(c.species, lv + 1),
			String.num(Creatures.speed(c.species, lv + 1), 1)]
	col.get_child(4).text = stats
	col.get_child(5).text = "Skill — %s: %s" % [sp.skill, sp.desc]


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l
