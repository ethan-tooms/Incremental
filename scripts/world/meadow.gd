extends Node3D
## Zone 2. Builds the Backyard fence (with the Garden Gate on the east side), the Meadow
## beyond it, its grass patches and (once bought) the Compost Chute. Greybox shapes until the
## art pass (Bucket 7). The gate swings open when the Garden Gate node is bought (D32).

signal player_entered  # first time the player walks into the Meadow (the Egg hatches in 5b)

const YARD_HALF := 19.0  # Backyard fence: square from -19 to 19
const GATE_HALF_WIDTH := 2.5
const MEADOW_MIN_X := 19.0
const MEADOW_MAX_X := 47.0
const MEADOW_HALF_Z := 14.0
const PATCH_SPOTS := [Vector3(27, 0, -6), Vector3(33, 0, 6), Vector3(40, 0, -7), Vector3(29, 0, 9), Vector3(42, 0, 5), Vector3(36, 0, -1)]
const CHUTE_SPOT := Vector3(22.5, 0, -4.0)

var player: Node3D  # set by main.gd
var patches: Array[GrassPatch] = []
var chute: Interactable
var entered := false
var _gate_hinge: Node3D
var _gate_shape: CollisionShape3D
var _fence_mat := StandardMaterial3D.new()


func _ready() -> void:
	_fence_mat.albedo_color = Color(0.55, 0.4, 0.26)
	# Backyard fence (west, north, south, and east with a gap for the gate).
	_fence(Vector3(-YARD_HALF, 0, 0), Vector3(0.15, 1.1, YARD_HALF * 2))
	_fence(Vector3(0, 0, -YARD_HALF), Vector3(YARD_HALF * 2, 1.1, 0.15))
	_fence(Vector3(0, 0, YARD_HALF), Vector3(YARD_HALF * 2, 1.1, 0.15))
	var side := (YARD_HALF - GATE_HALF_WIDTH)
	_fence(Vector3(YARD_HALF, 0, -GATE_HALF_WIDTH - side / 2.0), Vector3(0.15, 1.1, side))
	_fence(Vector3(YARD_HALF, 0, GATE_HALF_WIDTH + side / 2.0), Vector3(0.15, 1.1, side))
	_build_gate()
	# Meadow ground and fence.
	var ground := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(MEADOW_MAX_X - MEADOW_MIN_X, 0.02, MEADOW_HALF_Z * 2)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.55, 0.68, 0.3)
	gm.material = gmat
	ground.mesh = gm
	ground.position = Vector3((MEADOW_MIN_X + MEADOW_MAX_X) / 2.0, 0.0, 0)
	add_child(ground)
	var floor_body := StaticBody3D.new()  # the main ground ends at x=30
	var fs := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(MEADOW_MAX_X - MEADOW_MIN_X, 1.0, MEADOW_HALF_Z * 2)
	fs.shape = fbox
	floor_body.add_child(fs)
	floor_body.position = Vector3((MEADOW_MIN_X + MEADOW_MAX_X) / 2.0, -0.5, 0)
	add_child(floor_body)
	var w := MEADOW_MAX_X - MEADOW_MIN_X
	_fence(Vector3(MEADOW_MIN_X + w / 2.0, 0, -MEADOW_HALF_Z), Vector3(w, 1.1, 0.15))
	_fence(Vector3(MEADOW_MIN_X + w / 2.0, 0, MEADOW_HALF_Z), Vector3(w, 1.1, 0.15))
	_fence(Vector3(MEADOW_MAX_X, 0, 0), Vector3(0.15, 1.1, MEADOW_HALF_Z * 2))
	var sign_label := Label3D.new()
	sign_label.text = "MEADOW"
	sign_label.font_size = 96
	sign_label.outline_size = 16
	sign_label.position = Vector3(YARD_HALF + 0.3, 2.2, 0)
	sign_label.rotation.y = -PI / 2.0  # readable from the Backyard side
	add_child(sign_label)

	Game.economy.upgrade_bought.connect(func(_id, _lv): sync(true))
	Game.economy.garden.sector_completed.connect(func(_s): sync(true))
	sync(false)


func _process(_delta: float) -> void:
	if not entered and Game.economy.meadow_open() and is_instance_valid(player) \
			and player.global_position.x > MEADOW_MIN_X + 0.5:
		entered = true
		player_entered.emit()


## Matches the world to the tree: gate open, patch count, chute.
func sync(animate: bool) -> void:
	var e := Game.economy
	if e.meadow_open() and _gate_shape.disabled == false:
		_gate_shape.disabled = true
		if animate:
			_gate_hinge.create_tween().tween_property(_gate_hinge, "rotation:y", deg_to_rad(-105), 1.2) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			_gate_hinge.rotation.y = deg_to_rad(-105)
	while patches.size() < mini(e.grass_patches(), PATCH_SPOTS.size()):
		var p := GrassPatch.new()
		add_child(p)
		p.position = PATCH_SPOTS[patches.size()]
		patches.append(p)
	if e.levels.chute > 0 and chute == null:
		chute = preload("res://scripts/world/compost_chute.gd").new()
		add_child(chute)
		chute.position = CHUTE_SPOT


func _build_gate() -> void:
	for z in [-GATE_HALF_WIDTH, GATE_HALF_WIDTH]:
		_fence(Vector3(YARD_HALF, 0, z), Vector3(0.3, 1.6, 0.3))
	_gate_hinge = Node3D.new()
	_gate_hinge.position = Vector3(YARD_HALF, 0, -GATE_HALF_WIDTH)
	add_child(_gate_hinge)
	var panel := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.12, 1.2, GATE_HALF_WIDTH * 2)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.78, 0.6, 0.35)
	pm.material = pmat
	panel.mesh = pm
	panel.position = Vector3(0, 0.6, GATE_HALF_WIDTH)
	_gate_hinge.add_child(panel)
	var body := StaticBody3D.new()  # the closed gate blocks the way (not part of the hinge)
	_gate_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 2.0, GATE_HALF_WIDTH * 2)
	_gate_shape.shape = box
	body.add_child(_gate_shape)
	body.position = Vector3(YARD_HALF, 1.0, 0)
	add_child(body)


func _fence(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = center + Vector3(0, size.y / 2.0, 0)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _fence_mat
	mesh.mesh = bm
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size + Vector3(0, 1.0, 0)  # a bit taller than it looks so you can't hop it
	shape.shape = box
	shape.position.y = 0.5
	body.add_child(shape)
	add_child(body)
