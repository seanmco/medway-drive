class_name PlantKit
## One kit of plants for the whole map: six trees in three sizes, three bushes, two hedges, two grasses.
## Each plant is drawn as a near model, a middle model and, for trees and bushes, a flat picture; a simple fourth
## model casts the shadow. Everything goes out in MultiMeshes with one shared sheet.
##
##   var a := PackedFloat32Array()
##   PlantKit.add(a, PlantKit.pick(9.0, 0.3, "street"), Vector3(x, y, z), 0.3)
##   parent.add_child(PlantKit.plants(a))
##   parent.add_child(PlantKit.hedges([{"line": PackedVector3Array([...]), "high": 1.6, "deep": 0.7}, ...]))
##   parent.add_child(PlantKit.grasses(PackedVector3Array([...]), PackedVector3Array([...])))
## One call of each for a tile: everything of a kind is then drawn together.
##
## The build functions may run on a worker thread once warm() has been called on the main thread.

const DIR := "res://kit/"
const KINDS := ["plane", "oak", "birch", "cherry", "hawthorn", "poplar"]
const SIZES := ["small", "medium", "large"]
const BUSHES := ["bush_round", "bush_laurel", "bush_bramble"]
const TALL := [[6.5, 11.0, 17.0], [5.0, 9.0, 14.0], [5.5, 9.5, 13.5], [3.6, 5.6, 8.0], [2.6, 4.2, 6.2], [8.0, 15.0, 22.0]]
const BUSH_TALL := [1.55, 1.9, 1.25]
## Which kinds grow where, by number in KINDS; a kind named twice is twice as common.
const PLACES := {
	"street": [0, 0, 2, 3, 3], "garden": [2, 3, 3, 4], "park": [0, 1, 1, 2, 3], "lane": [1, 1, 4, 4, 4, 2], "field": [1, 4, 4, 5], "wood": [1, 1, 2, 4],
	"birch": [2], "plane": [0],
}
const STRIDE := 8            # number, x, y, z, turn, width, height, chance

## Rings in metres for each graphics preset (Low, Medium, High, Ultra): near model to, middle model to, picture to, shadow to
const RINGS := [[18.0, 60.0, 1000.0, 45.0], [20.0, 64.0, 1400.0, 75.0], [24.0, 78.0, 1700.0, 100.0], [50.0, 130.0, 2600.0, 260.0]]
## .. the last number: shadow to
const HEDGE_RINGS := [[10.0, 40.0, 500.0, 30.0], [14.0, 60.0, 650.0, 50.0], [18.0, 80.0, 800.0, 75.0], [32.0, 120.0, 1000.0, 130.0]]
const GRASS_RINGS := [[8.0, 20.0], [11.0, 32.0], [15.0, 40.0], [20.0, 65.0]]

## Brightness of the flat pictures of each kind (the last: bushes), measured so that they match the middle models from 9 to
## 19 h (judge.gd --part=match): first Low, where the middle models have no shadow at that distance, then Medium, then High and Ultra.
const FAR_LEVEL := [[1.05, 1.16, 1.05, 1.10, 1.11, 1.06, 1.09], [0.875, 0.98, 0.97, 0.95, 0.955, 0.96, 1.03], [0.88, 0.96, 0.955, 0.95, 0.975, 0.96, 1.04]]

## The crown's own shadow on the flat pictures for each preset: 0 where the shadow ends before they begin.
const FAR_SHADED := [0.0, 0.75, 0.75, 0.75]

static var preset := 2
static var reach := 1.0       # the player's tree distance: times every ring but the shadow's
static var stamp := 0         # goes up with every change of the two above: standing plants see it and change their rings
static var force := ""        # for tests: "near", "mid" or "far" shows that model at every distance
static var _mesh := {}
static var _mat := {}
static var _info: Dictionary
static var _quad: ArrayMesh
static var _kept: Array = []
static var _lock := Mutex.new()


## The graphics preset (0 Low .. 3 Ultra) and the player's tree distance. What stands already follows within a frame.
static func style(p: int, k: float) -> void:
	if p == preset and is_equal_approx(k, reach): return
	preset = clampi(p, 0, 3)
	reach = k
	stamp += 1


