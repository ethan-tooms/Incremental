class_name BalanceSim
extends RefCounted
## Plays the Backyard automatically, like a sensible focused player, using the REAL upgrade
## numbers from Upgrades/Economy. Used to tune prices and pacing (docs/BALANCE.md).
##
## How the simulated player works (expected values, no randomness):
## - Gathering: walks to the nearest leaf (spacing depends on how many leaves lie in the yard),
##   needs to get within reach, then spends AIM_TIME per click. The Rake adds every leaf within
##   its radius to each click.
## - When hands are full, walks to the bin and back (TRIP_DISTANCE metres), dumps, and stirs the
##   heap if Turn the Heap is ready.
## - Spending: buys any affordable keystone at once; otherwise buys the cheapest affordable node,
##   unless a keystone is within SAVE_FOR_KEYSTONE seconds of saving, then waits for it.
## - After the Garden Gate: each trip, the player picks the Meadow if enough clippings have
##   grown back (they're worth more), otherwise the Backyard. Meadow trips to the bin are long
##   (MEADOW_TRIP) until the Compost Chute (CHUTE_TRIP).
## - The Egg hatches on the first Meadow trip. From then on, when hands are full and the
##   Mossback is back, the player hands it a load (HANDOVER_TIME) instead of walking; it is away
##   for its round trip to the bin, then levels up from what it delivered.
## These player constants are guesses; tune them against Ethan's real play.

const AIM_TIME := 0.8  # seconds to aim and click one leaf
const TRIP_DISTANCE := 18.0  # metres, yard -> bin -> yard on average
const DUMP_TIME := 1.0
const YARD_AREA := 800.0  # m², the leaf ring (radius 3–16 m)
const SAVE_FOR_KEYSTONE := 90.0
const MEADOW_TRIP := 60.0  # metres, Meadow -> bin -> Meadow
const CHUTE_TRIP := 8.0  # metres to the Compost Chute and back
const CLIP_HOP := 1.5  # metres between clippings around a patch
const MEADOW_NODES := ["shears", "patches", "sweet", "deep_pockets", "chute", "roomy"]
const DT := 0.25
const HANDOVER_TIME := 1.0
const GARDEN_WALK := 24.0  # metres, bin -> the sector being grown -> bin on a garden round
const BARREL_WALK := 18.0  # extra metres per refill (sector -> rain barrel -> sector)
const EVENT_CATCH := 0.8  # share of golden leaves and visitors the player gets to in time
const EVENT_DETOUR := 16.0  # metres walked to reach one
const SEED_PREFERENCE := 0.6  # a seed bag counts as this share of its price when choosing
## The order the simulated player grows sectors in (perks that pay off first).
const SECTOR_PLAN := ["flower", "herbs", "veggie", "bin_yard", "lawn", "hedge", "oak", "bramble", "pond"]

var e := Economy.new()
var t := 0.0
var ground := 35.0  # leaves lying in the yard (matches LeafSpawner.initial_count)
var purchases: Array[Dictionary] = []  # {t, id, level, cost, rate}
var timeline: Array[Dictionary] = []  # one row per minute
var _gather_left := 0.0  # seconds of the current action left
var _walking := false
var clip_ground := 0.0  # clippings waiting around the grass patches
var _zone := "backyard"  # where the current trip gathers
var _critter_owed := {"mulchbug": 0.0, "wiggler": 0.0}
var _earned_window: Array[float] = []
var _earned_sum := 0.0
var _moss_away := 0.0  # seconds until the Mossback is back with you
var _moss_half := 0.0  # when it reaches the bin
var meadow_at := INF  # when the Backyard reached 100% growth
var garden_time := 0.0  # seconds spent sowing and watering
var _plan_cells := PackedInt32Array()  # every square, in the order the player sows them
var sector_done_at: Dictionary = {}  # sector -> seconds


func _init() -> void:
	e.rng.seed = 12345  # finds are random: keep runs repeatable
	e.events.rng.seed = 54321
	e.events.event_started.connect(_on_event)
	e.garden.sector_completed.connect(func(sector): sector_done_at[sector] = t)
	for sector in SECTOR_PLAN:
		_plan_cells.append_array(Garden.sector_cells(sector))


