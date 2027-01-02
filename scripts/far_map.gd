extends Node3D
## The simple map that is always loaded (owner's wish, 31 Dec 2026: "a more basic map asset everywhere ... like gta"). Every square
## kilometre that is not there in full is drawn from this: the ground every 20 m with the woods as raised canopy, water, roads and
## fields in one picture, buildings as plain blocks, bridges, lamps and windows after dark. Made by tools/far_map_bake.gd.
##
## main.gd calls full(key, true) in the same frame in which a tile goes on, and full(key, false) when it is taken off, so there is
## never a gap and never two grounds. The blocks stay a little longer, 0.45 m inside the real walls, until the tile's hand-made
## buildings are there as well.
## Without the file (or one of another version) main.gd draws the bare 50 m ground as before.

const VERSION := 2
const FILE := "res://data/terrain/simple.bin"
const PX := 256                    # points of the picture along a tile
const STEP := 50                   # ground cells along a tile, 20 m each
const OUTER := 3                   # the ground beyond the map: squares of so many km ...
const RINGS := 4                   # ... so many deep
const TREES := [1500.0, 2200.0, 2800.0, 3200.0]      # ... and single trees
const SKIRT := 14.0
const REACH := [3200.0, 4500.0, 6500.0, 8000.0]      # m: how far blocks are drawn, Low to Ultra

var game: Node = null
var ready_now := false             # everything is in the scene
var _made: Node3D = null           # from the worker
var _from := {}                    # key -> {ground, blocks: [nodes], full: bool, t: seconds since it was full}
var _failed := false
var _lit := false
var _going := []                   # keys whose blocks wait for the last of the full tile
var _mat: ShaderMaterial
var _block_mat: ShaderMaterial
var _solid_mat: ShaderMaterial
var _tree_mat: ShaderMaterial
var _lamp_mat: ShaderMaterial
var picture: Texture2D = null      # the whole area from above, north up (minimap.gd)
var area := Rect2()                # ... and where it lies
var took := 0                      # ms on the worker
var bytes := 0                     # what it takes on the graphics card, about


static func read() -> Dictionary:
	if not FileAccess.file_exists(FILE): return {}
	var f := FileAccess.open(FILE, FileAccess.READ)
	if f.get_32() != 0x4d4c5053: return {}
	var size := f.get_64()
	var raw := f.get_buffer(f.get_length() - f.get_position()).decompress(size, FileAccess.COMPRESSION_ZSTD)
	var d = bytes_to_var(raw) if raw.size() == size else null
	return d if d is Dictionary and int(d.get("version", 0)) == VERSION else {}


static func write(d: Dictionary) -> void:
	var raw := var_to_bytes(d)
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_32(0x4d4c5053)
	f.store_64(raw.size())
	f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))


static func there() -> bool:
	return FileAccess.file_exists(FILE)


func setup(g: Node, mask: Texture2D, rect: Vector4) -> void:
	game = g
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/far_ground.gdshader")
	_mat.render_priority = 7
	_mat.set_shader_parameter("mask", mask)
	_mat.set_shader_parameter("rect", rect)
	_block_mat = ShaderMaterial.new()
	_block_mat.shader = load("res://shaders/far_blocks.gdshader")
	_tree_mat = ShaderMaterial.new()
	_tree_mat.shader = load("res://shaders/far_trees.gdshader")
	_lamp_mat = ShaderMaterial.new()
	_lamp_mat.shader = load("res://shaders/far_lamps.gdshader")
	_solid_mat = ShaderMaterial.new()
	_solid_mat.shader = load("res://shaders/far_solid.gdshader")


