class_name Economy
extends RefCounted
## All game-state numbers for the core loop. No scene dependencies, so it can be tested headless.
## Flow: pick_up() leaves into your hands → dump() into the bin queue → tick() rots them into Soil.
## Critters add leaves to the bin directly with add_to_bin(). The bin remembers who brought
## what (queue_share), so the stats page can show which source earns the most.

signal soil_changed(total: float)
signal carry_changed(carried: int, capacity: int)
signal queue_changed(queued: int)
signal leaf_composted(value: float)
signal upgrade_bought(id: String, level: int)
signal stir_changed(active: bool)
signal creature_hatched(index: int)
signal creature_leveled(index: int, level: int)
signal streak_changed(streak: int)
signal streak_paid(amount: float)
signal find_made(id: String, is_new: bool)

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
## How many of the queued leaves came from each source (floats; they sum to `queued`).
var queue_share: Dictionary = {}
## Lifetime numbers for the stats page (saved).
var stats: Dictionary = {}
## Smoothed Soil per second per source, and leaves per second arriving at the bin. Not saved.
var source_rate: Dictionary = {}
var arrival_rate := 0.0
## Of the leaves in your hands / in the bin, how many are grass clippings (worth clipping_mult()).
var carried_clippings := 0
var queued_clippings := 0.0
var _arrived_this_tick := 0
## Hatched creatures, plain data from Creatures.make() (saved). Empty until the Egg hatches.
var creatures: Array[Dictionary] = []
## The Backyard's ground squares, seeds and water (Bucket 5c, D54). Saved.
var garden := Garden.new()
## Soil earned from squares and sectors finishing (not part of Soil/sec). Not saved.
var garden_bonus_total := 0.0
const LAWN_PATCHES := 2
## Gathering streaks (Bucket 5d, unlocked by the Gathering Streak keystone): pickups less than
## streak_window() s apart build a streak that makes what you pick up worth up to
## +streak_bonus_max(), reached at STREAK_MAX + 1 in a row; paid when you dump or hand over.
const STREAK_MAX := 20
var streak := 0
var _streak_left := 0.0
var carried_extra := 0.0  # bonus leaf-worths riding on what you carry. Not saved.
var streak_bonus_total := 0.0  # Soil paid by streaks (not part of Soil/sec). Not saved.
## Finds (Bucket 5d): id -> true. Saved.
var found: Dictionary = {}
const DUPLICATE_SEEDS := 5  # a find you already have is traded for this many seeds
var rng := RandomNumberGenerator.new()
## Random yard events (Bucket 5d). Not saved: the timer restarts each session.
var events := YardEvents.new()
var events_bonus_total := 0.0  # Soil from golden leaves and gifts (not part of Soil/sec). Not saved.


func _init() -> void:
	for id in Upgrades.ORDER:
		levels[id] = 0
	_reset_stats()


func _reset_stats() -> void:
	stats = {"soil_by": {}, "leaves_by": {}, "leaves_composted": 0, "stirs": 0, "play_time": 0.0, "best_streak": 0}
	for s in Upgrades.SOURCES:
		stats.soil_by[s] = 0.0
		stats.leaves_by[s] = 0
		queue_share[s] = 0.0
		source_rate[s] = 0.0


# --- Critters --------------------------------------------------------------------------------

func mulchbug_count() -> int:
	return 0 if levels.nest == 0 else int(Upgrades.value("bugs", levels.bugs))


func mulchbug_carry() -> int:
	return int(Upgrades.value("mandibles", levels.mandibles))


func wiggler_count() -> int:
	return int(Upgrades.value("burrow", levels.burrow))


## Modelled leaves per second each critter source brings to the bin. Used for offline
## progress and the balance simulation (live critters walk around for real).
func critter_rate(source: String) -> float:
	match source:
		"mulchbug":
			var n := mulchbug_count()
			if n == 0:
				return 0.0
			var c := mulchbug_carry()
			var cycle := c * (Upgrades.MULCHBUG_SEEK_DISTANCE / mulchbug_speed() + Upgrades.MULCHBUG_PICK_TIME) \
				+ Upgrades.MULCHBUG_TRIP_DISTANCE / mulchbug_speed()
			return n * c / cycle
		"wiggler":
			return wiggler_count() * Upgrades.WIGGLER_UPTIME / Upgrades.WIGGLER_INTERVAL
	return 0.0