## Runs until `stop_at` is reached ("egg": the Mystery Egg is bought; "meadow": every Meadow
## node is maxed) or max_seconds pass. Returns seconds taken.
func run(max_seconds := 4.0 * 3600.0, stop_at := "egg") -> float:
	var next_minute := 60.0
	while t < max_seconds and not _reached(stop_at):
		_step()
		t += DT
		if t >= next_minute:
			timeline.append({"minute": int(next_minute / 60.0), "soil": e.soil, "rate": rate(),
				"gather_rate": gather_rate(), "rot_rate": rot_rate(), "bought": purchases.size(),
				"critter_rate": e.critter_rate("mulchbug") + e.critter_rate("wiggler"),
				"critter_share": critter_share()})
			next_minute += 60.0
	return t


func _reached(stop_at: String) -> bool:
	if stop_at == "meadow":
		return meadow_done()
	return e.levels.egg > 0


func meadow_done() -> bool:
	for id in MEADOW_NODES:
		if not Upgrades.is_maxed(id, e.levels[id]):
			return false
	return true


func _step() -> void:
	# Leaves keep falling; clippings grow back around the patches.
	ground = minf(ground + DT / e.spawn_interval(), e.max_leaves())
	if e.meadow_open() and not is_finite(meadow_at):
		meadow_at = t
	var patches := e.clipping_patches()
	if patches > 0:
		clip_ground = minf(clip_ground + DT * patches / e.clipping_regrow(),
			patches * Upgrades.CLIPPINGS_PER_PATCH)
	# Critters bring leaves at their modelled rate, from the same pool of fallen leaves.
	for s in _critter_owed:
		_critter_owed[s] += e.critter_rate(s) * DT
		var n := mini(int(_critter_owed[s]), int(ground))
		if n > 0:
			_critter_owed[s] -= n
			ground -= n
			e.add_to_bin(n, s)
	# The Mossback walks its load to the bin and back.
	if not e.creatures.is_empty() and _moss_away > 0.0:
		_moss_away -= DT
		if _moss_away <= _moss_half and e.creatures[0].carrying > 0:
			e.creature_deliver(0)  # halfway: it's at the bin
	# The player acts.
	_gather_left -= DT
	if _gather_left <= 0.0:
		if _walking:
			_walking = false
			e.dump()
			if _zone == "backyard" or e.levels.chute == 0:
				e.stir()  # only when the trip passed the bin itself
			_gather_left = _garden_round()  # at the bin: tend the beds on the way
			_choose_zone()  # hands are empty: pick where the next trip gathers
		if _gather_left <= 0.0 and not _walking:
			if not e.can_pick_up():
				if not e.creatures.is_empty() and _moss_away <= 0.0:
					e.give_to_creature(0)
					_moss_away = _moss_trip()
					_moss_half = _moss_away / 2.0
					_gather_left = HANDOVER_TIME
					_choose_zone()  # hands have room again: pick where to gather next
				else:
					_start_trip()
			elif _zone == "meadow":
				if clip_ground >= 1.0:
					var n := int(minf(clips_per_click(), clip_ground))
					var got := e.pick_up(n, n, "meadow")
					clip_ground -= got
					_gather_left = AIM_TIME + CLIP_HOP / e.walk_speed()
				elif e.carried > 0:
					_start_trip()
				else:
					_zone = "backyard"
			elif ground >= 1.0:
				var per_click := minf(leaves_per_click(), ground)
				var got := e.pick_up(int(per_click))
				ground -= got
				_gather_left = seconds_per_click()
	var earned := e.tick(DT)
	_earned_window.append(earned)
	_earned_sum += earned
	if _earned_window.size() > int(30.0 / DT):
		_earned_sum -= _earned_window.pop_front()
	_spend()


## Yard events, as a player would take them: most golden leaves and visitors are caught (you
## have to notice and walk over), a gust drops extra leaves on the ground.
func _on_event(kind: String) -> void:
	match kind:
		"golden":
			if e.rng.randf() < EVENT_CATCH:
				e.claim_golden()
				_gather_left += EVENT_DETOUR / e.walk_speed()
		"gust":
			ground += YardEvents.GUST_LEAVES
		"visitor":
			if e.rng.randf() < EVENT_CATCH:
				e.claim_gift()
				_gather_left += EVENT_DETOUR / e.walk_speed()


