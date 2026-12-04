extends Node3D
## Keeps the right number of Mulchbugs and Wiggler burrows in the yard, matching the
## Critters branch of the skill tree.

## Burrow spots in the leaf ring (radius 3–16 m), away from the bin and the stand.
const BURROW_SPOTS := [Vector3(-7, 0, 4), Vector3(8, 0, 5), Vector3(-6, 0, -10), Vector3(9, 0, -8)]

var bin: Node3D  # set by main.gd
var bugs: Array[Mulchbug] = []
var burrows: Array[WigglerBurrow] = []


func _ready() -> void:
	Game.economy.upgrade_bought.connect(func(_id, _lv): sync())


func sync() -> void:
	var e := Game.economy
	while bugs.size() < e.mulchbug_count():
		var bug := Mulchbug.new()
		bug.bin = bin
		add_child(bug)
		bug.global_position = bin.global_position + Vector3(randf_range(-1, 1), 0, 1.5)
		bugs.append(bug)
	while burrows.size() < mini(e.wiggler_count(), BURROW_SPOTS.size()):
		var b := WigglerBurrow.new()
		add_child(b)
		b.position = BURROW_SPOTS[burrows.size()]
		burrows.append(b)