## near model to, middle model to, picture to, shadow to
static func rings() -> Array:
	var r: Array = RINGS[preset]
	return [r[0] * reach, r[1] * reach, r[2] * reach, r[3]]


## One ring of a hedge (k 0 near, 1 middle, 2 shadow, 3 far) or of grass (0 near, 1 middle): from, to, band.
static func bed_ring(grass_: bool, k: int) -> Array:
	var r: Array = (GRASS_RINGS if grass_ else HEDGE_RINGS)[preset]
	match k:
		0: return [0.0, r[0] * reach, 3.0]
		1: return [r[0] * reach, r[1] * reach, r[1] * reach * 0.45 if grass_ else 3.0]
		2: return [0.0, r[3], 3.0]
	return [r[1] * reach, r[2] * reach, 30.0]


## One small copy of every kind of surface of the kit, for the warm-up behind the loading screen (scripts/warmup.gd).
static func samples() -> Array:
	warm()
	var out := []
	var one := PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1, 0, 1])
	var hedge_more := {"bend_height": 30.0, "wind": 0.6, "edge": 0.35}
	var far := _node(one, 1, _quad, Vector3.ZERO, Vector3.ONE)
	far.material_override = _far_material(0.0, 1000.0)
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.append(far)
	for e: Array in [["tree_birch/small_near", {}], ["tree_birch/small_mid", {}], ["tree_birch/small_shade", {"shade": true}], ["bush_round/one_near", {}], ["hedge_clipped/run_a_mid", hedge_more], ["hedge_wild/run_a_near", hedge_more],
			["hedge_clipped/run_a_far", {"solid": true}]]:
		var n := _node(one, 1, _mesh[e[0]], Vector3.ZERO, Vector3.ONE)
		n.material_override = material(0.0, 1000.0, 1.0, e[1])
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if e[1].has("shade") or e[1].has("solid") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(n)
	return out


## Loads everything once. Call on the main thread, before any worker builds plants.
static func warm() -> void:
	if not _mesh.is_empty():
		return
	_info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "kit.json"))
	var files: Array = BUSHES + ["hedge_clipped", "hedge_wild", "grass"]
	for k: String in KINDS:
		files.append("tree_" + k)
	for f: String in files:
		var s: Node = (load(DIR + f + ".glb") as PackedScene).instantiate()
		for c in s.find_children("*", "MeshInstance3D", true, false):
			_mesh[f + "/" + c.name] = (c as MeshInstance3D).mesh
		s.free()
	_quad = ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	for f: String in ["plants.gdshader", "plants_tree.gdshader", "plants_grass.gdshader", "plants_shade.gdshader", "plants_solid.gdshader", "plants_far.gdshader", "plants_sheet.res", "far_sheet.res", "far_normal.res"]:       # nothing is loaded while driving
		_kept.append(load(DIR + f))


## Triangles of a model by its name, such as "tree_oak/large_near" or "hedge_wild/post_mid". Call warm() first.
static func triangles(id: String) -> int:
	if not _info.triangles.has(id):
		if not id.ends_with("_far"): push_error("PlantKit.triangles: no model called " + id)
		return 2 if id.ends_with("_far") else 0          # flat pictures of trees and bushes
	return int(_info.triangles[id])


## [number, scale] of the plant that suits a measured height in metres. chance 0..1, the same every time for one place.
static func pick(height: float, chance: float, place := "street") -> Array:
	var c: Array = PLACES[place]
	var ok: Array = []
	for k: int in c:       # leave out kinds that never grow so tall or stay so low
		if height <= TALL[k][2] * 1.25 and height >= TALL[k][0] * 0.7:
			ok.append(k)
	if ok.is_empty():
		ok = [5] if height > 17.0 else ([4] if height < 3.6 else [1])
	var k: int = ok[int(chance * 997.0) % ok.size()]
	var best := 0
	for s in 3:
		if absf(log(height / TALL[k][s])) < absf(log(height / TALL[k][best])):
			best = s
	return [k * 3 + best, height / TALL[k][best]]


## Puts one plant on the list. what: [number, scale] from pick(), or your own (0..17 trees, 18..20 bushes).
static func add(list: PackedFloat32Array, what: Array, at: Vector3, chance: float) -> void:
	var s := float(what[1])
	var wide := s * (0.90 + 0.22 * fposmod(chance * 13.7, 1.0))
	list.append_array(PackedFloat32Array([what[0], at.x, at.y, at.z, chance * 40.0, wide, s, chance]))