func carry_capacity() -> int:
	var base := int(Upgrades.value("carry", levels.carry)) + int(Upgrades.value("deep_pockets", levels.deep_pockets))
	if garden.is_complete("veggie"):
		base += 5  # Veggie Patch perk
	return base * int(Upgrades.value("barrow", levels.barrow))


func reach() -> float:
	return Upgrades.value("reach", levels.reach)


func walk_speed() -> float:
	return Upgrades.value("speed", levels.speed) * (1.08 if garden.is_complete("bramble") else 1.0)  # Bramble Edge perk


## Seconds between new leaves falling.
func spawn_interval() -> float:
	var t := Upgrades.value("shake", levels.shake)
	return t * 0.75 if garden.is_complete("oak") else t  # Old Oak perk


func max_leaves() -> int:
	return Upgrades.BASE_MAX_LEAVES + Upgrades.MAX_LEAVES_PER_SHAKE * levels.shake + (20 if garden.is_complete("oak") else 0)


## Mulchbug walking speed (m/s); the Hedge Line perk makes them faster.
func mulchbug_speed() -> float:
	return Upgrades.MULCHBUG_SPEED * (1.3 if garden.is_complete("hedge") else 1.0)


## 0 = no rake yet (single-leaf pickup).
func rake_radius() -> float:
	return 0.0 if levels.rake == 0 else Upgrades.value("rake_radius", levels.rake_radius)


func rot_time() -> float:
	return Upgrades.value("rot", levels.rot) * (0.9 if garden.is_complete("herbs") else 1.0)  # Herb Corner perk


func bin_slots() -> int:
	return int(Upgrades.value("bin", levels.bin)) + int(Upgrades.value("roomy", levels.roomy))


# --- Meadow ----------------------------------------------------------------------------------

## The Meadow opens when the Backyard is 100% grown (D48; replaced the paid Garden Gate).
func meadow_open() -> bool:
	return garden.growth("backyard") >= 1.0


func grass_patches() -> int:
	return int(Upgrades.value("patches", levels.patches)) if meadow_open() else 0


## Grass patches on the finished Lawn (Lawn perk).
func lawn_patches() -> int:
	return LAWN_PATCHES if garden.is_complete("lawn") else 0


## Every patch that grows clippings, Meadow and Lawn.
func clipping_patches() -> int:
	return grass_patches() + lawn_patches()


## Seconds for one clipping to grow back at one patch.
func clipping_regrow() -> float:
	return Upgrades.value("shears", levels.shears)


## A clipping is worth this many leaves.
func clipping_mult() -> float:
	return Upgrades.value("sweet", levels.sweet)


## Soil earned per finished leaf.
func leaf_value() -> float:
	var v := Upgrades.value("yield", levels.yield) * Upgrades.value("worms", levels.worms)
	if garden.is_complete("flower"):
		v *= 1.1  # Flower Patch perk
	return v * Finds.bonus(found)


# --- Turn the Heap ---------------------------------------------------------------------------

func can_stir() -> bool:
	return levels.stir > 0 and stir_time_left <= 0.0 and stir_cooldown_left <= 0.0


func stir() -> bool:
	if not can_stir():
		return false
	stir_time_left = Upgrades.STIR_DURATION
	stir_cooldown_left = Upgrades.STIR_DURATION + Upgrades.STIR_COOLDOWN
	stats.stirs += 1
	stir_changed.emit(true)
	return true


func is_stirred() -> bool:
	return stir_time_left > 0.0


func can_pick_up() -> bool:
	return carried < carry_capacity()