## On a worker: reads the file and makes every node, none of them in the scene.
func make() -> void:
	var t0 := Time.get_ticks_msec()
	var d := read()
	if d.is_empty():
		push_warning("The simple map's file is missing or of another version.")
		_failed = true
		return
	var ni := int(d.ni)
	var nj := int(d.nj)
	var x0 := float(d.i0) * 1000.0
	var z0 := float(d.j0) * 1000.0
	var hi := Image.create_from_data(int(d.hw), int(d.hh), false, Image.FORMAT_RF, d.h)
	_mat.set_shader_parameter("heights", ImageTexture.create_from_image(hi))
	picture = ImageTexture.create_from_image(Image.create_from_data(ni * PX, nj * PX, true, int(d.col_format), d.col))
	area = Rect2(x0, z0, ni * 1000.0, nj * 1000.0)
	_mat.set_shader_parameter("map", picture)
	_mat.set_shader_parameter("area", Vector4(x0, z0, ni * 1000.0, nj * 1000.0))
	bytes = (d.h as PackedByteArray).size() + (d.col as PackedByteArray).size()
	var hs: PackedFloat32Array = (d.h as PackedByteArray).to_float32_array()
	var top := Node3D.new()
	var grid := _grid()
	var block := _block()
	var ball := _ball()
	for key: String in d.tiles:
		if main_closing(): break
		var ij := key.split("_")
		var i := int(ij[0]) - int(d.i0)
		var j := int(ij[1]) - int(d.j0)
		var at := Vector3(x0 + i * 1000.0, 0.0, z0 + j * 1000.0)
		# how high it goes, for what is in the picture (every fifth point will do)
		var lo := INF
		var up := -INF
		for b in range(0, STEP + 1, 5):
			for a in range(0, STEP + 1, 5):
				var y := hs[(j * STEP + b) * int(d.hw) + i * STEP + a]
				lo = minf(lo, y)
				up = maxf(up, y)
		var box := AABB(Vector3(0, lo - 30.0, 0), Vector3(1000, up - lo + 60.0, 1000))
		var e := {"ground": _ground_node(grid, at, box), "blocks": [], "full": false}
		top.add_child(e.ground)
		var t: Array = d.tiles[key]
		var inst: PackedFloat32Array = t[0]
		if not inst.is_empty():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = block
			mm.instance_count = inst.size() / 20
			mm.buffer = inst
			bytes += inst.size() * 4
			e.blocks.append(_many(mm, _block_mat, at, lo, up, top))
		var trees: PackedFloat32Array = t[3]
		if not trees.is_empty():
			var tm := MultiMesh.new()
			tm.transform_format = MultiMesh.TRANSFORM_3D
			tm.mesh = ball
			tm.instance_count = trees.size() / 12
			tm.buffer = trees
			bytes += trees.size() * 4
			e.blocks.append(_many(tm, _tree_mat, at, lo, up, top))
		if not (t[1] as PackedVector3Array).is_empty():
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = t[1]
			arr[Mesh.ARRAY_CUSTOM0] = t[2]      # the colours, four bytes each
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			bytes += (t[1] as PackedVector3Array).size() * 16
			var si := MeshInstance3D.new()
			si.mesh = am
			si.material_override = _solid_mat
			si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			si.position = at
			top.add_child(si)
			e.blocks.append(si)
		if not (t[4] as PackedVector3Array).is_empty():
			var la := []
			la.resize(Mesh.ARRAY_MAX)
			la[Mesh.ARRAY_VERTEX] = t[4]
			var lm := ArrayMesh.new()
			lm.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, la)
			bytes += (t[4] as PackedVector3Array).size() * 12
			var li := MeshInstance3D.new()
			li.mesh = lm
			li.material_override = _lamp_mat
			li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			li.position = at
			li.visible = false
			top.add_child(li)
			e.lamps = li
		_from[key] = e
	# the land (or sea) beyond the edge of the map, so that it never ends in the air
	var w := ni * 1000.0
	var h := nj * 1000.0
	var s := OUTER * 1000.0
	for b in range(-RINGS, ceili(h / s) + RINGS):
		for a in range(-RINGS, ceili(w / s) + RINGS):
			var p := Vector2(a, b) * s
			# the squares along the far sides begin where the map ends
			if a >= ceili(w / s): p.x = w + (a - ceili(w / s)) * s
			if b >= ceili(h / s): p.y = h + (b - ceili(h / s)) * s
			if p.x >= 0.0 and p.x < w and p.y >= 0.0 and p.y < h: continue
			var wide := Vector2(s, s)
			if p.x >= 0.0 and p.x < w: wide.x = minf(s, w - p.x)
			if p.y >= 0.0 and p.y < h: wide.y = minf(s, h - p.y)
			var n := _ground_node(grid, Vector3(x0 + p.x, 0, z0 + p.y), AABB(Vector3(0, -30, 0), Vector3(1000, 260, 1000)))
			n.scale = Vector3(wide.x / 1000.0, 1.0, wide.y / 1000.0)
			top.add_child(n)
	took = Time.get_ticks_msec() - t0
	_made = top


func main_closing() -> bool:
	return bool(game.get("_closing"))


func _ground_node(grid: Mesh, at: Vector3, box: AABB) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = grid
	mi.material_override = _mat
	mi.custom_aabb = box
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	return mi


func _many(mm: MultiMesh, mat: Material, at: Vector3, lo: float, up: float, top: Node3D) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-60, lo - 30.0, -60), Vector3(1120, up - lo + 180.0, 1120))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	top.add_child(mi)
	return mi


