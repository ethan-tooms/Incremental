extends VBoxContainer
## Stats page (second page of the Tab menu): what is earning the most, what is holding you
## back, and lifetime numbers. Built in code; refresh() is called by the Tab menu.

const SOURCE_COLORS := {
	"you": Color(0.6, 0.75, 0.3),
	"mulchbug": Color(0.35, 0.6, 0.7),
	"wiggler": Color(0.9, 0.5, 0.55),
	"mossback": Color(0.45, 0.7, 0.35),
}

var _rows: Dictionary = {}  # source -> {bar, now, total}
var _limit: Label
var _leaf_value: Label
var _lifetime: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	custom_minimum_size = Vector2(1108, 0)

	add_child(_heading("Where your Soil comes from"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	for h in ["", "Share of Soil right now", "Now", "All time"]:
		var l := _label(h, 14)
		l.modulate = Color(1, 1, 1, 0.5)
		grid.add_child(l)
	for s in Upgrades.SOURCES:
		var name_l := _label(Upgrades.SOURCE_NAMES[s], 20)
		name_l.custom_minimum_size = Vector2(130, 0)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(520, 22)
		bar.show_percentage = false
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := StyleBoxFlat.new()
		fill.bg_color = SOURCE_COLORS[s]
		fill.set_corner_radius_all(4)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.35)
		bg.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", bg)
		var now_l := _label("", 18)
		now_l.custom_minimum_size = Vector2(170, 0)
		var total_l := _label("", 18)
		grid.add_child(name_l)
		grid.add_child(bar)
		grid.add_child(now_l)
		grid.add_child(total_l)
		_rows[s] = {"name": name_l, "bar": bar, "now": now_l, "total": total_l}
	add_child(grid)

	add_child(_heading("What's holding you back"))
	_limit = _label("", 18)
	_limit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_limit)
	_leaf_value = _label("", 16)
	_leaf_value.modulate = Color(1, 1, 1, 0.75)
	add_child(_leaf_value)

	add_child(_heading("All time"))
	_lifetime = _label("", 16)
	add_child(_lifetime)


func refresh() -> void:
	var e := Game.economy
	var now_total := 0.0
	for s in Upgrades.SOURCES:
		now_total += maxf(e.source_rate[s], 0.0)
	var life := e.lifetime_soil()
	for s in Upgrades.SOURCES:
		var row: Dictionary = _rows[s]
		var unlocked := _source_unlocked(e, s)
		var rate := maxf(e.source_rate[s], 0.0)
		var share := rate / now_total if now_total > 0.0 else 0.0
		row.bar.value = share * 100.0
		row.now.text = "%s /s  (%d%%)" % [NumberFormat.format(rate), roundi(share * 100.0)] if unlocked else "not hatched yet"
		var soil_s: float = e.stats.soil_by[s]
		row.total.text = "%s  (%d%%)" % [NumberFormat.format(soil_s), roundi(soil_s / life * 100.0) if life > 0 else 0]
		var alpha := 1.0 if unlocked else 0.4
		for key in ["name", "bar", "now", "total"]:
			row[key].modulate.a = alpha

	var gather := e.arrival_rate
	var rot := e.rot_capacity()
	var verdict := ""
	if gather <= 0.01 and e.queued == 0:
		verdict = "Nothing is in the bin. Bring leaves to start earning."
	elif e.queued > e.bin_slots() * 4 and gather >= rot * 0.9:
		verdict = "The bin is the bottleneck: leaves are piling up faster than they rot (%d waiting). Heap upgrades (Hot Heap, Extra Bin Slot, Turn the Heap) will pay off most." % e.queued
	else:
		verdict = "Gathering is the bottleneck: the bin could rot more than it gets. Hands upgrades and critters will pay off most."
	_limit.text = "Leaves arriving: %s /s   ·   Bin can rot: %s /s\n%s" % [
		String.num(gather, 2), String.num(rot, 2), verdict]
	_leaf_value.text = "Each leaf is worth %s Soil  (Rich Soil %s%s).   Bin: %d slot%s × %s s per leaf." % [
		String.num(e.leaf_value(), 1), Upgrades.format_value("yield", e.levels.yield),
		"  ×2 Worm Bin" if e.levels.worms > 0 else "", e.bin_slots(), "" if e.bin_slots() == 1 else "s",
		String.num(e.rot_time(), 2)]
	var lb: Dictionary = e.stats.leaves_by
	_lifetime.text = "Soil earned: %s   ·   Leaves composted: %s   ·   Gathered: you %s, Mulchbugs %s, Wigglers %s, Mossback %s\nHeap turns: %d   ·   Time played: %s" % [
		NumberFormat.format(life), NumberFormat.format(e.stats.leaves_composted),
		NumberFormat.format(lb.you), NumberFormat.format(lb.mulchbug), NumberFormat.format(lb.wiggler), NumberFormat.format(lb.mossback),
		e.stats.stirs, NumberFormat.duration(e.stats.play_time)]


func _source_unlocked(e: Economy, s: String) -> bool:
	match s:
		"you": return true
		"mulchbug": return e.mulchbug_count() > 0
		"wiggler": return e.wiggler_count() > 0
	return e.creatures.any(func(c): return c.species == s)


func _heading(text: String) -> Label:
	var l := _label(text.to_upper(), 15)
	l.modulate = Color(1, 1, 1, 0.55)
	return l


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l
