extends Node3D
## Builds the growing Backyard in the world (Bucket 5c, D54): the painted ground that turns from
## dirt to grass square by square, grass tufts and flowers on grown squares, a sign and corner
## pegs for each of the 9 sectors, the Potting Bench, the rain barrel, and a landmark that
## appears when a sector is finished (Old Oak, hedge, pond…).

const BENCH_SPOT := Vector3(-3.6, 0, -1.6)
const BARREL_SPOT := Vector3(-3.4, 0, 2.6)
const PX := 4  # ground texture pixels per square
const TUFTS := 3  # grass tufts per grown square
const DIRT := Color(0.45, 0.33, 0.21)
const DIRT_DARK := Color(0.38, 0.27, 0.17)
const SOWN := Color(0.33, 0.23, 0.14)
const SEED := Color(0.85, 0.75, 0.5)
const WET := Color(0.24, 0.17, 0.11)
const REPAINT_EVERY := 0.4  # seconds between redraws of squares that are growing

var bench: Interactable
var barrel: Interactable
var pond: Interactable  # appears with the Pond Side
var lawn_patches: Array[GrassPatch] = []
var _image: Image
var _tex: ImageTexture
var _noise := PackedFloat32Array()  # a fixed random 0..1 per ground pixel
var _tufts: MultiMesh
var _accents: MultiMesh
var _signs: Dictionary = {}  # sector -> Label3D
var _landmarks: Dictionary = {}  # sector -> Node3D
var _sprinklers := false
var _repaint_left := 0.0
var _dirty_signs := true


func _ready() -> void:
	bench = preload("res://scripts/world/potting_bench.gd").new()
	add_child(bench)
	bench.position = BENCH_SPOT
	bench.rotation.y = PI / 2.0
	barrel = preload("res://scripts/world/rain_barrel.gd").new()
	add_child(barrel)
	barrel.position = BARREL_SPOT
	_build_ground()
	_build_plants()
	_build_sectors()
	var g := Game.economy.garden
	g.cells_changed.connect(_on_cells_changed)
	g.sector_completed.connect(func(s): sync(s))
	Game.economy.upgrade_bought.connect(func(_id, _lv): sync())
	_on_cells_changed(PackedInt32Array(range(Garden.cell_count())))
	sync()


func _process(delta: float) -> void:
	_repaint_left -= delta
	if _repaint_left <= 0.0:
		_repaint_left = REPAINT_EVERY
		var g := Game.economy.garden
		var growing := PackedInt32Array()
		for i in g._active:
			if g.stage[i] == Garden.Cell.GROWING:
				growing.append(i)
		if not growing.is_empty():
			_paint(growing)
	if _dirty_signs:
		_dirty_signs = false
		_refresh_signs()


# --- Ground ----------------------------------------------------------------------------------

func _build_ground() -> void:
	var size := Garden.N * PX
	_image = Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_noise.resize(size * size)
	for k in size * size:
		_noise[k] = rng.randf()
	_tex = ImageTexture.create_from_image(_image)
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(Garden.N * Garden.CELL, Garden.N * Garden.CELL)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _tex
	mat.roughness = 1.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	pm.material = mat
	plane.mesh = pm
	plane.position = Vector3(Garden.GRID_MIN + Garden.N * Garden.CELL / 2.0, 0.012, Garden.GRID_MIN + Garden.N * Garden.CELL / 2.0)
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plane)


func _on_cells_changed(cells: PackedInt32Array) -> void:
	_paint(cells)
	_update_plants(cells)
	_dirty_signs = true
	if cells.size() == Garden.cell_count() and is_node_ready():
		sync()  # a reload or grow_all: landmarks and Lawn patches may have changed


## Redraws the ground pixels of some squares.
func _paint(cells: PackedInt32Array) -> void:
	var g := Game.economy.garden
	var size := Garden.N * PX
	for i in cells:
		var cx := i % Garden.N
		var cz := i / Garden.N
		var st := g.stage[i]
		var grass: Color = Garden.SECTORS[Garden.sector_of(i)].grass
		var edge_x := cx % Garden.SECTOR_N
		var edge_z := cz % Garden.SECTOR_N
		for py in PX:
			for px in PX:
				var x := cx * PX + px
				var y := cz * PX + py
				var r := _noise[y * size + x]
				var c: Color
				match st:
					Garden.Cell.BARE:
						c = DIRT.lerp(DIRT_DARK, r * 0.6)
					Garden.Cell.SOWN:
						c = SEED if r > 0.82 else SOWN.lerp(DIRT_DARK, r * 0.3)
					Garden.Cell.GROWING:
						c = grass.darkened(0.2) if r < g.timer[i] * 0.9 else WET.lerp(SOWN, r * 0.3)
					_:
						c = grass.lerp(grass.lightened(0.18), r)
				# a faint line along sector edges so you can see where each one ends
				if (edge_x == 0 and px == 0) or (edge_z == 0 and py == 0) \
						or (edge_x == Garden.SECTOR_N - 1 and px == PX - 1) or (edge_z == Garden.SECTOR_N - 1 and py == PX - 1):
					c = c.darkened(0.18)
				_image.set_pixel(x, y, c)
	_tex.update(_image)