## A tree 1 m high and wide, its widest part a little under the middle.
static func _ball() -> ArrayMesh:
	var v := PackedVector3Array()
	var r := [Vector3(0.5, 0.42, 0), Vector3(0, 0.42, 0.5), Vector3(-0.5, 0.42, 0), Vector3(0, 0.42, -0.5)]
	for k in 4:
		v.append_array(PackedVector3Array([r[k], r[(k + 1) % 4], Vector3(0, 1, 0), r[k], r[(k + 1) % 4], Vector3(0, 0, 0)]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


## The grid of one tile, flat, with skirts; fewer triangles further off.
static func _grid() -> ArrayMesh:
	var m := STEP + 1
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	for b in m:
		for a in m:
			v.append(Vector3(a * 1000.0 / STEP, 0.0, b * 1000.0 / STEP))
	var rim := PackedInt32Array()          # round the edge once
	for a in STEP: rim.append(a)
	for b in STEP: rim.append(b * m + STEP)
	for a in STEP: rim.append(STEP * m + STEP - a)
	for b in STEP: rim.append((STEP - b) * m)
	for k in rim: v.append(v[k] + Vector3.DOWN * SKIRT)
	nr.resize(v.size())
	nr.fill(Vector3.UP)
	var at := func(step: int) -> PackedInt32Array:
		var ix := PackedInt32Array()
		for b in range(0, STEP, step):
			for a in range(0, STEP, step):
				var k := b * m + a
				ix.append_array(PackedInt32Array([k, k + step, k + step * m, k + step, k + step * m + step, k + step * m]))
		for q in range(0, rim.size(), step):
			var r := (q + step) % rim.size()
			ix.append_array(PackedInt32Array([rim[q], m * m + q, rim[r], rim[r], m * m + q, m * m + r]))
		return ix
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_INDEX] = at.call(1)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {2.0: at.call(2), 7.0: at.call(5)})
	return am


## The block: four walls and a roof, 14 triangles; what each corner is stands in UV and UV2 (shaders/far_blocks.gdshader).
static func _block() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uw := PackedVector2Array()
	var put := func(kind: float, pts: Array) -> void:
		for t in ([0, 1, 2, 0, 2, 3] if pts.size() == 4 else [0, 1, 2]):
			var p: Vector3 = pts[t]
			v.append(Vector3(p.x, p.y, p.z))
			n.append(Vector3.RIGHT)
			uv.append(Vector2(kind, p.y))
			uw.append(Vector2(p.x, p.z))
	for s: float in [-0.5, 0.5]:
		put.call(0.0, [Vector3(-0.5, 0, s), Vector3(0.5, 0, s), Vector3(0.5, 1, s), Vector3(-0.5, 1, s)])
		put.call(0.3, [Vector3(s, 0, -0.5), Vector3(s, 0, 0.5), Vector3(s, 1, 0.5), Vector3(s, 1, -0.5)])
		put.call(1.0, [Vector3(-0.5, 1, s), Vector3(0.5, 1, s), Vector3(0.5, 2, 0), Vector3(-0.5, 2, 0)])
		put.call(2.0, [Vector3(s, 1, -0.5), Vector3(s, 1, 0.5), Vector3(s, 2, 0)])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uw
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


func _process(_dt: float) -> void:
	if _failed:
		game.far_map = null
		game._far_ground()
		queue_free()
		return
	if _made != null and not ready_now:
		add_child(_made)
		ready_now = true
		for key: String in _from:
			if (game.tiles.get(key, {}) as Dictionary).has("node"): full(key, true)
	if not ready_now: return
	_block_mat.set_shader_parameter("reach", REACH[clampi(game.quality, 0, 3)])
	_tree_mat.set_shader_parameter("reach", TREES[clampi(game.quality, 0, 3)])
	var lit: bool = game.daynight != null and game.daynight.night >= 0.02
	if lit != _lit:
		_lit = lit
		for e: Dictionary in _from.values():
			if e.has("lamps"): (e.lamps as Node3D).visible = lit and not e.full
	for q in range(_going.size() - 1, -1, -1):
		var key: String = _going[q]
		var t: Dictionary = game.tiles.get(key, {})
		var e: Dictionary = _from[key]
		if not e.full:
			_going.remove_at(q)
			continue
		if t.has("models_in") and game.attach_head >= game.attach_queue.size():
			_going.remove_at(q)
			for b: Node3D in e.blocks: b.visible = false


## The full tile has come (on) or gone. At once: the ground changes in the same frame.
func full(key: String, on: bool) -> void:
	if not ready_now or not _from.has(key) or _from[key].full == on: return
	var e: Dictionary = _from[key]
	e.full = on
	(e.ground as Node3D).visible = not on
	if e.has("lamps"): (e.lamps as Node3D).visible = _lit and not on
	for b: GeometryInstance3D in e.blocks:
		b.visible = true
		b.set_instance_shader_parameter("gone", 1.0 if on else 0.0)
	if on and not _going.has(key): _going.append(key)


## For tests: squares of which neither map, or both, draw the ground.
func wrong() -> Array:
	var bad := []
	for key: String in _from:
		var there_now: bool = (game.tiles.get(key, {}) as Dictionary).has("node")
		if (_from[key].ground as Node3D).visible == there_now: bad.append(key)
	return bad


func _exit_tree() -> void:
	if _made != null and not ready_now: _made.free()