## Adds up to n leaves (or clippings) to your hands; returns how many fit. Each pickup grows
## your streak and may turn up a find from `zone` ("backyard" or "meadow").
func pick_up(n := 1, clippings := 0, zone := "backyard") -> int:
	var taken := mini(n, carry_capacity() - carried)
	if taken > 0:
		if levels.streak > 0:
			streak = mini(streak + 1, 9999)
			_streak_left = streak_window()
			stats.best_streak = maxi(stats.get("best_streak", 0), streak)
		var clips := mini(clippings, taken)
		var extra := streak_mult() - 1.0
		carried_extra += extra * ((taken - clips) + clips * clipping_mult())
		carried += taken
		carried_clippings += clips
		if levels.streak > 0:
			streak_changed.emit(streak)
		carry_changed.emit(carried, carry_capacity())
		roll_find(zone)
	return taken


## The streak's top bonus (0 until the Gathering Streak keystone; Hot Streak raises it).
func streak_bonus_max() -> float:
	return 0.0 if levels.streak == 0 else Upgrades.value("hot_streak", levels.hot_streak) / 100.0


## Seconds a streak waits for your next pickup (Steady Rhythm makes it longer).
func streak_window() -> float:
	return Upgrades.value("rhythm", levels.rhythm)


## What the current streak multiplies newly picked-up items by (1.0 .. 1 + streak_bonus_max()).
func streak_mult() -> float:
	return 1.0 + streak_bonus_max() * clampf(streak - 1, 0, STREAK_MAX) / STREAK_MAX  # one pickup is no streak yet


## Cashes in: pays the streak bonus riding on `share` (0..1) of what you carry, and the streak
## starts again from zero (it's built up per load, not kept forever).
func _pay_streak(share: float) -> void:
	var amount := carried_extra * share * leaf_value()
	carried_extra -= carried_extra * share
	if streak > 0:
		streak = 0
		streak_changed.emit(0)
	if amount <= 0.0:
		return
	streak_bonus_total += amount
	stats.soil_by.you += amount
	add_soil(amount)
	streak_paid.emit(amount)


# --- Yard events (Bucket 5d) -------------------------------------------------------------------

func _event_soil(amount: float) -> void:
	events_bonus_total += amount
	stats.soil_by.you += amount
	add_soil(amount)


## You grabbed a golden leaf: a minute of Soil. Returns the amount.
func claim_golden() -> float:
	var amount := YardEvents.golden_value(soil_per_sec)
	stats.golden_leaves = stats.get("golden_leaves", 0) + 1
	_event_soil(amount)
	return amount


## A visitor's gift: {"kind": seeds/water/soil/find, "amount": ..., "id": find id}.
func claim_gift() -> Dictionary:
	var kind := events.roll_gift()
	if (kind == "water" and garden.water >= garden.water_capacity()) or (kind == "seeds" and garden.seeds_wanted() <= 0):
		kind = "soil"  # nothing to fill: Soil instead
	var out := {"kind": kind, "amount": 0.0, "id": ""}
	match kind:
		"seeds":
			garden.seeds += YardEvents.GIFT_SEEDS
			out.amount = YardEvents.GIFT_SEEDS
		"water":
			out.amount = garden.refill()
		"find":
			var zone := "meadow" if meadow_open() and rng.randf() < 0.5 else "backyard"
			var items: Array = Finds.SETS[zone].items
			out.id = add_find(items[rng.randi() % items.size()].id)
		_:
			out.kind = "soil"
			out.amount = YardEvents.gift_soil(soil_per_sec)
			_event_soil(out.amount)
	return out


# --- Finds (Bucket 5d) -------------------------------------------------------------------------

## Maybe turns up a find (Finds.CHANCE per pickup). Returns its id, or "".
func roll_find(zone: String) -> String:
	if not Finds.SETS.has(zone) or rng.randf() >= Finds.CHANCE:
		return ""
	var items: Array = Finds.SETS[zone].items
	return add_find(items[rng.randi() % items.size()].id)


## Adds a find. A new one goes in the Collection Book; a duplicate is traded for a few seeds.
func add_find(id: String) -> String:
	if not Finds.is_known(id):
		return ""
	var is_new := not found.has(id)
	if is_new:
		found[id] = true
	else:
		garden.seeds += DUPLICATE_SEEDS
	find_made.emit(id, is_new)
	return id


