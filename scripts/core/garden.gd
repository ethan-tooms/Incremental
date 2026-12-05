class_name Garden
extends RefCounted
## Growing the world (D48, D50, D54): the Backyard's ground is a grid of 1 m squares split into
## 9 sectors, all open from the start. Pure logic, no scene; Economy owns one (Economy.garden),
## handles the Soil side and sets the upgrade values below.
##
## A square goes: bare → sown (seed scattered, needs water) → growing (watered) → grown.
## Two passes, like Moon Sweepers' cleaning: sow with the seed bag, then water with the can.
## A sown square waits for water (also while you're away), unless the Sprinkler is bought.
## A sector counts as complete at COMPLETE_AT (98%): the last few squares fill in by themselves.

signal cells_changed(cells: PackedInt32Array)  # squares whose stage changed
signal squares_grown(count: int, bonus: float)
signal sector_completed(sector: String)

enum Cell { BARE, SOWN, GROWING, GROWN }

const GRID_MIN := -18.0  # the grid covers x and z from -18 to 18 (inside the fence at 19)
const CELL := 1.0
const N := 36  # squares per side
const SECTOR_N := 12  # squares per sector side (3 x 3 sectors)
const COMPLETE_AT := 0.98
const GROW_TIME := 30.0  # seconds from watered to grown (Green Thumb shortens it)
const SPRINKLER_DELAY := 8.0  # seconds a sown square waits before the Sprinkler waters it
const BASE_WATER_CAPACITY := 30  # squares watered per can
const BASE_BRUSH_RADIUS := 1.0  # metres
const PAINT_RATE := 3.0  # squares per second per square metre of brush
const BAG_SIZE := 20  # seeds per bag
const BAG_COST := 100.0
const BAG_GROWTH := 1.07
const SQUARE_BONUS := 2.0  # Soil per square that finishes growing
const SECTOR_BONUS := 400.0  # Soil for the first sector you finish ...
const SECTOR_BONUS_GROWTH := 1.45  # ... and this much more for each one after it

## Rows run back (z = -18) to front (z = 18); columns run left (x = -18) to right (x = 18).
const SECTOR_GRID := [
	["flower", "hedge", "herbs"],
	["bramble", "bin_yard", "lawn"],
	["oak", "veggie", "pond"],
]
const SECTORS := {
	"flower": {"name": "Flower Patch", "perk": "Leaves are worth +10%",
		"grass": Color(0.36, 0.62, 0.26), "accent": [Color(1.0, 0.62, 0.1), Color(1.0, 0.85, 0.2), Color(0.95, 0.45, 0.6)], "density": 0.8},
	"hedge": {"name": "Hedge Line", "perk": "Mulchbugs scuttle 30% faster",
		"grass": Color(0.27, 0.52, 0.22), "accent": [Color(0.9, 0.9, 0.85)], "density": 0.15},
	"herbs": {"name": "Herb Corner", "perk": "Compost rots 10% faster",
		"grass": Color(0.38, 0.58, 0.3), "accent": [Color(0.6, 0.45, 0.85), Color(0.75, 0.6, 0.95)], "density": 0.45},
	"bramble": {"name": "Bramble Edge", "perk": "You walk 8% faster",
		"grass": Color(0.3, 0.5, 0.22), "accent": [Color(0.35, 0.12, 0.3), Color(0.55, 0.15, 0.2)], "density": 0.35},
	"bin_yard": {"name": "Bin Yard", "perk": "Seed bags cost 10% less",
		"grass": Color(0.4, 0.64, 0.28), "accent": [Color(1.0, 1.0, 0.95), Color(1.0, 0.95, 0.5)], "density": 0.25},
	"lawn": {"name": "Lawn", "perk": "Grass clippings now grow on the Lawn",
		"grass": Color(0.42, 0.7, 0.28), "accent": [Color(1.0, 1.0, 1.0)], "density": 0.05},
	"oak": {"name": "Old Oak Corner", "perk": "More leaves fall in the yard",
		"grass": Color(0.32, 0.55, 0.24), "accent": [Color(0.75, 0.55, 0.35), Color(0.85, 0.3, 0.2)], "density": 0.2},
	"veggie": {"name": "Veggie Patch", "perk": "Your hands hold 5 more",
		"grass": Color(0.37, 0.6, 0.25), "accent": [Color(0.95, 0.5, 0.15), Color(0.85, 0.2, 0.15)], "density": 0.3},
	"pond": {"name": "Pond Side", "perk": "A pond appears: fill your watering can there",
		"grass": Color(0.33, 0.6, 0.32), "accent": [Color(0.45, 0.65, 1.0), Color(0.95, 0.95, 1.0)], "density": 0.4},
}

