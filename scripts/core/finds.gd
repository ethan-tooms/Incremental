class_name Finds
extends RefCounted
## Finds (Bucket 5d, D49): little trinkets that sometimes turn up when you pick up leaves or
## clippings. Each zone has a set of 8 for the Collection Book. Pure data and maths; Economy
## keeps which ones you have (Economy.found) and rolls for them.

const CHANCE := 1.0 / 120.0  # per pickup click
const PER_FIND := 0.01  # +1% Soil from leaves and clippings for each different find
const PER_SET := 0.10  # +10% more for each finished set

## shape: how the Collection Book draws it (see scripts/ui/book_page.gd).
const SETS := {
	"backyard": {"name": "Backyard Finds", "items": [
		{"id": "snail_shell", "name": "Snail Shell", "desc": "Empty, and coiled like a cinnamon roll.", "shape": "spiral", "color": Color(0.85, 0.7, 0.5)},
		{"id": "acorn_cap", "name": "Acorn Cap", "desc": "A tiny hat for nobody in particular.", "shape": "cap", "color": Color(0.55, 0.38, 0.2)},
		{"id": "blue_feather", "name": "Blue Feather", "desc": "Dropped by someone in a hurry.", "shape": "feather", "color": Color(0.35, 0.55, 0.9)},
		{"id": "old_marble", "name": "Old Marble", "desc": "Lost in a game long ago.", "shape": "orb", "color": Color(0.4, 0.75, 0.7)},
		{"id": "bottle_cap", "name": "Bottle Cap", "desc": "Rusty round the edges.", "shape": "ring", "color": Color(0.8, 0.25, 0.2)},
		{"id": "button", "name": "Coat Button", "desc": "Four holes and a story.", "shape": "button", "color": Color(0.9, 0.85, 0.7)},
		{"id": "pinecone", "name": "Pinecone", "desc": "Blew over the fence from somewhere.", "shape": "cone", "color": Color(0.5, 0.33, 0.18)},
		{"id": "ladybug", "name": "Ladybug", "desc": "Alive and well. You let it go after a look.", "shape": "bug", "color": Color(0.9, 0.15, 0.1)},
	]},
	"meadow": {"name": "Meadow Finds", "items": [
		{"id": "clover", "name": "Four-Leaf Clover", "desc": "Count them twice. Yes, four.", "shape": "clover", "color": Color(0.3, 0.7, 0.25)},
		{"id": "dandelion", "name": "Dandelion Puff", "desc": "Make a wish before the wind does.", "shape": "puff", "color": Color(0.95, 0.95, 0.9)},
		{"id": "river_pebble", "name": "River Pebble", "desc": "Smooth as soap.", "shape": "orb", "color": Color(0.6, 0.6, 0.62)},
		{"id": "horseshoe", "name": "Rusty Horseshoe", "desc": "Lucky, if you hang it the right way up.", "shape": "horseshoe", "color": Color(0.6, 0.35, 0.2)},
		{"id": "grasshopper", "name": "Grasshopper", "desc": "It hopped off before you could say hello.", "shape": "bug", "color": Color(0.5, 0.75, 0.25)},
		{"id": "strawberry", "name": "Wild Strawberry", "desc": "Tiny, and sweeter than it looks.", "shape": "drop", "color": Color(0.9, 0.2, 0.25)},
		{"id": "pocket_watch", "name": "Pocket Watch", "desc": "Stopped at ten past two.", "shape": "button", "color": Color(0.85, 0.7, 0.3)},
		{"id": "kite_string", "name": "Kite String", "desc": "The kite got away.", "shape": "spiral", "color": Color(0.95, 0.9, 0.8)},
	]},
}


static func set_ids() -> Array:
	return SETS.keys()


static func item(id: String) -> Dictionary:
	for s in SETS:
		for it in SETS[s].items:
			if it.id == id:
				return it
	return {}


static func set_of(id: String) -> String:
	for s in SETS:
		for it in SETS[s].items:
			if it.id == id:
				return s
	return ""


static func is_known(id: String) -> bool:
	return set_of(id) != ""


## How many of a set's finds are in `found`.
static func count_in(found: Dictionary, set_id: String) -> int:
	var n := 0
	for it in SETS[set_id].items:
		if found.has(it.id):
			n += 1
	return n


static func set_complete(found: Dictionary, set_id: String) -> bool:
	return count_in(found, set_id) == SETS[set_id].items.size()


## The Soil multiplier all your finds give together.
static func bonus(found: Dictionary) -> float:
	var b := 1.0 + PER_FIND * found.size()
	for s in SETS:
		if set_complete(found, s):
			b += PER_SET
	return b
