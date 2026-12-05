extends Control
## Heads-up display: Soil, carry meter, bin status, interaction prompt, toasts.

var player: Node  # set by main.gd

var _soil: Label
var _carry: Label
var _carry_bar: ProgressBar
var _bin: Label
const MAX_SLOT_BARS := 8  # 4 Extra Bin Slot + 4 Roomy Heap
var _slot_bars: Array[ProgressBar] = []
var _prompt: Label
var _toast: Label
var _toast_tween: Tween
var _rate: Label
var _rate_timer := 0.0
var _growth: Label
var _garden: Label
var _streak: Label  # gathering streak (Bucket 5d), above the tool hint
var _streak_note_left := 0.0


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
	for i in MAX_SLOT_BARS:  # one bar per bin slot; each slot rots its own leaf
		_slot_bars.append(_bar(Vector2(-324, 48 + i * 16), Control.PRESET_TOP_RIGHT, Color(0.55, 0.38, 0.2)))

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

	var help := _label("WASD/Arrows move · Mouse look · 1/2/3 or wheel: tool · Left click: use tool · E: use · Tab: skill tree · Esc: free mouse", 14)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help.offset_left = 16
	help.offset_top = -30
	help.offset_right = 900
	help.modulate = Color(1, 1, 1, 0.6)

	var e := Game.economy
	e.soil_changed.connect(func(_t): _refresh())
	e.carry_changed.connect(func(_c, _cap): _refresh())
	e.queue_changed.connect(func(_q): _refresh())
	e.upgrade_bought.connect(func(_id, _lv): _refresh())
	e.stir_changed.connect(func(_on): _refresh())

	_rate = _label("", 16)
	_rate.position = Vector2(26, 58)
	_rate.modulate = Color(1, 1, 1, 0.7)

	_growth = _label("", 18)  # Backyard growth %
	_growth.position = Vector2(26, 84)
	_growth.modulate = Color(0.7, 1.0, 0.55)
	_garden = _label("", 16)  # what the held tool does, above the hotbar
	_garden.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_garden.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_garden.offset_left = -320
	_garden.offset_right = 320
	_garden.offset_top = -222
	_garden.offset_bottom = -198
	_streak = _label("", 24)
	_streak.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_streak.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT  # just right of the hotbar
	_streak.offset_left = 162
	_streak.offset_right = 560
	_streak.offset_top = -164
	_streak.offset_bottom = -132
	_streak.pivot_offset = Vector2(0, 16)
	_streak.modulate = Color(1.0, 0.85, 0.35)
	e.streak_changed.connect(_on_streak)
	e.streak_paid.connect(_on_streak_paid)
	var hotbar := preload("res://scripts/ui/hotbar.gd").new()
	add_child(hotbar)
	hotbar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar.offset_left = -148
	hotbar.offset_right = 148
	hotbar.offset_top = -194
	hotbar.offset_bottom = -102
	_garden.modulate = Color(1, 1, 1, 0.8)
	_refresh()


func _process(delta: float) -> void:
	var e := Game.economy
	var slots := e.bin_slots()
	for i in _slot_bars.size():
		var bar := _slot_bars[i]
		bar.visible = i < slots
		bar.value = e.slot_progress[i] * 100.0 if i < e.slot_progress.size() else 0.0
	_rate_timer += delta
	if _rate_timer >= 0.5:
		_rate_timer = 0.0
		_rate.text = "%s Soil / s" % NumberFormat.format(e.soil_per_sec)
	var prompt := ""
	if player and player.nearby and not Game.ui_open:
		prompt = player.nearby.get_prompt()
	_prompt.text = prompt
	var g := e.garden
	_growth.text = "Backyard growth  %d%%" % floori(g.growth("backyard") * 100.0 + 0.0001)
	if player:
		var sector := Garden.sector_at(player.global_position)
		if sector != "":
			_growth.text += "   ·   %s  %s" % [Garden.SECTORS[sector].name,
				"✓" if g.is_complete(sector) else "%d%%" % floori(g.sector_progress(sector) * 100.0)]
	if _streak_note_left > 0.0:
		_streak_note_left -= delta
		if _streak_note_left <= 0.0:
			_show_streak(e.streak)
	match Game.tool:
		"hands": _garden.text = "Hands  ·  click a leaf to pick it up"
		"seeds": _garden.text = "Seed bag  ·  hold left click to sow the ground"
		_: _garden.text = "Watering can  ·  hold left click to water sown ground"


func _on_streak(n: int) -> void:
	if _streak_note_left > 0.0:
		return
	_show_streak(n)
	if n >= 2:
		_streak.scale = Vector2(1.15, 1.15)
		create_tween().tween_property(_streak, "scale", Vector2.ONE, 0.12)


func _show_streak(n: int) -> void:
	var e := Game.economy
	_streak.text = "Streak ×%d   +%d%%" % [n, roundi((e.streak_mult() - 1.0) * 100.0)] if n >= 2 else ""


func _on_streak_paid(amount: float) -> void:
	_streak.text = "+%s Soil streak bonus" % NumberFormat.format(amount)
	_streak_note_left = 1.6


func toast(text: String, hold := 1.2) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(hold)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func _refresh() -> void:
	var e := Game.economy
	_soil.text = "Soil  %s" % NumberFormat.format(e.soil)
	_carry.text = "Carrying  %d / %d" % [e.carried, e.carry_capacity()]
	if e.carried_clippings > 0:
		_carry.text += "  (%d clipping%s)" % [e.carried_clippings, "" if e.carried_clippings == 1 else "s"]
	_carry_bar.value = 100.0 * e.carried / e.carry_capacity()
	_bin.text = "Bin: %d rotting  (%s s each, %d at a time)%s" % [e.queued, String.num(e.rot_time(), 2), e.bin_slots(),
		"  ×%d TURNED!" % int(Upgrades.STIR_MULTIPLIER) if e.is_stirred() else ""]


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
