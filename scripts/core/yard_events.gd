class_name YardEvents
extends RefCounted
## Random yard events (Bucket 5d, D49): every few minutes something happens in the Backyard.
##   golden  - a golden leaf drifts down; grab it within GOLDEN_LIFETIME s for a minute of Soil
##   gust    - a gust of wind blows GUST_LEAVES extra leaves into the yard
##   visitor - a hedgehog wanders through; press E on it for a gift
## Pure timing and rewards; Economy owns one (Economy.events) and pays out, the world
## (scripts/world/yard_events_world.gd) shows them. Events only happen while you play.

signal event_started(kind: String)

const KINDS := ["golden", "gust", "visitor"]
const FIRST_EVENT := 100.0  # seconds into a session before the first one
const MIN_GAP := 120.0
const MAX_GAP := 240.0
const GOLDEN_SECONDS := 60.0  # a golden leaf is worth this many seconds of your Soil/sec
const GOLDEN_MIN := 50.0
const GOLDEN_LIFETIME := 30.0
const GUST_LEAVES := 20
const VISITOR_LIFETIME := 45.0
const GIFT_SOIL_SECONDS := 45.0
## Visitor gifts and how likely each is.
const GIFTS := {"seeds": 0.3, "water": 0.2, "soil": 0.35, "find": 0.15}
const GIFT_SEEDS := 20

var next_in := FIRST_EVENT
var rng := RandomNumberGenerator.new()


## Counts down; starts an event when it's time. Returns the kind started, or "".
func tick(delta: float) -> String:
	next_in -= delta
	if next_in > 0.0:
		return ""
	next_in = rng.randf_range(MIN_GAP, MAX_GAP)
	var kind: String = KINDS[rng.randi() % KINDS.size()]
	event_started.emit(kind)
	return kind


## Starts an event now (tests, the smoke test).
func start(kind: String) -> void:
	event_started.emit(kind)


static func golden_value(soil_per_sec: float) -> float:
	return maxf(soil_per_sec * GOLDEN_SECONDS, GOLDEN_MIN)


static func gift_soil(soil_per_sec: float) -> float:
	return maxf(soil_per_sec * GIFT_SOIL_SECONDS, GOLDEN_MIN * 0.6)


func roll_gift() -> String:
	var r := rng.randf()
	for g in GIFTS:
		r -= GIFTS[g]
		if r < 0.0:
			return g
	return "soil"