# --- Grass and flowers on grown squares --------------------------------------------------------

func _build_plants() -> void:
	var blade := CylinderMesh.new()  # a three-sided cone: one tuft of grass
	blade.top_radius = 0.0
	blade.bottom_radius = 0.07
	blade.height = 0.2
	blade.radial_segments = 3
	blade.rings = 1
	var bmat := StandardMaterial3D.new()
	bmat.vertex_color_use_as_albedo = true
	bmat.vertex_color_is_srgb = true
	bmat.roughness = 0.9
	blade.material = bmat
	_tufts = MultiMesh.new()
	_tufts.transform_format = MultiMesh.TRANSFORM_3D
	_tufts.use_colors = true
	_tufts.mesh = blade
	_tufts.instance_count = Garden.cell_count() * TUFTS
	var bloom := SphereMesh.new()  # a flower head (or berry, or daisy) on some squares
	bloom.radius = 0.07
	bloom.height = 0.1
	bloom.radial_segments = 8
	bloom.rings = 4
	var fmat := StandardMaterial3D.new()
	fmat.vertex_color_use_as_albedo = true
	fmat.vertex_color_is_srgb = true
	fmat.roughness = 0.7
	bloom.material = fmat
	_accents = MultiMesh.new()
	_accents.transform_format = MultiMesh.TRANSFORM_3D
	_accents.use_colors = true
	_accents.mesh = bloom
	_accents.instance_count = Garden.cell_count()
	for mm in [_tufts, _accents]:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _update_plants(cells: PackedInt32Array) -> void:
	var g := Game.economy.garden
	var hidden := Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -5, 0))
	for i in cells:
		var grown := g.stage[i] == Garden.Cell.GROWN
		var rng := RandomNumberGenerator.new()
		rng.seed = i * 7919 + 13
		var center := Garden.cell_center(i)
		var d: Dictionary = Garden.SECTORS[Garden.sector_of(i)]
		var grass: Color = d.grass
		for k in TUFTS:
			var pos := center + Vector3(rng.randf_range(-0.42, 0.42), 0.0, rng.randf_range(-0.42, 0.42))
			var s := rng.randf_range(0.7, 1.3)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.4), s))
			_tufts.set_instance_transform(i * TUFTS + k, Transform3D(basis, pos + Vector3(0, 0.1 * basis.y.y, 0)) if grown else hidden)
			_tufts.set_instance_color(i * TUFTS + k, grass.darkened(0.1).lerp(grass.lightened(0.12), rng.randf()))
		var flower := grown and rng.randf() < float(d.density)
		var accents: Array = d.accent
		var fpos := center + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(0.22, 0.34), rng.randf_range(-0.35, 0.35))
		_accents.set_instance_transform(i, Transform3D(Basis(), fpos) if flower else hidden)
		_accents.set_instance_color(i, accents[rng.randi() % accents.size()])


# --- Sectors: pegs and signs -------------------------------------------------------------------

func _build_sectors() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.85, 0.8, 0.68)
	var lines := [-18.0, -6.0, 6.0, 18.0]
	for x in lines:
		for z in lines:
			var peg := MeshInstance3D.new()
			var m := CylinderMesh.new()
			m.top_radius = 0.05
			m.bottom_radius = 0.06
			m.height = 0.5
			m.material = wood
			peg.mesh = m
			peg.position = Vector3(x, 0.25, z)
			add_child(peg)
	for sector in Garden.sector_ids():
		var label := Label3D.new()
		label.font_size = 52
		label.outline_size = 12
		label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		label.position = _sign_spot(sector) + Vector3(0, 2.4, 0)
		add_child(label)
		_signs[sector] = label


## Where a sector's sign floats: the middle, nudged away from the bin and the fence gate.
func _sign_spot(sector: String) -> Vector3:
	var c := Garden.sector_center(sector)
	if sector == "bin_yard":
		return c + Vector3(0, 0, -1.0)
	return c


