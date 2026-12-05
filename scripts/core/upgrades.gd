class_name Upgrades
## Skill-tree node definitions. All tuning lives here; Economy applies it.
##
## kind "small": many levels, price grows by cost_growth each level.
## kind "key":   keystone, bought once (max_level 1) for a flat price; changes how you play.
## mode "add": value = base + per_level * level
## mode "mul": value = base * per_level ^ level
## requires: every listed node needs level >= 1 before this one unlocks (D-decision E).
## grid: position on the tree screen (column, row); row 0 is the top.
## fmt: how a value is shown in "now -> next" (see format_value).

const BRANCHES := ["hands", "critters", "heap", "garden", "meadow"]
const BRANCH_NAMES := {"hands": "Hands", "heap": "Heap", "critters": "Critters", "garden": "Garden", "meadow": "Meadow"}

## Order matters only for display lists and save files; the tree screen uses `grid`.
const ORDER := [
	"carry", "reach", "speed", "shake", "rake", "rake_radius", "barrow", "streak", "rhythm", "hot_streak",
	"rot", "bin", "yield", "stir", "worms",
	"nest", "bugs", "mandibles", "burrow", "egg",
	"can", "spread", "thumb", "bundles", "sprinkler",
	"shears", "patches", "sweet", "deep_pockets", "chute", "roomy",
]