## All plants of a list as one node (scripts in plant_field.gd). Near the camera it holds one MultiMesh for each model and
## refills them as the camera moves; the flat pictures stand in fixed blocks of 256 m. One list for each tile is right.
static func plants(list: PackedFloat32Array) -> Node3D:
	warm()
	var root := PlantField.new()
	root.name = "Plants"
	root.stamp = stamp
	var r: Array = rings()
	if force in ["", "far"]:
		var g := {}
		for i in range(0, list.size(), STRIDE):
			var id := Vector2i(floori(list[i + 1] / 256.0), floori(list[i + 3] / 256.0))
			if not g.has(id):
				g[id] = PackedInt32Array()
			g[id].append(i)
		var from: float = r[1] if force == "" else 0.0
		for id: Vector2i in g:
			var lo := INF
			var hi := -INF
			for i: int in g[id]:
				lo = minf(lo, list[i + 2])
				hi = maxf(hi, list[i + 2] + 26.0 * list[i + 6])
			var mid := Vector3((id.x + 0.5) * 256.0, (lo + hi) * 0.5, (id.y + 0.5) * 256.0)
			var buf := PackedFloat32Array()
			for i: int in g[id]:
				buf.append_array(row(list, i, mid, false))
			var node := _node(buf, g[id].size(), _quad, mid, Vector3(272.0, hi - lo + 2.0, 272.0))
			node.name = "Far_%d_%d" % [id.x, id.y]
			far_ring(node, from, r[2])
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(node)
	root.fill(list, r if force == "" else ([5000.0, 0.0, 0.0, r[3]] if force == "near" else ([0.0, 5000.0, 0.0, r[3]] if force == "mid" else [0.0, 0.0, 0.0, r[3]])))
	return root


## The distances of one block of flat pictures. (193 m: from the middle of a block to its corner and a little more.)
static func far_ring(node: GeometryInstance3D, from: float, to: float) -> void:
	node.material_override = _far_material(from, to)
	node.visibility_range_begin = from - 193.0 if from > 193.0 + 12.0 else 0.0
	node.visibility_range_end = to + 193.0


static func mesh(n: int, ring: int) -> Mesh:
	return _mesh[("tree_%s/%s" % [KINDS[n / 3], SIZES[n % 3]] if n < 18 else BUSHES[n - 18] + "/one") + ["_near", "_mid", "", "_shade"][ring]]

## The shadow of a small tree is that of the large one of its kind, made smaller: a third of the draws.
static func model(n: int, ring: int) -> int:
	return n - n % 3 + 2 if ring == 3 and n < 18 else n


## The way each plant differs in colour: hue, brightness, autumn.
static func shade(chance: float) -> Vector3:
	return Vector3(fposmod(chance * 7.3, 1.0), 0.86 + 0.26 * fposmod(chance * 3.9, 1.0), 0.0)


## The sixteen numbers of one plant in a MultiMesh, with its place measured from mid.
static func row(l: PackedFloat32Array, i: int, mid: Vector3, shadow: bool) -> PackedFloat32Array:
	var c := cos(l[i + 4])
	var s := sin(l[i + 4])
	var w := l[i + 5]
	var hi := l[i + 6]
	if shadow:
		var one: Dictionary = _info.flat[int(l[i])]
		var big: Dictionary = _info.flat[model(int(l[i]), 3)]
		w *= one.half_width / big.half_width
		hi *= one.height / big.height
	var h := shade(l[i + 7])
	if l[i + 7] >= 2.0: h = Vector3(0.9, 0.62, 0.85)      # a copper-leaved tree
	return PackedFloat32Array([c * w, 0.0, s * w, l[i + 1] - mid.x, 0.0, hi, 0.0, l[i + 2] - mid.y, -s * w, 0.0, c * w, l[i + 3] - mid.z, h.x, h.y, h.z, l[i]])

static func _node(buf: PackedFloat32Array, n: int, mesh: Mesh, at: Vector3, box: Vector3) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.buffer = buf
	mm.custom_aabb = AABB(-box * 0.5, box)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.position = at
	return node


