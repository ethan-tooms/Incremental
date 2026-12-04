class_name Economy
extends RefCounted
## All game-state numbers for the core loop. No scene dependencies, so it can be tested headless.
## Flow: pick_up() leaves into your hands → dump() into the bin queue → tick() rots them into Soil.

signal soil_changed(total: float)
signal carry_changed(carried: int, capacity: int)
signal queue_changed(queued: int)
signal leaf_composted(value: float)
signal upgrade_bought(id: String, level: int)
signal stir_changed(active: bool)

var soil := 0.0
var carried := 0
var queued := 0
var levels: Dictionary = {}
## One entry per leaf rotting right now (at most bin_slots()): its progress 0..1.
## Each bin slot rots its own leaf, so with 3 slots three leaves rot side by side.
var slot_progress: Array[float] = []
## Turn the Heap timers (not saved: a stir is short).
var stir_time_left := 0.0
var stir_cooldown_left := 0.0
## Smoothed Soil per second from live play (used for "time to afford"). Not saved.
var soil_per_sec := 0.0
const RATE_SMOOTHING_SECONDS := 15.0


func _init() -> void:
	for id in Upgrades.ORDER:
		levels[id] = 0


func carry_capacity() -> int:
	return int(Upgrades.value("carry", levels.carry)) * int(Upgrades.value("barrow", levels.barrow))


func reach() -> float:
	return Upgrades.value("reach", levels.reach)


func walk_speed() -> float:
	return Upgrades.value("speed", levels.speed)


## Seconds between new leaves falling.
func spawn_interval() -> float:
	return Upgrades.value("shake", levels.shake)


func max_leaves() -> int:
	return Upgrades.BASE_MAX_LEAVES + Upgrades.MAX_LEAVES_PER_SHAKE * levels.shake


## 0 = no rake yet (single-leaf pickup).
func rake_radius() -> float:
	return 0.0 if levels.rake == 0 else Upgrades.value("rake_radius", levels.rake_radius)


func rot_time() -> float:
	return Upgrades.value("rot", levels.rot)


func bin_slots() -> int:
	return int(Upgrades.value("bin", levels.bin))


## Soil earned per finished leaf.
func leaf_value() -> float:
	return Upgrades.value("yield", levels.yield) * Upgrades.value("worms", levels.worms)


# --- Turn the Heap ---------------------------------------------------------------------------

func can_stir() -> bool:
	return levels.stir > 0 and stir_time_left <= 0.0 and stir_cooldown_left <= 0.0


func stir() -> bool:
	if not can_stir():
		return false
	stir_time_left = Upgrades.STIR_DURATION
	stir_cooldown_left = Upgrades.STIR_DURATION + Upgrades.STIR_COOLDOWN
	stir_changed.emit(true)
	return true


func is_stirred() -> bool:
	return stir_time_left > 0.0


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
	_fill_slots()
	carry_changed.emit(carried, carry_capacity())
	queue_changed.emit(queued)
	return n


## Advances rotting. Up to bin_slots() leaves rot at once, each taking rot_time() seconds
## (3× faster while the heap is stirred). Returns Soil earned during this tick.
## quiet = true skips per-leaf signals and the Soil/sec measurement (offline catch-up).
func tick(delta: float, quiet := false) -> float:
	var speed := 1.0
	if stir_cooldown_left > 0.0:
		var was_stirred := is_stirred()
		speed = Upgrades.STIR_MULTIPLIER if was_stirred else 1.0
		stir_time_left = maxf(stir_time_left - delta, 0.0)
		stir_cooldown_left = maxf(stir_cooldown_left - delta, 0.0)
		if was_stirred and not is_stirred():
			stir_changed.emit(false)
	var earned := 0.0
	_fill_slots()
	if not slot_progress.is_empty():
		var value := leaf_value()
		var step := delta * speed / rot_time()
		for i in slot_progress.size():
			slot_progress[i] += step
			# A finished slot starts the next waiting leaf at once (a big offline step can
			# finish several leaves in one slot).
			while slot_progress[i] >= 1.0 and queued > 0:
				slot_progress[i] -= 1.0
				queued -= 1
				earned += value
				if not quiet:
					leaf_composted.emit(value)
		_fill_slots()
		if earned > 0:
			add_soil(earned)
			queue_changed.emit(queued)
	if not quiet and delta > 0.0:
		var k := 1.0 - exp(-delta / RATE_SMOOTHING_SECONDS)
		soil_per_sec += (earned / delta - soil_per_sec) * k
	return earned


## Matches slot_progress to the leaves that can rot now: new leaves start at 0 in free slots;
## if fewer leaves remain than slots, the least-progressed (just restarted) slots empty.
func _fill_slots() -> void:
	var active := mini(queued, bin_slots())
	if slot_progress.size() > active:
		slot_progress.sort()
		slot_progress.reverse()
		slot_progress.resize(active)
	while slot_progress.size() < active:
		slot_progress.append(0.0)


func add_soil(amount: float) -> void:
	if not is_finite(amount):
		push_warning("Economy.add_soil ignored non-finite amount %s" % amount)
		return
	soil += amount
	soil_changed.emit(soil)


func upgrade_cost(id: String) -> float:
	return Upgrades.cost(id, levels[id])


## True once every node this one requires has at least one level.
func is_unlocked(id: String) -> bool:
	for req in Upgrades.DEFS[id].requires:
		if levels[req] < 1:
			return false
	return true


func can_buy(id: String) -> bool:
	return is_unlocked(id) and not Upgrades.is_maxed(id, levels[id]) and soil >= upgrade_cost(id)


## Seconds until `id` is affordable at the current Soil/sec; 0 if affordable now, INF if not earning.
func seconds_to_afford(id: String) -> float:
	var missing := upgrade_cost(id) - soil
	if missing <= 0.0:
		return 0.0
	return missing / soil_per_sec if soil_per_sec > 0.01 else INF


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	soil -= upgrade_cost(id)
	levels[id] += 1
	soil_changed.emit(soil)
	upgrade_bought.emit(id, levels[id])
	if id == "carry" or id == "barrow":
		carry_changed.emit(carried, carry_capacity())
	return true


# --- Save data -------------------------------------------------------------------------------

## Plain-data snapshot of everything this Economy owns (no objects, JSON-safe).
func to_dict() -> Dictionary:
	return {
		"soil": soil if is_finite(soil) else 0.0,
		"carried": carried,
		"queued": queued,
		"slot_progress": slot_progress.duplicate(),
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
	slot_progress.clear()
	var saved: Variant = d.get("slot_progress", [])
	if saved is Array:
		for p in saved:
			slot_progress.append(clampf(_num(p), 0.0, 0.999999))
	_fill_slots()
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