func _refresh_signs() -> void:
	var g := Game.economy.garden
	for sector in _signs:
		var name: String = Garden.SECTORS[sector].name
		if g.is_complete(sector):
			_signs[sector].text = "%s\n✓ grown" % name
			_signs[sector].modulate = Color(0.75, 1.0, 0.55)
		else:
			_signs[sector].text = "%s\n%d%%" % [name, floori(g.sector_progress(sector) * 100.0)]
			_signs[sector].modulate = Color.WHITE


# --- Things that appear: landmarks, Lawn patches, sprinklers -----------------------------------

## Matches the world to the garden. `fresh` is a sector that was just finished (it pops in).
func sync(fresh := "") -> void:
	var e := Game.economy
	for sector in _landmarks.keys():  # a reload can un-finish a sector
		if not e.garden.is_complete(sector):
			_landmarks[sector].queue_free()
			_landmarks.erase(sector)
			if sector == "pond":
				pond = null
	while lawn_patches.size() > e.lawn_patches():
		lawn_patches.pop_back().queue_free()
	for sector in Garden.sector_ids():
		if e.garden.is_complete(sector) and not _landmarks.has(sector):
			var node := _build_landmark(sector)
			_landmarks[sector] = node
			if sector == fresh:
				node.scale = Vector3(0.2, 0.2, 0.2)
				node.create_tween().tween_property(node, "scale", Vector3.ONE, 0.7) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var lawn := Garden.sector_center("lawn")
	var spots := [lawn + Vector3(-2.0, 0, -2.6), lawn + Vector3(2.2, 0, 2.4)]
	while lawn_patches.size() < e.lawn_patches():
		var p := GrassPatch.new()
		add_child(p)
		p.position = spots[lawn_patches.size() % spots.size()]
		lawn_patches.append(p)
	if e.levels.sprinkler > 0 and not _sprinklers:
		_sprinklers = true
		for sector in Garden.sector_ids():
			var at := Garden.sector_center(sector) + Vector3(2.0, 0, 2.0)
			_add_sprinkler(at)
	_dirty_signs = true


func _build_landmark(sector: String) -> Node3D:
	var root := Node3D.new()
	root.position = Garden.sector_center(sector)
	add_child(root)
	match sector:
		"flower": _sunflowers(root)
		"hedge": _hedge(root)
		"herbs": _planters(root)
		"bramble": _brambles(root)
		"bin_yard": _birdbath(root)
		"oak": _oak(root)
		"veggie": _veggies(root)
		"pond": _pond(root)
		_: pass  # the Lawn's landmark is its grass patches (sync)
	return root


func _sunflowers(root: Node3D) -> void:
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		var at := Vector3(cos(a) * 2.2, 0, sin(a) * 2.2)
		var h := 1.4 + 0.25 * (k % 3)
		_part(root, _cyl(0.04, 0.05, h, Color(0.3, 0.55, 0.2)), at + Vector3(0, h / 2.0, 0))
		var head := _cyl(0.32, 0.32, 0.06, Color(1.0, 0.8, 0.1))
		head.rotation.x = PI / 2.0 - 0.4
		_part(root, head, at + Vector3(0, h, 0))
		var middle := _cyl(0.16, 0.16, 0.08, Color(0.4, 0.24, 0.1))
		middle.rotation.x = PI / 2.0 - 0.4
		_part(root, middle, at + Vector3(0, h, 0.03))


func _hedge(root: Node3D) -> void:
	# a hedge along the back fence
	var back := Vector3(0, 0, -5.0)
	_part(root, _box(Vector3(10.0, 1.3, 1.0), Color(0.22, 0.45, 0.18)), back + Vector3(0, 0.65, 0))
	for k in 9:
		_part(root, _ball(0.65, Color(0.25, 0.5, 0.2).lerp(Color(0.3, 0.56, 0.22), (k % 3) / 2.0)),
			back + Vector3(-4.4 + k * 1.1, 1.25, 0))
	_solid(root, back + Vector3(0, 0.65, 0), Vector3(10.0, 1.3, 1.0))


func _planters(root: Node3D) -> void:
	for k in 3:
		var at := Vector3(-3.0 + k * 3.0, 0, 0)
		_part(root, _box(Vector3(1.8, 0.5, 0.8), Color(0.5, 0.36, 0.22)), at + Vector3(0, 0.25, 0))
		for j in 5:
			_part(root, _ball(0.18, Color(0.55, 0.4, 0.8) if j % 2 == 0 else Color(0.35, 0.55, 0.3)),
				at + Vector3(-0.7 + j * 0.35, 0.62, 0))


