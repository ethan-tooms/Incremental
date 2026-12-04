class_name Upgrades
## Upgrade definitions. Tuning lives here; Economy applies it.
## mode "add": value = base + per_level * level
## mode "mul": value = base * per_level ^ level

const ORDER := ["carry", "reach", "rot", "bin"]

const DEFS := {
	"carry": {
		"name": "Bigger Pockets", "desc": "+2 carry capacity",
		"base_cost": 8.0, "cost_growth": 1.55, "max_level": 20,
		"base": 5.0, "per_level": 2.0, "mode": "add",
	},
	"reach": {
		"name": "Long Arms", "desc": "+0.75 m pickup reach",
		"base_cost": 12.0, "cost_growth": 1.6, "max_level": 10,
		"base": 3.0, "per_level": 0.75, "mode": "add",
	},
	"rot": {
		"name": "Hot Heap", "desc": "Leaves rot 15% faster",
		"base_cost": 20.0, "cost_growth": 1.7, "max_level": 15,
		"base": 2.0, "per_level": 0.85, "mode": "mul",
	},
	"bin": {
		"name": "Extra Bin Slot", "desc": "Heap rots one more leaf at a time",
		"base_cost": 150.0, "cost_growth": 4.0, "max_level": 3,
		"base": 1.0, "per_level": 1.0, "mode": "add",
	},
}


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
