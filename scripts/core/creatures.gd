class_name Creatures
## Creature species data and level maths (pure; no scene). Economy keeps the list of hatched
## creatures; the world (scripts/world/mossback.gd) moves them around.
##
## Stats are fixed per species and level (D46), not a share of the player's numbers.
## A creature levels up from items (leaves or clippings) it delivers to the bin.

const MAX_LEVEL := 5

const SPECIES := {
	"mossback": {
		"name": "Mossback", "biome": "Backyard", "skill": "Hauler",
		"desc": "Hand it your load with E. It carries it to the bin and comes back to you.",
		# index = level - 1
		"capacity": [30, 40, 55, 70, 90],
		"speed": [2.6, 2.9, 3.2, 3.5, 3.8],  # metres per second
		"xp_for_level": [0, 400, 2000, 4800, 9000],  # total items delivered to reach each level
	},
}


static func species_name(species: String) -> String:
	return SPECIES[species].name


static func level_for_xp(species: String, xp: float) -> int:
	var need: Array = SPECIES[species].xp_for_level
	var lv := 1
	for i in range(1, MAX_LEVEL):
		if xp >= need[i]:
			lv = i + 1
	return lv


static func capacity(species: String, level: int) -> int:
	return int(SPECIES[species].capacity[clampi(level, 1, MAX_LEVEL) - 1])


static func speed(species: String, level: int) -> float:
	return float(SPECIES[species].speed[clampi(level, 1, MAX_LEVEL) - 1])


## Progress toward the next level, 0..1 (1 at max level).
static func level_progress(species: String, xp: float) -> float:
	var lv := level_for_xp(species, xp)
	if lv >= MAX_LEVEL:
		return 1.0
	var need: Array = SPECIES[species].xp_for_level
	return clampf((xp - need[lv - 1]) / float(need[lv] - need[lv - 1]), 0.0, 1.0)


## Items still needed for the next level (0 at max level).
static func xp_to_next(species: String, xp: float) -> int:
	var lv := level_for_xp(species, xp)
	if lv >= MAX_LEVEL:
		return 0
	return ceili(SPECIES[species].xp_for_level[lv] - xp)


## A fresh creature record (plain data, saved as-is).
static func make(species: String) -> Dictionary:
	return {"species": species, "level": 1, "xp": 0.0, "hauled": 0, "carrying": 0, "carrying_clips": 0}
