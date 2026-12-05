extends Node3D
## Keeps the right number of Mulchbugs and Wiggler burrows in the yard, matching the
## Critters branch of the skill tree.

## Burrow spots in the leaf ring (radius 3–16 m), away from the bin and the stand.
const BURROW_SPOTS := [Vector3(-7, 0, 4), Vector3(8, 0, 5), Vector3(-6, 0, -10), Vector3(9, 0, -8)]

var bin: Node3D  # set by main.gd
var bugs: Array[Mulchbug] = []
var burrows: Array[WigglerBurrow] = []
var player: Node3D  # set by main.gd; creatures follow it
var creatures: Array[Mossback] = []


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


## Spawns a world creature for every hatched one (at `at`, or beside the player).
func sync_creatures(at := Vector3.INF) -> void:
	var e := Game.economy
	while creatures.size() < e.creatures.size():
		var m := Mossback.new()  # the only species so far (5c adds more)
		m.index = creatures.size()
		m.player = player
		m.bin = bin
		add_child(m)
		if at.is_finite():
			m.global_position = at
		elif is_instance_valid(player):
			m.global_position = player.global_position + player.global_basis.z * 2.5  # just behind you
			m.global_position.y = 0.0
		creatures.append(m)
