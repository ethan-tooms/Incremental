class_name Economy
extends RefCounted
## All game-state numbers for the core loop. No scene dependencies, so it can be tested headless.
## Flow: pick_up() leaves into your hands → dump() into the bin queue → tick() rots them into Soil.

signal soil_changed(total: float)
signal carry_changed(carried: int, capacity: int)
signal queue_changed(queued: int)
signal leaf_composted(value: float)
signal upgrade_bought(id: String, level: int)

const LEAF_VALUE := 1.0

var soil := 0.0
var carried := 0
var queued := 0
var levels: Dictionary = {}
## Progress (0..1) toward the next leaf finishing.
var rot_progress := 0.0


func _init() -> void:
	for id in Upgrades.ORDER:
		levels[id] = 0


func carry_capacity() -> int:
	return int(Upgrades.value("carry", levels.carry))


func reach() -> float:
	return Upgrades.value("reach", levels.reach)


func rot_time() -> float:
	return Upgrades.value("rot", levels.rot)


func bin_slots() -> int:
	return int(Upgrades.value("bin", levels.bin))


func can_pick_up() -> bool:
	return carried < carry_capacity()


## Adds up to n leaves to your hands; returns how many fit.
func pick_up(n := 1) -> int:
	var taken := mini(n, carry_capacity() - carried)
	if taken > 0:
		carried += taken
		carry_changed.emit(carried, carry_capacity())
	return taken


## Empties your hands into the bin queue; returns how many were dumped.
func dump() -> int:
	var n := carried
	if n == 0:
		return 0
	carried = 0
	queued += n
	carry_changed.emit(carried, carry_capacity())
	queue_changed.emit(queued)
	return n


## Advances rotting. Up to bin_slots() leaves rot at once, each taking rot_time() seconds.
## Returns Soil earned during this tick.
## quiet = true skips the per-leaf leaf_composted signal (used for offline catch-up).
func tick(delta: float, quiet := false) -> float:
	if queued == 0:
		rot_progress = 0.0
		return 0.0
	var earned := 0.0
	rot_progress += delta * mini(queued, bin_slots()) / rot_time()
	while rot_progress >= 1.0 and queued > 0:
		rot_progress -= 1.0
		queued -= 1
		earned += LEAF_VALUE
		if not quiet:
			leaf_composted.emit(LEAF_VALUE)
	if queued == 0:
		rot_progress = 0.0
	if earned > 0:
		add_soil(earned)
		queue_changed.emit(queued)
	return earned


func add_soil(amount: float) -> void:
	if not is_finite(amount):
		push_warning("Economy.add_soil ignored non-finite amount %s" % amount)
		return
	soil += amount
	soil_changed.emit(soil)


func upgrade_cost(id: String) -> float:
	return Upgrades.cost(id, levels[id])


func can_buy(id: String) -> bool:
	return not Upgrades.is_maxed(id, levels[id]) and soil >= upgrade_cost(id)


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	soil -= upgrade_cost(id)
	levels[id] += 1
	soil_changed.emit(soil)
	upgrade_bought.emit(id, levels[id])
	if id == "carry":
		carry_changed.emit(carried, carry_capacity())
	return true


# --- Save data -------------------------------------------------------------------------------

## Plain-data snapshot of everything this Economy owns (no objects, JSON-safe).
func to_dict() -> Dictionary:
	return {
		"soil": soil if is_finite(soil) else 0.0,
		"carried": carried,
		"queued": queued,
		"rot_progress": rot_progress,
		"levels": levels.duplicate(),
	}


## Restores from to_dict() output. Missing or bad values fall back to safe defaults, so a
## hand-edited or partly broken save can't put the game in an impossible state.
## Emits the change signals so the HUD and bin update.
func from_dict(d: Dictionary) -> void:
	var lv: Dictionary = d.get("levels", {}) if d.get("levels") is Dictionary else {}
	for id in Upgrades.ORDER:
		levels[id] = clampi(_int(lv.get(id, 0)), 0, int(Upgrades.DEFS[id].max_level))
	soil = maxf(_num(d.get("soil", 0.0)), 0.0)
	carried = clampi(_int(d.get("carried", 0)), 0, carry_capacity())
	queued = maxi(_int(d.get("queued", 0)), 0)
	rot_progress = clampf(_num(d.get("rot_progress", 0.0)), 0.0, 0.999999) if queued > 0 else 0.0
	soil_changed.emit(soil)
	carry_changed.emit(carried, carry_capacity())
	queue_changed.emit(queued)


static func _num(v: Variant) -> float:
	if v is float or v is int:
		var f := float(v)
		return f if is_finite(f) else 0.0
	return 0.0


static func _int(v: Variant) -> int:
	return int(clampf(_num(v), -1e15, 1e15))  # keep int() away from overflow