static func material(from: float, to: float, band: float, more := {}) -> ShaderMaterial:
	_lock.lock()
	var id := "%f %f %f %s" % [from, to, band, more]
	if not _mat.has(id):
		var m := ShaderMaterial.new()
		m.shader = load(DIR + ("plants_shade.gdshader" if more.has("shade") else ("plants_solid.gdshader" if more.has("solid") else ("plants_grass.gdshader" if more.has("grass") else ("plants_tree.gdshader" if more.is_empty() else "plants.gdshader")))))
		m.set_shader_parameter("sheet", load(DIR + "plants_sheet.res"))
		m.set_shader_parameter("ring_from", from)
		m.set_shader_parameter("ring_to", to)
		m.set_shader_parameter("band", band)
		for k: String in more:
			m.set_shader_parameter(k, more[k])
		_mat[id] = m
	var got: ShaderMaterial = _mat[id]      # (another thread may be adding one as soon as the lock is off)
	_lock.unlock()
	return got


static func _far_material(from: float, to: float) -> ShaderMaterial:
	_lock.lock()
	var id := "far %d %f %f" % [preset, from, to]
	if not _mat.has(id):
		var m := ShaderMaterial.new()
		m.shader = load(DIR + "plants_far.gdshader")
		m.set_shader_parameter("sheet", load(DIR + "far_sheet.res"))
		m.set_shader_parameter("facing", load(DIR + "far_normal.res"))
		m.set_shader_parameter("ring_from", from)
		m.set_shader_parameter("ring_to", to)
		var a: Array[Vector4] = []
		m.set_shader_parameter("sheet_size", Vector2(_info.sheet[0], _info.sheet[1]))
		var b: Array[Vector4] = []
		for f: Dictionary in _info.flat:
			for c: Array in f.cells:
				a.append(Vector4(c[0], c[1], c[2], c[3]))
			b.append(Vector4(f.box[0], f.box[1], FAR_LEVEL[mini(preset, 2)][b.size() / 3], f.fill))
		m.set_shader_parameter("shaded", FAR_SHADED[preset])
		m.set_shader_parameter("cells", a)
		m.set_shader_parameter("size", b)
		_mat[id] = m
	var got: ShaderMaterial = _mat[id]      # (another thread may be adding one as soon as the lock is off)
	_lock.unlock()
	return got


## A hedge along a line of points on the ground. Pieces are stretched to fit each side of the line and follow its slope;
## a round post closes every corner and both ends. closed: the line runs back to its start. For the whole map collect the
## hedges of a tile and call hedges() once.
static func hedge(line: PackedVector3Array, high := 1.5, deep := 0.75, wild := false, closed := false) -> Node3D:
	return hedges([{"line": line, "high": high, "deep": deep, "wild": wild, "closed": closed}])