const DEFS := {
	# --- Hands -------------------------------------------------------------------------------
	"carry": {
		"name": "Bigger Pockets", "desc": "+2 carry capacity", "branch": "hands", "kind": "small",
		"requires": [], "grid": Vector2(1, 0),
		"base_cost": 8.0, "cost_growth": 1.55, "max_level": 20,
		"base": 5.0, "per_level": 2.0, "mode": "add", "fmt": "%d leaves",
	},
	"reach": {
		"name": "Long Arms", "desc": "+0.75 m pickup reach", "branch": "hands", "kind": "small",
		"requires": ["carry"], "grid": Vector2(0, 1),
		"base_cost": 12.0, "cost_growth": 1.6, "max_level": 10,
		"base": 3.0, "per_level": 0.75, "mode": "add", "fmt": "%.2f m",
	},
	"speed": {
		"name": "Quick Feet", "desc": "Walk 8% faster", "branch": "hands", "kind": "small",
		"requires": ["carry"], "grid": Vector2(2, 1),
		"base_cost": 30.0, "cost_growth": 1.6, "max_level": 10,
		"base": 5.0, "per_level": 1.08, "mode": "mul", "fmt": "%.1f m/s",
	},
	"rake": {
		"name": "Rake", "desc": "One click grabs every leaf near the one you click", "branch": "hands",
		"kind": "key", "requires": ["reach"], "grid": Vector2(0, 2),
		"base_cost": 130.0, "cost_growth": 1.0, "max_level": 1,
		"base": 0.0, "per_level": 2.0, "mode": "add", "fmt": "%.1f m radius",
	},
	"shake": {
		"name": "Shake the Trees", "desc": "Leaves fall 15% faster, +8 max on the ground",
		"branch": "hands", "kind": "small", "requires": ["speed"], "grid": Vector2(2, 2),
		"base_cost": 80.0, "cost_growth": 1.65, "max_level": 10,
		"base": 0.45, "per_level": 0.87, "mode": "mul", "fmt": "1 leaf / %.2f s",
	},
	"rake_radius": {
		"name": "Wider Rake", "desc": "+0.5 m rake radius", "branch": "hands", "kind": "small",
		"requires": ["rake"], "grid": Vector2(0, 3),
		"base_cost": 200.0, "cost_growth": 1.8, "max_level": 6,
		"base": 2.0, "per_level": 0.5, "mode": "add", "fmt": "%.1f m radius",
	},
	"barrow": {
		"name": "Wheelbarrow", "desc": "Carry capacity ×2", "branch": "hands", "kind": "key",
		"requires": ["shake"], "grid": Vector2(2, 3),
		"base_cost": 850.0, "cost_growth": 1.0, "max_level": 1,
		"base": 1.0, "per_level": 1.0, "mode": "add", "fmt": "×%d carry",
	},
	"streak": {
		"name": "Gathering Streak", "desc": "Quick pickups build a streak: what you grab mid-streak is worth up to +50%, paid at the bin",
		"branch": "hands", "kind": "key", "requires": ["rake"], "grid": Vector2(1, 3),
		"base_cost": 600.0, "cost_growth": 1.0, "max_level": 1,
		"base": 0.0, "per_level": 0.5, "mode": "add", "fmt": "+%.0f%%",
	},
	"rhythm": {
		"name": "Steady Rhythm", "desc": "+0.5 s before a streak runs out", "branch": "hands",
		"kind": "small", "requires": ["streak"], "grid": Vector2(0.5, 4),
		"base_cost": 900.0, "cost_growth": 1.7, "max_level": 5,
		"base": 2.5, "per_level": 0.5, "mode": "add", "fmt": "%.1f s",
	},
	"hot_streak": {
		"name": "Hot Streak", "desc": "+10% to the streak's top bonus", "branch": "hands",
		"kind": "small", "requires": ["streak"], "grid": Vector2(1.5, 4),
		"base_cost": 1500.0, "cost_growth": 1.8, "max_level": 5,
		"base": 50.0, "per_level": 10.0, "mode": "add", "fmt": "+%d%% top bonus",
	},
	# --- Heap --------------------------------------------------------------------------------
	"rot": {
		"name": "Hot Heap", "desc": "Leaves rot 15% faster", "branch": "heap", "kind": "small",
		"requires": [], "grid": Vector2(6, 0),
		"base_cost": 20.0, "cost_growth": 1.7, "max_level": 15,
		"base": 2.0, "per_level": 0.85, "mode": "mul", "fmt": "%.2f s per leaf",
	},
	"yield": {
		"name": "Rich Soil", "desc": "+0.5 Soil per leaf", "branch": "heap", "kind": "small",
		"requires": ["rot"], "grid": Vector2(5, 1),
		"base_cost": 40.0, "cost_growth": 1.6, "max_level": 20,
		"base": 1.0, "per_level": 0.5, "mode": "add", "fmt": "%.1f Soil / leaf",
	},
	"bin": {
		"name": "Extra Bin Slot", "desc": "Heap rots one more leaf at a time", "branch": "heap",
		"kind": "small", "requires": ["rot"], "grid": Vector2(7, 1),
		"base_cost": 80.0, "cost_growth": 3.5, "max_level": 3,
		"base": 1.0, "per_level": 1.0, "mode": "add", "fmt": "%d at a time",
	},
	"worms": {
		"name": "Worm Bin", "desc": "All Soil ×2", "branch": "heap", "kind": "key",
		"requires": ["yield"], "grid": Vector2(5, 2),
		"base_cost": 1400.0, "cost_growth": 1.0, "max_level": 1,
		"base": 1.0, "per_level": 1.0, "mode": "add", "fmt": "×%d Soil",
	},
	"stir": {
		"name": "Turn the Heap", "desc": "E at the bin with empty hands: rots 3× faster for 10 s (30 s cooldown)",
		"branch": "heap", "kind": "key", "requires": ["bin"], "grid": Vector2(7, 2),
		"base_cost": 250.0, "cost_growth": 1.0, "max_level": 1,
		"base": 0.0, "per_level": 1.0, "mode": "add", "fmt": "%d",
	},
	# --- Critters: small Backyard helpers (Bucket 4b); big creatures hatch from the Egg -------
	"nest": {
		"name": "Mulchbug Nest", "desc": "Your first Mulchbug: it carries leaves to the bin on its own",
		"branch": "critters", "kind": "key", "requires": [], "grid": Vector2(3.5, 0),
		"base_cost": 75.0, "cost_growth": 1.0, "max_level": 1,
		"base": 0.0, "per_level": 1.0, "mode": "add", "fmt": "%d Mulchbug",
	},
	"bugs": {
		"name": "More Mulchbugs", "desc": "+1 Mulchbug", "branch": "critters", "kind": "small",
		"requires": ["nest"], "grid": Vector2(3, 1),
		"base_cost": 90.0, "cost_growth": 1.9, "max_level": 4,
		"base": 1.0, "per_level": 1.0, "mode": "add", "fmt": "%d Mulchbugs",
	},
	"mandibles": {
		"name": "Strong Mandibles", "desc": "Mulchbugs carry +1 leaf per trip", "branch": "critters",
		"kind": "small", "requires": ["bugs"], "grid": Vector2(3, 2),
		"base_cost": 150.0, "cost_growth": 2.0, "max_level": 4,
		"base": 1.0, "per_level": 1.0, "mode": "add", "fmt": "%d leaves / trip",
	},
	"burrow": {
		"name": "Wiggler Burrow", "desc": "+1 Wiggler: pulls nearby leaves underground, straight to the bin",
		"branch": "critters", "kind": "small", "requires": ["nest"], "grid": Vector2(4, 1),
		"base_cost": 120.0, "cost_growth": 2.0, "max_level": 4,
		"base": 0.0, "per_level": 1.0, "mode": "add", "fmt": "%d Wigglers",
	},
	"egg": {
		"name": "Mystery Egg", "desc": "Something is growing in the rich compost…", "branch": "critters",
		"kind": "key", "requires": ["barrow", "worms"], "grid": Vector2(3.5, 3),
		"base_cost": 7000.0, "cost_growth": 1.0, "max_level": 1,
		"base": 0.0, "per_level": 1.0, "mode": "add", "fmt": "%d",
	},
	# --- Meadow (zone 2): opened by the Garden Gate (D32) ------------------------------------
	# --- Garden (Bucket 5c) ---------------------------------------------------------------------
	"can": {
		"name": "Bigger Watering Can", "desc": "Water 20 more squares per fill", "branch": "garden",
		"kind": "small", "requires": [], "grid": Vector2(8.5, 0),
		"base_cost": 60.0, "cost_growth": 1.9, "max_level": 5,
		"base": 30.0, "per_level": 20.0, "mode": "add", "fmt": "%d squares",
	},
	"spread": {
		"name": "Wider Spread", "desc": "Sow and water a wider circle", "branch": "garden",
		"kind": "small", "requires": ["can"], "grid": Vector2(8, 1),
		"base_cost": 120.0, "cost_growth": 1.85, "max_level": 6,
		"base": 1.0, "per_level": 0.2, "mode": "add", "fmt": "%.1f m circle",
	},
	"thumb": {
		"name": "Green Thumb", "desc": "Plants grow 15% faster", "branch": "garden",
		"kind": "small", "requires": ["can"], "grid": Vector2(9, 1),
		"base_cost": 150.0, "cost_growth": 1.8, "max_level": 8,
		"base": 1.0, "per_level": 1.15, "mode": "mul", "fmt": "×%.2f growth",
	},
	"bundles": {
		"name": "Seed Bundles", "desc": "Seed bags cost 8% less", "branch": "garden",
		"kind": "small", "requires": ["spread"], "grid": Vector2(8, 2),
		"base_cost": 400.0, "cost_growth": 2.0, "max_level": 6,
		"base": 1.0, "per_level": 0.92, "mode": "mul", "fmt": "×%.2f bag price",
	},
	"sprinkler": {
		"name": "Sprinkler", "desc": "Sown ground gets watered for you after a few seconds", "branch": "garden",
		"kind": "key", "requires": ["thumb"], "grid": Vector2(9, 2),
		"base_cost": 3000.0, "cost_growth": 1.0, "max_level": 1,
		"base": 0.0, "per_level": 1.0, "mode": "add", "fmt": "%d",
	},
	# --- Meadow (opens when the Backyard is 100% grown, D48) ----------------------------------
	"shears": {
		"name": "Garden Shears", "desc": "Clippings grow back 15% faster", "branch": "meadow",
		"kind": "small", "requires": [], "grid": Vector2(2.5, 4.6),
		"base_cost": 14200.0, "cost_growth": 1.6, "max_level": 8,
		"base": 1.5, "per_level": 0.85, "mode": "mul", "fmt": "1 clipping / %.2f s per patch",
	},
	"patches": {
		"name": "Wild Patches", "desc": "+1 grass patch in the Meadow", "branch": "meadow",
		"kind": "small", "requires": [], "grid": Vector2(4.5, 4.6),
		"base_cost": 23900.0, "cost_growth": 2.2, "max_level": 3,
		"base": 3.0, "per_level": 1.0, "mode": "add", "fmt": "%d patches",
	},
	"sweet": {
		"name": "Sweet Clippings", "desc": "Clippings are worth +0.5× a leaf", "branch": "meadow",
		"kind": "small", "requires": ["shears"], "grid": Vector2(2, 5.6),
		"base_cost": 19400.0, "cost_growth": 1.6, "max_level": 8,
		"base": 3.0, "per_level": 0.5, "mode": "add", "fmt": "×%.1f a leaf",
	},
	"deep_pockets": {
		"name": "Deep Pockets", "desc": "+4 carry capacity", "branch": "meadow",
		"kind": "small", "requires": ["shears"], "grid": Vector2(3, 5.6),
		"base_cost": 14200.0, "cost_growth": 1.5, "max_level": 8,
		"base": 0.0, "per_level": 4.0, "mode": "add", "fmt": "+%d carry",
	},
	"chute": {
		"name": "Compost Chute", "desc": "A drop box in the Meadow that sends your load straight to the bin",
		"branch": "meadow", "kind": "key", "requires": ["patches"], "grid": Vector2(4, 5.6),
		"base_cost": 67200.0, "cost_growth": 1.0, "max_level": 1,
		"base": 0.0, "per_level": 1.0, "mode": "add", "fmt": "%d",
	},
	"roomy": {
		"name": "Roomier Heap", "desc": "+1 bin slot (on top of Extra Bin Slot)", "branch": "meadow",
		"kind": "small", "requires": ["patches"], "grid": Vector2(5, 5.6),
		"base_cost": 35900.0, "cost_growth": 2.3, "max_level": 4,
		"base": 0.0, "per_level": 1.0, "mode": "add", "fmt": "+%d slots",
	},
}