func _start_trip() -> void:
	_walking = true
	var dist := TRIP_DISTANCE
	if _zone == "meadow" and e.meadow_open():
		dist = CHUTE_TRIP if e.levels.chute > 0 else MEADOW_TRIP
	_gather_left = dist / e.walk_speed() + DUMP_TIME


## A Meadow trip is worth it when enough clippings have grown to fill most of your hands.
func _choose_zone() -> void:
	var enough := minf(e.carry_capacity() * 0.6, e.clipping_patches() * Upgrades.CLIPPINGS_PER_PATCH * 0.6)
	_zone = "meadow" if e.clipping_patches() > 0 and clip_ground >= maxf(enough, 1.0) else "backyard"
	if _zone == "meadow" and e.egg_ready_to_hatch():
		e.hatch("mossback")


## Seconds for the Mossback's round trip from where you gather to the bin.
func _moss_trip() -> float:
	return (MEADOW_TRIP if _zone == "meadow" and e.meadow_open() else TRIP_DISTANCE) / e.creature_speed(0)


## Clippings grabbed per click: they cluster around patches, so the Rake grabs several.
func clips_per_click() -> float:
	var r := e.rake_radius()
	if r <= 0.0 or e.clipping_patches() == 0:
		return 1.0
	var per_patch := clip_ground / e.clipping_patches()
	var density := per_patch / (PI * 2.2 * 2.2)  # GrassPatch.RADIUS
	return 1.0 + density * PI * r * r


## Sows seed from the bag (in SECTOR_PLAN order) and waters everything sown, refilling the can
## at the barrel (or the pond) when it runs dry; returns the seconds it took.
func _garden_round() -> float:
	var g := e.garden
	var to_sow := PackedInt32Array()
	if g.seeds > 0:
		for i in _plan_cells:
			if g.stage[i] == Garden.Cell.BARE:
				to_sow.append(i)
				if to_sow.size() >= g.seeds:
					break
	var sown := g.sow(to_sow)
	var dry := 0 if g.sprinkler else g.count(Garden.Cell.SOWN)
	if sown == 0 and dry == 0:
		return 0.0
	var walk := GARDEN_WALK
	var watered := 0
	if dry > 0:
		var refill_walk := BARREL_WALK * (0.5 if g.is_complete("pond") else 1.0)
		var dry_cells := PackedInt32Array()
		for i in _plan_cells:
			if g.stage[i] == Garden.Cell.SOWN:
				dry_cells.append(i)
		while watered < dry_cells.size():
			if g.water <= 0:
				g.refill()
				walk += refill_walk
			var n := g.water_cells(dry_cells.slice(watered))
			if n <= 0:
				break
			watered += n
	var secs := walk / e.walk_speed() + (sown + watered) / g.paint_rate()
	garden_time += secs
	return secs


func _spend() -> void:
	var cheapest := ""
	for id in Upgrades.ORDER:
		if not e.is_unlocked(id) or Upgrades.is_maxed(id, e.levels[id]):
			continue
		if Upgrades.is_keystone(id):
			if e.can_buy(id):
				_buy(id)
				return
			var r := rate()
			if r > 0.0 and (e.upgrade_cost(id) - e.soil) / r < SAVE_FOR_KEYSTONE:
				return  # saving up for it
		elif cheapest == "" or e.upgrade_cost(id) < e.upgrade_cost(cheapest):
			cheapest = id
	# Seed bags for bare ground compete with the cheapest node (growing is the goal, so they win
	# ties up to SEED_PREFERENCE).
	var g := e.garden
	if g.seeds_wanted() > 0:
		var price := e.bag_cost()
		if cheapest == "" or price * SEED_PREFERENCE <= e.upgrade_cost(cheapest):
			if e.soil >= price:
				e.buy_bag()
				purchases.append({"t": t, "id": "bag", "level": g.bags_bought, "cost": price, "rate": rate()})
			return
	if cheapest != "" and e.can_buy(cheapest):
		_buy(cheapest)


func _buy(id: String) -> void:
	var cost := e.upgrade_cost(id)
	e.buy(id)
	purchases.append({"t": t, "id": id, "level": e.levels[id], "cost": cost, "rate": rate()})


## Average Soil per second over the last 30 s.
func rate() -> float:
	if _earned_window.is_empty():
		return 0.0
	return maxf(_earned_sum, 0.0) / (_earned_window.size() * DT)