var stage := PackedByteArray()  # Cell per square
var timer := PackedFloat32Array()  # sown: seconds waiting (Sprinkler); growing: progress 0..1
var seeds := 0
var water := 0
var bags_bought := 0
var completed: Dictionary = {}  # sector -> true
var _grown: Dictionary = {}  # sector -> grown squares
var _active := {}  # squares that are sown or growing (the only ones tick() looks at)
## Set by Economy from the Garden branch of the skill tree.
var water_capacity_value := BASE_WATER_CAPACITY
var growth_speed := 1.0
var bag_discount := 1.0
var brush_radius := BASE_BRUSH_RADIUS
var sprinkler := false


func _init() -> void:
	stage.resize(N * N)
	timer.resize(N * N)
	for sector in SECTORS:
		_grown[sector] = 0


# --- Grid maths --------------------------------------------------------------------------------

static func cell_count() -> int:
	return N * N


static func sector_ids() -> Array:
	var out := []
	for row in SECTOR_GRID:
		out.append_array(row)
	return out


static func cell_center(i: int) -> Vector3:
	return Vector3(GRID_MIN + (i % N + 0.5) * CELL, 0, GRID_MIN + (i / N + 0.5) * CELL)


## The square under a point, or -1 off the grid.
static func cell_at(pos: Vector3) -> int:
	var cx := floori((pos.x - GRID_MIN) / CELL)
	var cz := floori((pos.z - GRID_MIN) / CELL)
	if cx < 0 or cz < 0 or cx >= N or cz >= N:
		return -1
	return cz * N + cx


static func sector_of(i: int) -> String:
	return SECTOR_GRID[(i / N) / SECTOR_N][(i % N) / SECTOR_N]


static func sector_at(pos: Vector3) -> String:
	var i := cell_at(pos)
	return "" if i < 0 else sector_of(i)


## Middle of a sector, on the ground.
static func sector_center(sector: String) -> Vector3:
	for r in 3:
		var c: int = SECTOR_GRID[r].find(sector)
		if c >= 0:
			var size := SECTOR_N * CELL
			return Vector3(GRID_MIN + (c + 0.5) * size, 0, GRID_MIN + (r + 0.5) * size)
	return Vector3.ZERO


