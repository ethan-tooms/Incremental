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
## These player constants are guesses; tune them against Ethan's real play.

const AIM_TIME := 0.8  # seconds to aim and click one leaf
const TRIP_DISTANCE := 18.0  # metres, yard -> bin -> yard on average
const DUMP_TIME := 1.0
const YARD_AREA := 800.0  # m², the leaf ring (radius 3–16 m)
const SAVE_FOR_KEYSTONE := 90.0
const DT := 0.25

var e := Economy.new()
var t := 0.0
var ground := 35.0  # leaves lying in the yard (matches LeafSpawner.initial_count)
var purchases: Array[Dictionary] = []  # {t, id, level, cost, rate}
var timeline: Array[Dictionary] = []  # one row per minute
var _gather_left := 0.0  # seconds of the current action left
var _walking := false
var _critter_owed := {"mulchbug": 0.0, "wiggler": 0.0}
var _earned_window: Array[float] = []
var _earned_sum := 0.0


## Runs until the Mystery Egg is bought or max_seconds pass. Returns seconds taken.
func run(max_seconds := 4.0 * 3600.0) -> float:
	var next_minute := 60.0
	while t < max_seconds and e.levels.egg == 0:
		_step()
		t += DT
		if t >= next_minute:
			timeline.append({"minute": int(next_minute / 60.0), "soil": e.soil, "rate": rate(),
				"gather_rate": gather_rate(), "rot_rate": rot_rate(), "bought": purchases.size(),
				"critter_rate": e.critter_rate("mulchbug") + e.critter_rate("wiggler"),
				"critter_share": critter_share()})
			next_minute += 60.0
	return t


func _step() -> void:
	# Leaves keep falling.
	ground = minf(ground + DT / e.spawn_interval(), e.max_leaves())
	# Critters bring leaves at their modelled rate, from the same pool of fallen leaves.
	for s in _critter_owed:
		_critter_owed[s] += e.critter_rate(s) * DT
		var n := mini(int(_critter_owed[s]), int(ground))
		if n > 0:
			_critter_owed[s] -= n
			ground -= n
			e.add_to_bin(n, s)
	# The player acts.
	_gather_left -= DT
	if _gather_left <= 0.0:
		if _walking:
			_walking = false
			e.dump()
			e.stir()
			_gather_left = 0.0
		elif not e.can_pick_up():
			_walking = true
			_gather_left = TRIP_DISTANCE / e.walk_speed() + DUMP_TIME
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


func purchases_csv() -> String:
	var lines := PackedStringArray(["minute,time,node,level,cost,soil_per_sec"])
	for p in purchases:
		lines.append("%.2f,%s,%s,%d,%d,%.2f" % [p.t / 60.0, NumberFormat.duration(p.t),
			Upgrades.DEFS[p.id].name, p.level, p.cost, p.rate])
	return "\n".join(lines) + "\n"


func timeline_csv() -> String:
	var lines := PackedStringArray(["minute,soil_banked,soil_per_sec,gather_leaves_per_sec,critter_leaves_per_sec,rot_leaves_per_sec,critter_share_of_soil,nodes_bought"])
	for r in timeline:
		lines.append("%d,%.0f,%.2f,%.2f,%.2f,%.2f,%.2f,%d" % [r.minute, r.soil, r.rate, r.gather_rate, r.critter_rate, r.rot_rate, r.critter_share, r.bought])
	return "\n".join(lines) + "\n"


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
		if Upgrades.is_keystone(p.id):
			keys.append("%s @ %s" % [Upgrades.DEFS[p.id].name, NumberFormat.duration(p.t)])
	return {"egg_at": t if e.levels.egg > 0 else INF, "first_buy": first, "max_gap": max_gap,
		"max_gap_at": max_gap_at, "keystones": keys, "bought": purchases.size(),
		"critter_share": critter_share()}