## Empties your hands into the bin queue; returns how many were dumped.
func dump() -> int:
	var n := carried
	if n == 0:
		return 0
	var clips := carried_clippings
	_pay_streak(1.0)
	carried = 0
	carried_clippings = 0
	carry_changed.emit(carried, carry_capacity())
	add_to_bin(n, "you", clips)
	return n


## Puts n leaves into the bin, remembering who brought them (a source in Upgrades.SOURCES).
func add_to_bin(n: int, source: String, clippings := 0) -> void:
	if n <= 0:
		return
	queued += n
	queued_clippings += mini(clippings, n)
	queue_share[source] = queue_share.get(source, 0.0) + n
	stats.leaves_by[source] = stats.leaves_by.get(source, 0) + n
	_arrived_this_tick += n
	_fill_slots()
	queue_changed.emit(queued)


## Advances rotting. Up to bin_slots() leaves rot at once, each taking rot_time() seconds
## (3× faster while the heap is stirred). Returns Soil earned during this tick.
## quiet = true skips per-leaf signals and the Soil/sec measurement (offline catch-up).
func tick(delta: float, quiet := false) -> float:
	if not quiet:
		events.tick(delta)
	if streak > 0:
		_streak_left -= delta
		if _streak_left <= 0.0:
			streak = 0
			streak_changed.emit(0)
	var speed := 1.0
	if stir_cooldown_left > 0.0:
		var was_stirred := is_stirred()
		speed = Upgrades.STIR_MULTIPLIER if was_stirred else 1.0
		stir_time_left = maxf(stir_time_left - delta, 0.0)
		stir_cooldown_left = maxf(stir_cooldown_left - delta, 0.0)
		if was_stirred and not is_stirred():
			stir_changed.emit(false)
	var earned := 0.0
	var earned_by := {}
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
				var item_value := value * _take_clipping_share()
				_credit_sources(item_value, earned_by)
				queued -= 1
				earned += item_value
				if not quiet:
					leaf_composted.emit(item_value)
		_fill_slots()
		if earned > 0:
			add_soil(earned)
			queue_changed.emit(queued)
	var grown_bonus := garden.tick(delta)
	if grown_bonus > 0.0:
		garden_bonus_total += grown_bonus
		add_soil(grown_bonus)
	if not quiet and delta > 0.0:
		var k := 1.0 - exp(-delta / RATE_SMOOTHING_SECONDS)
		soil_per_sec += (earned / delta - soil_per_sec) * k
		for s in Upgrades.SOURCES:
			source_rate[s] += (earned_by.get(s, 0.0) / delta - source_rate[s]) * k
		arrival_rate += (_arrived_this_tick / delta - arrival_rate) * k
	_arrived_this_tick = 0
	return earned


## The bin is a mix; a finished item is part clipping by the share of clippings in the bin.
## Returns its value multiplier (1 for a leaf, clipping_mult() for a clipping).
func _take_clipping_share() -> float:
	if queued_clippings <= 0.0 or queued <= 0:
		return 1.0
	var frac := clampf(queued_clippings / queued, 0.0, 1.0)
	queued_clippings = maxf(queued_clippings - frac, 0.0)
	return 1.0 + frac * (clipping_mult() - 1.0)


## A finished leaf is credited to sources by their share of the bin (the heap is mixed).
func _credit_sources(value: float, earned_by: Dictionary) -> void:
	var total := 0.0
	for s in queue_share:
		total += queue_share[s]
	stats.leaves_composted += 1
	if total <= 0.0:
		queue_share["you"] = float(queued)
		total = float(queued)
	for s in queue_share:
		var frac: float = queue_share[s] / total
		if frac <= 0.0:
			continue
		queue_share[s] = maxf(queue_share[s] - frac, 0.0)
		stats.soil_by[s] = stats.soil_by.get(s, 0.0) + value * frac
		earned_by[s] = earned_by.get(s, 0.0) + value * frac