func _brambles(root: Node3D) -> void:
	for k in 4:
		var a := TAU * k / 4.0 + 0.6
		var at := Vector3(cos(a) * 2.6, 0, sin(a) * 2.6)
		for j in 4:
			_part(root, _ball(0.45, Color(0.18, 0.34, 0.14)), at + Vector3(cos(j * 1.7) * 0.4, 0.45 + 0.1 * j, sin(j * 1.7) * 0.4))
		for j in 6:
			_part(root, _ball(0.07, Color(0.45, 0.08, 0.2)), at + Vector3(cos(j) * 0.55, 0.7 + 0.08 * (j % 3), sin(j) * 0.55))


func _birdbath(root: Node3D) -> void:
	var at := Vector3(3.6, 0, 3.6)
	var stone := Color(0.72, 0.72, 0.68)
	_part(root, _cyl(0.12, 0.2, 0.8, stone), at + Vector3(0, 0.4, 0))
	_part(root, _cyl(0.55, 0.35, 0.18, stone), at + Vector3(0, 0.88, 0))
	_part(root, _cyl(0.48, 0.48, 0.02, Color(0.35, 0.6, 0.9)), at + Vector3(0, 0.97, 0))


func _oak(root: Node3D) -> void:
	var h := 3.6
	_part(root, _cyl(0.22, 0.32, h, Color(0.38, 0.26, 0.15)), Vector3(0, h / 2.0, 0))
	for k in 8:
		var a := TAU * k / 8.0
		_part(root, _ball(1.5, Color(0.25, 0.5, 0.2).lerp(Color(0.35, 0.6, 0.25), (k % 3) / 2.0)),
			Vector3(cos(a) * 1.3, h + 0.3 * sin(k * 2.0), sin(a) * 1.3))
	_part(root, _ball(1.8, Color(0.28, 0.54, 0.22)), Vector3(0, h + 0.9, 0))
	_solid(root, Vector3(0, h / 2.0, 0), Vector3(0.6, h, 0.6))


func _veggies(root: Node3D) -> void:
	for row in 3:
		for k in 6:
			var at := Vector3(-3.0 + k * 1.2, 0, -2.0 + row * 2.0)
			if row == 1:
				_part(root, _cyl(0.06, 0.02, 0.25, Color(0.95, 0.5, 0.15)), at + Vector3(0, 0.1, 0))  # carrot
				_part(root, _ball(0.12, Color(0.35, 0.65, 0.25)), at + Vector3(0, 0.3, 0))
			else:
				_part(root, _ball(0.3, Color(0.55, 0.75, 0.4)), at + Vector3(0, 0.22, 0))  # cabbage


func _pond(root: Node3D) -> void:
	_part(root, _cyl(2.6, 2.6, 0.04, Color(0.28, 0.5, 0.75)), Vector3(0, 0.04, 0))
	for k in 14:
		var a := TAU * k / 14.0
		_part(root, _ball(0.28, Color(0.6, 0.6, 0.58)), Vector3(cos(a) * 2.75, 0.08, sin(a) * 2.75))
	for k in 3:
		var pad := _cyl(0.3, 0.3, 0.02, Color(0.3, 0.6, 0.25))
		_part(root, pad, Vector3(-1.0 + k * 0.9, 0.07, 0.6 - k * 0.5))
	pond = preload("res://scripts/world/rain_barrel.gd").new()
	pond.pond = true
	root.add_child(pond)
	pond.position = Vector3(0, 0, 0)


func _add_sprinkler(at: Vector3) -> void:
	var post := _cyl(0.04, 0.05, 0.5, Color(0.3, 0.32, 0.36))
	post.position = at + Vector3(0, 0.25, 0)
	add_child(post)
	var head := _ball(0.1, Color(0.35, 0.65, 1.0))
	head.position = at + Vector3(0, 0.52, 0)
	add_child(head)
	var spin := head.create_tween().set_loops()
	spin.tween_property(head, "rotation:y", TAU, 1.5).from(0.0)


# --- Mesh helpers ----------------------------------------------------------------------------

func _part(root: Node3D, mesh: MeshInstance3D, pos: Vector3) -> void:
	mesh.position = pos
	root.add_child(mesh)


func _solid(root: Node3D, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	root.add_child(body)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


func _cyl(top: float, bottom: float, h: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.material = _mat(c)
	mi.mesh = m
	return mi


func _box(size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	m.material = _mat(c)
	mi.mesh = m
	return mi


func _ball(r: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 1.7
	m.material = _mat(c)
	mi.mesh = m
	return mi