static func sector_cells(sector: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in N * N:
		if sector_of(i) == sector:
			out.append(i)
	return out


static func sector_size() -> int:
	return SECTOR_N * SECTOR_N


## Squares whose centre lies within `radius` of `center`.
static func cells_in_circle(center: Vector3, radius: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x0 := clampi(floori((center.x - radius - GRID_MIN) / CELL), 0, N - 1)
	var x1 := clampi(floori((center.x + radius - GRID_MIN) / CELL), 0, N - 1)
	var z0 := clampi(floori((center.z - radius - GRID_MIN) / CELL), 0, N - 1)
	var z1 := clampi(floori((center.z + radius - GRID_MIN) / CELL), 0, N - 1)
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var i := cz * N + cx
			var c := cell_center(i)
			if Vector2(c.x - center.x, c.z - center.z).length() <= radius:
				out.append(i)
	return out


# --- Upgrade values ----------------------------------------------------------------------------

func water_capacity() -> int:
	return water_capacity_value


## Squares the brush can sow or water per second.
func paint_rate() -> float:
	return PAINT_RATE * PI * brush_radius * brush_radius


func bag_cost() -> float:
	return BAG_COST * pow(BAG_GROWTH, bags_bought) * bag_discount


func count(which: int) -> int:
	return stage.count(which)


## Seeds still needed to sow every bare square.
func seeds_wanted() -> int:
	return maxi(count(Cell.BARE) - seeds, 0)


# --- Sowing and watering -----------------------------------------------------------------------

func can_sow(i: int) -> bool:
	return seeds > 0 and stage[i] == Cell.BARE


## Sows up to `limit` bare squares from `cells` (in order). Returns how many.
func sow(cells: PackedInt32Array, limit := 1 << 30) -> int:
	var done := PackedInt32Array()
	for i in cells:
		if done.size() >= limit or seeds <= 0:
			break
		if stage[i] != Cell.BARE:
			continue
		seeds -= 1
		stage[i] = Cell.SOWN
		timer[i] = 0.0
		_active[i] = true
		done.append(i)
	if not done.is_empty():
		cells_changed.emit(done)
	return done.size()


## Waters up to `limit` sown squares from `cells`. Returns how many.
func water_cells(cells: PackedInt32Array, limit := 1 << 30) -> int:
	var done := PackedInt32Array()
	for i in cells:
		if done.size() >= limit or water <= 0:
			break
		if stage[i] != Cell.SOWN:
			continue
		water -= 1
		stage[i] = Cell.GROWING
		timer[i] = 0.0
		done.append(i)
	if not done.is_empty():
		cells_changed.emit(done)
	return done.size()


func refill() -> int:
	var added := water_capacity() - water
	water = water_capacity()
	return added


## Grows watered squares (and lets the Sprinkler water sown ones). A big step (offline) can
## carry a square from sown to grown. Returns Soil earned from grown squares and sectors.
func tick(delta: float) -> float:
	if _active.is_empty() or delta <= 0.0:
		return 0.0
	var grow_time := GROW_TIME / growth_speed
	var changed := PackedInt32Array()
	var grown := 0
	var touched := {}
	for i in _active.keys():
		var left := delta
		if stage[i] == Cell.SOWN:
			if not sprinkler:
				continue
			var wait := SPRINKLER_DELAY - timer[i]
			if left < wait:
				timer[i] += left
				continue
			left -= wait
			stage[i] = Cell.GROWING
			timer[i] = 0.0
			changed.append(i)
		var needed := (1.0 - timer[i]) * grow_time
		if left < needed:
			timer[i] += left / grow_time
			continue
		_set_grown(i)
		changed.append(i)
		grown += 1
		touched[sector_of(i)] = true
	var bonus := grown * SQUARE_BONUS
	if grown > 0:
		squares_grown.emit(grown, bonus)
	if not changed.is_empty():
		cells_changed.emit(changed)
	for sector in touched:
		bonus += _check_sector(sector)
	return bonus


func _set_grown(i: int) -> void:
	if stage[i] != Cell.GROWN:
		_grown[sector_of(i)] += 1
	stage[i] = Cell.GROWN
	timer[i] = 0.0
	_active.erase(i)


## Soil for finishing the next sector (grows with each sector already finished).
func next_sector_bonus() -> float:
	return SECTOR_BONUS * pow(SECTOR_BONUS_GROWTH, completed.size())


## At 98% a sector fills in its last squares, counts as complete and pays its bonus.
func _check_sector(sector: String) -> float:
	if completed.has(sector) or sector_progress(sector) < COMPLETE_AT:
		return 0.0
	var bonus := next_sector_bonus()
	var filled := PackedInt32Array()
	for i in sector_cells(sector):
		if stage[i] != Cell.GROWN:
			_set_grown(i)
			filled.append(i)
	completed[sector] = true
	if not filled.is_empty():
		cells_changed.emit(filled)
	sector_completed.emit(sector)
	return bonus


# --- Progress ----------------------------------------------------------------------------------

func sector_counts(sector: String) -> Vector2i:  # (grown, total)
	return Vector2i(_grown.get(sector, 0), sector_size())


func sector_progress(sector: String) -> float:
	return float(_grown.get(sector, 0)) / sector_size()


## How grown a zone is, 0..1: its share of grown squares (only the Backyard so far).
func growth(_zone := "backyard") -> float:
	var g := 0
	for sector in _grown:
		g += _grown[sector]
	return float(g) / (N * N)


func is_complete(sector: String) -> bool:
	return completed.has(sector)


## Grows every square of a zone (old saves that already bought the Garden Gate; tests).
func grow_all(_zone: String) -> void:
	for i in N * N:
		_set_grown(i)
	for sector in SECTORS:
		completed[sector] = true
	cells_changed.emit(PackedInt32Array(range(N * N)))


# --- Save data ---------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var t: Array = []
	for i in N * N:
		t.append(snappedf(timer[i], 0.001) if stage[i] == Cell.SOWN or stage[i] == Cell.GROWING else 0)
	return {"cells": Marshalls.raw_to_base64(stage), "timer": t, "seeds": seeds, "water": water,
		"bags_bought": bags_bought}


func from_dict(d: Dictionary) -> void:
	stage = PackedByteArray()
	stage.resize(N * N)
	timer = PackedFloat32Array()
	timer.resize(N * N)
	var raw: Variant = d.get("cells", "")
	var b64 := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	if raw is String and b64.search(raw) != null:
		var bytes := Marshalls.base64_to_raw(raw)
		if bytes.size() == N * N:
			stage = bytes
	var t: Variant = d.get("timer", [])
	_active.clear()
	for sector in SECTORS:
		_grown[sector] = 0
	for i in N * N:
		if stage[i] > Cell.GROWN:
			stage[i] = Cell.BARE
		if stage[i] == Cell.SOWN or stage[i] == Cell.GROWING:
			_active[i] = true
			var v: float = Economy._num(t[i]) if t is Array and i < t.size() else 0.0
			timer[i] = clampf(v, 0.0, SPRINKLER_DELAY if stage[i] == Cell.SOWN else 0.999)
		elif stage[i] == Cell.GROWN:
			_grown[sector_of(i)] += 1
	seeds = maxi(Economy._int(d.get("seeds", 0)), 0)
	water = clampi(Economy._int(d.get("water", 0)), 0, water_capacity())
	bags_bought = maxi(Economy._int(d.get("bags_bought", 0)), 0)
	completed.clear()
	for sector in SECTORS:
		if sector_progress(sector) >= COMPLETE_AT:
			completed[sector] = true
	cells_changed.emit(PackedInt32Array(range(N * N)))