## Total Soil ever earned (all sources).
func lifetime_soil() -> float:
	var t := 0.0
	for s in stats.soil_by:
		t += stats.soil_by[s]
	return t


## Leaves per second the bin can rot right now (all slots, including a stir).
func rot_capacity() -> float:
	return bin_slots() / rot_time() * (Upgrades.STIR_MULTIPLIER if is_stirred() else 1.0)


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
	if Upgrades.DEFS[id].branch == "meadow" and not meadow_open():
		return false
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
	_sync_garden()
	return true


# --- Garden (Bucket 5c) ---------------------------------------------------------------------

## Hands the Garden branch values to the garden.
func _sync_garden() -> void:
	garden.water_capacity_value = int(Upgrades.value("can", levels.can))
	garden.brush_radius = Upgrades.value("spread", levels.spread)
	garden.growth_speed = Upgrades.value("thumb", levels.thumb)
	garden.bag_discount = Upgrades.value("bundles", levels.bundles) * (0.9 if garden.is_complete("bin_yard") else 1.0)
	garden.sprinkler = levels.sprinkler > 0


## Price of the next seed bag (Garden.BAG_SIZE seeds) at the Potting Bench.
func bag_cost() -> float:
	_sync_garden()
	return garden.bag_cost()


func buy_bag() -> bool:
	var cost := bag_cost()
	if soil < cost:
		return false
	soil -= cost
	garden.seeds += Garden.BAG_SIZE
	garden.bags_bought += 1
	soil_changed.emit(soil)
	return true


## Sows bare squares in a circle around `at` (the seed bag), at most `limit` of them.
func sow_at(at: Vector3, limit: int) -> int:
	return garden.sow(Garden.cells_in_circle(at, garden.brush_radius), limit)


## Waters sown squares in a circle around `at` (the watering can), at most `limit` of them.
func water_at(at: Vector3, limit: int) -> int:
	return garden.water_cells(Garden.cells_in_circle(at, garden.brush_radius), limit)


# --- Creatures (Bucket 5b) --------------------------------------------------------------------

## The Mystery Egg hatches the first time you step into the Meadow (D40, D47).
func egg_ready_to_hatch() -> bool:
	return levels.egg > 0 and meadow_open() and creatures.is_empty()


## Adds a creature; returns its index.
func hatch(species: String) -> int:
	creatures.append(Creatures.make(species))
	creature_hatched.emit(creatures.size() - 1)
	return creatures.size() - 1


func creature_capacity(i: int) -> int:
	return Creatures.capacity(creatures[i].species, creatures[i].level)


func creature_speed(i: int) -> float:
	return Creatures.speed(creatures[i].species, creatures[i].level)


## Moves as much of your load as fits onto creature i (clippings move in proportion).
## Returns how many items moved.
func give_to_creature(i: int) -> int:
	var c: Dictionary = creatures[i]
	var n := mini(carried, creature_capacity(i) - int(c.carrying))
	if n <= 0:
		return 0
	var clips := roundi(float(carried_clippings) * n / carried)
	clips = clampi(clips, maxi(0, n - (carried - carried_clippings)), mini(n, carried_clippings))
	_pay_streak(float(n) / carried)
	c.carrying += n
	c.carrying_clips += clips
	carried -= n
	carried_clippings -= clips
	carry_changed.emit(carried, carry_capacity())
	return n


## Creature i reached the bin: its load goes in, credited to its species, and it gains XP.
## Returns how many items it delivered.
func creature_deliver(i: int) -> int:
	var c: Dictionary = creatures[i]
	var n := int(c.carrying)
	if n <= 0:
		return 0
	add_to_bin(n, c.species, int(c.carrying_clips))
	c.carrying = 0
	c.carrying_clips = 0
	c.hauled += n
	c.xp += n
	var lv := Creatures.level_for_xp(c.species, c.xp)
	if lv > c.level:
		c.level = lv
		creature_leveled.emit(i, lv)
	return n


# --- Save data -------------------------------------------------------------------------------