## All hedges of a tile as one node. Each entry: line, and if wanted high, deep, wild, closed.
static func hedges(list: Array) -> Node3D:
	warm()
	var bed := PlantBed.new()
	bed.name = "Hedges"
	bed.stamp = stamp
	if list.is_empty(): return bed
	var mid: Vector3 = list[0].line[0]
	bed.position = mid
	var parts := {}          # mesh name without its ring -> cell -> [rows, lowest, highest corner]
	var blocks := {}         # the same in blocks of 256 m for the far ring
	for h: Dictionary in list:
		var line: PackedVector3Array = h.line
		var high: float = h.get("high", 1.5)
		var deep: float = h.get("deep", 0.75)
		var wild: bool = h.get("wild", false)
		var file := "hedge_wild/" if wild else "hedge_clipped/"
		var long := 3.0 if wild else 2.0
		var one := shade(fposmod(line[0].x * 0.37 + line[0].z * 0.71, 1.0))       # a hedge has one colour along its length
		var n := line.size()
		for i in n:
			var a := line[i]
			if i < n - 1 or h.get("closed", false):
				var b := line[(i + 1) % n]
				var ln := Vector2(b.x - a.x, b.z - a.z).length()
				var m := maxi(1, roundi(ln / long))
				var side := Vector3(-(b.z - a.z), 0.0, b.x - a.x) / maxf(ln, 0.001) * deep
				for j in m:
					var p := a.lerp(b, (j + 0.5) / m)
					var ch := fposmod(sin(p.x * 12.9898 + p.z * 78.233) * 43758.5453, 1.0)
					var way := 1.0 if ch < 0.5 else -1.0       # turned round for variety; both ends are alike
					var t := Transform3D(Basis((b - a) / (2.0 * m) * way, Vector3(0, high, 0), side * way), p - mid)
					_put(parts, file + ("run_b" if wild and fposmod(ch * 8.0, 1.0) < 0.5 else "run_a"), t, one, 32.0, high)
					_put(blocks, file + "run_a", t, one, 256.0, high)
			_put(parts, file + "post", Transform3D(Basis.from_scale(Vector3(deep, high, deep)), a - mid), one, 32.0, high)
	var more := {"bend_height": 30.0, "wind": 0.6, "edge": 0.35}
	for id: String in parts:
		var nm := id.replace("/", "_")
		bed.add_set(nm + "_near", parts[id], 32.0, 0, _mesh[id + "_near"], more, false)
		bed.add_set(nm + "_mid", parts[id], 32.0, 1, _mesh[id + "_mid"], more, false)
		bed.add_set(nm + "_shade", parts[id], 32.0, 2, _mesh[id + "_far"], {"solid": true}, true)
	for id: String in blocks:
		for c: Vector2i in blocks[id]:
			var b: Array = blocks[id][c]
			var node := _node(b[0], b[0].size() / 16, _mesh[id + "_far"], Vector3.ZERO, Vector3.ONE)
			node.multimesh.custom_aabb = AABB(b[1], b[2] - b[1]).grow(3.0)
			node.name = "Far_%s_%d_%d" % [id.replace("/", "_"), c.x, c.y]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bed.add_far(node, 0.5 * Vector2(b[2].x - b[1].x, b[2].z - b[1].z).length(), more)
	return bed


## Grass tufts, or with verge the taller wayside plants, at the given places.
static func grass(at: PackedVector3Array, verge := false, size := 1.0) -> Node3D:
	return grasses(PackedVector3Array() if verge else at, at if verge else PackedVector3Array(), size, size)


## All grass of a tile as one node: tufts and wayside plants.
static func grasses(tufts: PackedVector3Array, verges: PackedVector3Array, tuft_size := 1.0, verge_size := 1.0) -> Node3D:
	warm()
	var bed := PlantBed.new()
	bed.name = "Grass"
	bed.grass = true
	bed.stamp = stamp
	if tufts.is_empty() and verges.is_empty(): return bed
	var mid: Vector3 = tufts[0] if not tufts.is_empty() else verges[0]
	bed.position = mid
	for k in 2:
		var parts := {}
		var id: String = ["grass/tuft", "grass/verge"][k]
		var size: float = [tuft_size, verge_size][k]
		for p: Vector3 in [tufts, verges][k]:
			var ch := fposmod(sin(p.x * 12.9898 + p.z * 78.233) * 43758.5453, 1.0)
			var s := size * (0.75 + 0.55 * ch)
			_put(parts, id, Transform3D(Basis(Vector3.UP, ch * 40.0).scaled(Vector3(s, s, s)), p - mid), shade(fposmod(ch * 5.1, 1.0)), 8.0, 1.0)
		if parts.is_empty(): continue
		var more := {"bend_height": 1.6, "edge": 0.0, "under": 0.0, "grass": true}
		var last := more.duplicate()
		last.shrink = true             # only the last ring sinks away
		var nm := id.replace("/", "_")
		bed.add_set(nm + "_near", parts[id], 8.0, 0, _mesh[id + "_near"], more, false)
		bed.add_set(nm + "_mid", parts[id], 8.0, 1, _mesh[id + "_mid"], last, false)
	return bed


## One row more in the cell that holds it.
static func _put(parts: Dictionary, id: String, t: Transform3D, h: Vector3, size: float, tall: float) -> void:
	if not parts.has(id): parts[id] = {}
	var c := Vector2i(floori(t.origin.x / size), floori(t.origin.z / size))
	if not parts[id].has(c): parts[id][c] = [PackedFloat32Array(), t.origin, t.origin]
	var e: Array = parts[id][c]
	var b := t.basis
	var o := t.origin
	e[0].append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, h.x, h.y, 0.0, 0.0]))
	e[1] = (e[1] as Vector3).min(o)
	e[2] = (e[2] as Vector3).max(o + Vector3(0.0, tall, 0.0))