## Meadow (zone 2) tuning.
const CLIPPINGS_PER_PATCH := 10  # most clippings waiting around one patch

## Critter tuning (live behaviour and the offline/simulation model share these).
const MULCHBUG_SPEED := 1.8  # m/s (you start at 5)
const MULCHBUG_PICK_TIME := 0.8  # s per leaf grabbed
const MULCHBUG_SEEK_DISTANCE := 3.0  # m walked to the next leaf, on average
const MULCHBUG_TRIP_DISTANCE := 18.0  # m yard -> bin -> yard, on average
const WIGGLER_INTERVAL := 5.0  # s between pulls
const WIGGLER_RADIUS := 3.5  # m
const WIGGLER_UPTIME := 0.75  # share of pulls that find a leaf in range (model only)
## Where leaves come from, for the stats page.
const SOURCES := ["you", "mulchbug", "wiggler", "mossback"]
const SOURCE_NAMES := {"you": "You", "mulchbug": "Mulchbugs", "wiggler": "Wigglers", "mossback": "Mossback"}

## Turn the Heap tuning.
const STIR_MULTIPLIER := 3.0
const STIR_DURATION := 10.0
const STIR_COOLDOWN := 30.0
## Shake the Trees also raises how many leaves can lie on the ground.
const BASE_MAX_LEAVES := 70
const MAX_LEAVES_PER_SHAKE := 8


static func cost(id: String, level: int) -> float:
	var d: Dictionary = DEFS[id]
	return ceilf(d.base_cost * pow(d.cost_growth, level))


static func value(id: String, level: int) -> float:
	var d: Dictionary = DEFS[id]
	if d.mode == "mul":
		return d.base * pow(d.per_level, level)
	return d.base + d.per_level * level


static func is_maxed(id: String, level: int) -> bool:
	return level >= int(DEFS[id].max_level)


static func is_keystone(id: String) -> bool:
	return DEFS[id].kind == "key"


static func format_value(id: String, level: int) -> String:
	var fmt: String = DEFS[id].fmt
	var v := value(id, level)
	return fmt % (int(round(v)) if fmt.contains("%d") else v)


## Ids whose `requires` list contains id (used to draw tree lines).
static func children(id: String) -> Array[String]:
	var out: Array[String] = []
	for other in ORDER:
		if id in DEFS[other].requires:
			out.append(other)
	return out