## Plain-data snapshot of everything this Economy owns (no objects, JSON-safe).
func to_dict() -> Dictionary:
	return {
		"soil": soil if is_finite(soil) else 0.0,
		"carried": carried,
		"queued": queued,
		"slot_progress": slot_progress.duplicate(),
		"levels": levels.duplicate(),
		"queue_share": queue_share.duplicate(),
		"carried_clippings": carried_clippings,
		"queued_clippings": queued_clippings,
		"stats": stats.duplicate(true),
		"creatures": creatures.duplicate(true),
		"garden": garden.to_dict(),
		"finds": found.keys(),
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
	carried_clippings = clampi(_int(d.get("carried_clippings", 0)), 0, carried)
	queued_clippings = clampf(_num(d.get("queued_clippings", 0.0)), 0.0, float(queued))
	slot_progress.clear()
	var saved: Variant = d.get("slot_progress", [])
	if saved is Array:
		for p in saved:
			slot_progress.append(clampf(_num(p), 0.0, 0.999999))
	_fill_slots()
	# Who brought the queued leaves (added in Bucket 4b; older saves count them as yours).
	_reset_stats()
	var share: Dictionary = d.get("queue_share", {}) if d.get("queue_share") is Dictionary else {}
	var share_total := 0.0
	for s in Upgrades.SOURCES:
		queue_share[s] = maxf(_num(share.get(s, 0.0)), 0.0)
		share_total += queue_share[s]
	if share_total <= 0.0 and queued > 0:
		queue_share["you"] = float(queued)
	elif share_total > 0.0:
		for s in Upgrades.SOURCES:  # keep shares summing to queued
			queue_share[s] *= queued / share_total
	var st: Dictionary = d.get("stats", {}) if d.get("stats") is Dictionary else {}
	var soil_by: Dictionary = st.get("soil_by", {}) if st.get("soil_by") is Dictionary else {}
	var leaves_by: Dictionary = st.get("leaves_by", {}) if st.get("leaves_by") is Dictionary else {}
	for s in Upgrades.SOURCES:
		stats.soil_by[s] = maxf(_num(soil_by.get(s, 0.0)), 0.0)
		stats.leaves_by[s] = maxi(_int(leaves_by.get(s, 0)), 0)
	stats.leaves_composted = maxi(_int(st.get("leaves_composted", 0)), 0)
	stats.stirs = maxi(_int(st.get("stirs", 0)), 0)
	stats.play_time = maxf(_num(st.get("play_time", 0.0)), 0.0)
	stats.best_streak = maxi(_int(st.get("best_streak", 0)), 0)
	found.clear()  # finds (added in Bucket 5d)
	var saved_finds: Variant = d.get("finds", [])
	if saved_finds is Array:
		for id in saved_finds:
			if id is String and Finds.is_known(id):
				found[id] = true
	streak = 0
	carried_extra = 0.0
	_sync_garden()
	garden.from_dict(d.get("garden", {}) if d.get("garden") is Dictionary else {})
	if _int(lv.get("gate", 0)) > 0 and not d.get("garden") is Dictionary:
		garden.grow_all("backyard")  # bought the old Garden Gate: the Meadow stays open
	# Creatures (added in Bucket 5b). A load a creature was carrying is delivered on load.
	creatures.clear()
	var saved_creatures: Variant = d.get("creatures", [])
	if saved_creatures is Array:
		for raw in saved_creatures:
			if not raw is Dictionary or not Creatures.SPECIES.has(raw.get("species", "")):
				continue
			var c := Creatures.make(raw.species)
			c.xp = maxf(_num(raw.get("xp", 0.0)), 0.0)
			c.level = Creatures.level_for_xp(c.species, c.xp)
			c.hauled = maxi(_int(raw.get("hauled", 0)), 0)
			c.carrying = clampi(_int(raw.get("carrying", 0)), 0, Creatures.capacity(c.species, c.level))
			c.carrying_clips = clampi(_int(raw.get("carrying_clips", 0)), 0, c.carrying)
			creatures.append(c)
			creature_deliver(creatures.size() - 1)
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