func leaves_per_click() -> float:
	var r := e.rake_radius()
	return 1.0 + (ground / YARD_AREA) * PI * r * r


func seconds_per_click() -> float:
	var spacing := 0.5 / sqrt(maxf(ground, 1.0) / YARD_AREA)  # mean nearest-leaf distance
	return maxf(spacing - e.reach(), 0.0) / e.walk_speed() + AIM_TIME


## Leaves per second the player can bring to the bin (ignoring the bin).
func gather_rate() -> float:
	var cap := float(e.carry_capacity())
	var clicks := ceilf(cap / leaves_per_click())
	var cycle := clicks * seconds_per_click() + TRIP_DISTANCE / e.walk_speed() + DUMP_TIME
	return minf(cap / cycle, 1.0 / e.spawn_interval())


## Leaves per second the bin can rot when full.
func rot_rate() -> float:
	return e.bin_slots() / e.rot_time()


func _name(id: String) -> String:
	if id == "bag":
		return "Seed bag"
	return Upgrades.DEFS[id].name


func purchases_csv() -> String:
	var lines := PackedStringArray(["minute,time,node,level,cost,soil_per_sec"])
	for p in purchases:
		lines.append("%.2f,%s,%s,%d,%d,%.2f" % [p.t / 60.0, NumberFormat.duration(p.t),
			_name(p.id), p.level, p.cost, p.rate])
	return "\n".join(lines) + "\n"


func timeline_csv() -> String:
	var lines := PackedStringArray(["minute,soil_banked,soil_per_sec,gather_leaves_per_sec,critter_leaves_per_sec,rot_leaves_per_sec,critter_share_of_soil,nodes_bought"])
	for r in timeline:
		lines.append("%d,%.0f,%.2f,%.2f,%.2f,%.2f,%.2f,%d" % [r.minute, r.soil, r.rate, r.gather_rate, r.critter_rate, r.rot_rate, r.critter_share, r.bought])
	return "\n".join(lines) + "\n"


## When `id` was first bought (INF if never).
func bought_at(id: String) -> float:
	for p in purchases:
		if p.id == id:
			return p.t
	return INF


## Meadow pacing: gate, chute, when every Meadow node is maxed, longest wait after the gate.
func meadow_summary() -> Dictionary:
	var gate := meadow_at
	var max_gap := 0.0
	var prev := gate
	for p in purchases:
		if p.t > gate:
			max_gap = maxf(max_gap, p.t - prev)
			prev = p.t
	var moss_level := 0 if e.creatures.is_empty() else int(e.creatures[0].level)
	var moss_share: float = e.stats.soil_by.mossback / maxf(e.lifetime_soil(), 1.0)
	return {"gate_at": gate, "chute_at": bought_at("chute"), "done_at": t if meadow_done() else INF,
		"moss_level": moss_level, "moss_share": moss_share, "moss_hauled": 0 if e.creatures.is_empty() else int(e.creatures[0].hauled),
		"max_gap": max_gap, "bought_after_gate": purchases.filter(func(p): return p.t > gate).size()}


## Share of all Soil earned so far that came from critter-brought leaves (0..1).
func critter_share() -> float:
	var life := e.lifetime_soil()
	if life <= 0.0:
		return 0.0
	return (e.stats.soil_by.mulchbug + e.stats.soil_by.wiggler) / life


## Pacing summary against the Bucket 4 targets (D-decision C).
func summary() -> Dictionary:
	var first: float = purchases[0].t if not purchases.is_empty() else INF
	var max_gap := 0.0
	var max_gap_at := 0.0
	var prev := 0.0
	var keys: Array[String] = []
	for p in purchases:
		if p.t - prev > max_gap:
			max_gap = p.t - prev
			max_gap_at = p.t
		prev = p.t
		if Upgrades.DEFS.has(p.id) and Upgrades.is_keystone(p.id):
			keys.append("%s @ %s" % [Upgrades.DEFS[p.id].name, NumberFormat.duration(p.t)])
	return {"egg_at": bought_at("egg"), "first_buy": first, "max_gap": max_gap,
		"max_gap_at": max_gap_at, "keystones": keys, "bought": purchases.size(),
		"critter_share": critter_share()}
