extends SceneTree
## Makes data/terrain/simple.bin, the simple map that is always loaded (scripts/far_map.gd): the ground every 20 m with the woods
## as raised canopy, one picture of the whole area at 3.9 m a point (fields, water's edge, roads, roofs, trees), and for every tile the street lamps, its buildings as plain blocks and its bridges' decks.
## Run it before a release after changes to the map data, the ground, tile_builder.gd or the landmarks:
##   godot --headless --path . --script res://tools/far_map_bake.gd            (some minutes; --jobs=8 tiles at a time)
## Further: -- check   says if the file is older than the map data. Needs the editor program (it packs pictures).
const HouseKit = preload("res://scripts/house_kit.gd")
const WalkGraph = preload("res://scripts/walk_graph.gd")
const FarMap = preload("res://scripts/far_map.gd")
const PX := FarMap.PX              # points of the big picture along a tile
const N := 500                     # points of the land map along a tile, 2 m each
const STEP := FarMap.STEP
const CELL := 4.0                  # m: squares that hand-made buildings are turned into blocks in
const WOODS := {"forest": 8.0, "wood": 8.0, "scrub": 2.5, "orchard": 2.5}

class Big:
	var v := PackedVector3Array()
	var c := PackedColorArray()

var info := {}
var lock := Mutex.new()
var build_lock := Mutex.new()
var out := {}                      # key -> what the tile gives
var mask: Image
var meta: Dictionary
var left := 0
var t0 := 0
var wood_of := PackedFloat32Array()


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	t0 = Time.get_ticks_msec()
	Terrain.setup()
	var keys: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/index.json"))
	keys = keys.filter(func(k): return String(k).count("_") == 1)
	var args := OS.get_cmdline_user_args()
	if "check" in args:
		var d: Dictionary = FarMap.read()
		var ok: bool = not d.is_empty() and d.get("stamp", "") == stamp(keys)
		print("SIMPLE map ", "up to date" if ok else "OLD: run tools/far_map_bake.gd")
		quit(0 if ok else 1)
		return
	HouseKit.warm()
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/meta.json"))
	mask = (load("res://data/water_mask.png") as Texture2D).get_image()
	if mask.is_compressed(): mask.decompress()
	mask.convert(Image.FORMAT_L8)
	wood_of.append(0.0)
	for c: String in Terrain.info.classes: wood_of.append(WOODS.get(c, 0.0))
	var jobs := 8
	var only := []
	for a in args:
		if a.begins_with("--jobs="): jobs = int(a.substr(7))
		if a.begins_with("--only="): only = Array(a.substr(7).split(","))
	var i0 := 1000; var j0 := 1000; var i1 := -1000; var j1 := -1000
	for k: String in keys:
		var ij := k.split("_")
		i0 = mini(i0, int(ij[0])); i1 = maxi(i1, int(ij[0])); j0 = mini(j0, int(ij[1])); j1 = maxi(j1, int(ij[1]))
	info = {"i0": i0, "j0": j0, "ni": i1 - i0 + 1, "nj": j1 - j0 + 1}
	print("SIMPLE ", keys.size(), " tiles, ", info)
	var todo := keys.duplicate()
	if not only.is_empty(): todo = only
	left = todo.size()
	var on := 0
	var ids := []
	var at := 0
	while at < todo.size() or not ids.is_empty():
		while ids.size() < jobs and at < todo.size():
			ids.append(WorkerThreadPool.add_task(_tile.bind(String(todo[at])), true))
			at += 1
		for q in range(ids.size() - 1, -1, -1):
			if WorkerThreadPool.is_task_completed(ids[q]):
				WorkerThreadPool.wait_for_task_completion(ids[q])
				ids.remove_at(q)
				on += 1
				if on % 40 == 0: print("SIMPLE ", on, " of ", todo.size(), ", ", (Time.get_ticks_msec() - t0) / 1000, " s")
		await process_frame
	_heights()
	_pictures()
	_save(keys)
	quit()


## What the file was made from: the sizes and names of the map's files. (Not times: a copy has new ones.)
static func stamp(keys: Array) -> String:
	var s := "%d " % FarMap.VERSION
	for k: String in keys:
		for p: String in ["tiles/t_%s.json", "terrain/h_%s.bin", "terrain/l_%s.bin"]:
			var f := FileAccess.open("res://data/" + p % k, FileAccess.READ)
			s += "%d," % (f.get_length() if f != null else 0)
	return s.md5_text()


# ---------- one tile, on a worker ----------

func _tile(key: String) -> void:
	var ij := key.split("_")
	var i := int(ij[0])
	var j := int(ij[1])
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	if not data is Array: data = []
	FuelStations.before(data, key)
	# the same steps as main.gd _job(), as far as they change walls, roofs or the ground's layers
	var res := TileBuilder.build(data, key)
	LmSvHooFronts.tidy(key, res)
	LmSvBanks.walk_feats(key, data)
	res["walk"] = WalkGraph.new().build(res, LmRochA.walk_feats(data, key), key)
	LmRochD.apply(res, data, key)
	LmSvRochWest.apply(res, data, key)
	LmSvRochWest2.apply(res, data, key)
	LmSvBlueBoar.apply(res, key)
	FuelStations.apply(res, key)
	var got := {}
	var inst := PackedFloat32Array()
	var big := Big.new()
	_buildings(res, i, j, inst, big)
	_kit(res, i, j, inst)
	_decks(res, i, j, big)
	_models(key, i, j, res, inst)
	got.inst = _by_size(inst)
	got.trees = _single_trees(res, i, j)
	got.solid_v = big.v
	got.solid_c = big.c
	got.img = _paint(res, i, j)
	var heads := PackedVector3Array()
	for h in res.heads + LandmarkSets.lamp_heads(key): heads.append(((h[0] - Vector3(i * 1000.0, 0, j * 1000.0)) * 4.0).round() / 4.0)
	got.heads = heads
	lock.lock()
	out[key] = got
	lock.unlock()


static func _add(inst: PackedFloat32Array, c: Vector2, ax: Vector2, lx: float, lz: float, y: float, h: float, rise: float, hip: bool, wall: Color, roof: Color) -> void:
	# 20 numbers: three rows of the transform, the wall's colour, the roof's colour and its rise (MultiMesh.buffer)
	var q := func(v: float, s: float) -> float: return roundf(v * s) / s
	h = maxf(h, 1.0)
	inst.append_array(PackedFloat32Array([
		q.call(ax.x * lx, 16.0), 0.0, q.call(-ax.y * lz, 16.0), q.call(c.x, 8.0),
		0.0, q.call(h, 8.0), 0.0, q.call(y, 8.0),
		q.call(ax.y * lx, 16.0), 0.0, q.call(ax.x * lz, 16.0), q.call(c.y, 8.0),
		q.call(wall.r, 128.0), q.call(wall.g, 128.0), q.call(wall.b, 128.0), q.call(fposmod(c.x * 0.37 + c.y * 0.73, 1.0), 128.0),
		q.call(roof.r, 128.0), q.call(roof.g, 128.0), q.call(roof.b, 128.0), q.call(rise / h, 64.0) + (8.0 if hip else 0.0)]))


func _buildings(res: Dictionary, i: int, j: int, inst: PackedFloat32Array, big: Big) -> void:
	var o := Vector2(i, j) * 1000.0
	var wv: PackedVector3Array = res.walls[0]
	var wc: PackedColorArray = res.walls[2]
	var rv: PackedVector3Array = res.roofs[0]
	var rn: PackedVector3Array = res.roofs[1]
	var rc: PackedColorArray = res.roofs[2]
	var sp: PackedInt32Array = res.bspans
	for s in range(0, sp.size(), 5):
		if sp[s + 2] - sp[s + 1] < 6 or sp[s + 4] - sp[s + 3] < 3: continue
		var ax := Vector2.RIGHT
		var best := 0.0
		var base := INF
		for k in range(sp[s + 1], sp[s + 2], 3):
			base = minf(base, wv[k].y)
			var d := Vector2(wv[k + 1].x - wv[k].x, wv[k + 1].z - wv[k].z)
			if d.length_squared() > best:
				best = d.length_squared()
				ax = d
		ax = ax.normalized()
		var eaves := INF
		var top := -INF
		var area := 0.0
		var hip := false
		for k in range(sp[s + 3], sp[s + 4], 3):
			for e in 3:
				eaves = minf(eaves, rv[k + e].y)
				top = maxf(top, rv[k + e].y)
			area += absf((rv[k + 1].x - rv[k].x) * (rv[k + 2].z - rv[k].z) - (rv[k + 1].z - rv[k].z) * (rv[k + 2].x - rv[k].x)) * 0.5
			if absf(Vector2(rn[k].x, rn[k].z).dot(ax)) > 0.25: hip = true
		if area < 18.0: continue                    # a shed
		var c0 := wc[sp[s + 1]]
		var r0 := rc[sp[s + 3]]
		_block(wv.slice(sp[s + 1], sp[s + 2]), o, ax, area, base, eaves, top, hip, c0, r0, inst, big, rv.slice(sp[s + 3], sp[s + 4]))


## A building as a block along its longest wall; a big one of another shape as it is.
func _block(pts: PackedVector3Array, o: Vector2, ax: Vector2, area: float, base: float, eaves: float, top: float, hip: bool, c0: Color, r0: Color, inst: PackedFloat32Array, big: Big, roof: PackedVector3Array) -> void:
	var ay := Vector2(-ax.y, ax.x)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in pts:
		var q := Vector2(p.x - o.x, p.z - o.y)
		var uv := Vector2(q.dot(ax), q.dot(ay))
		lo = lo.min(uv)
		hi = hi.max(uv)
	var size := hi - lo
	var fill := clampf(area / maxf(size.x * size.y, 1.0), 0.1, 1.0)
	if fill < 0.75 and area > 180.0 and pts.size() < 400:
		for a: Array in [[pts, c0, 0.0], [roof, r0, 1.0]]:
			var col: Color = a[1]
			col.a = a[2]
			for p: Vector3 in a[0]:
				big.v.append(Vector3(p.x - o.x, p.y, p.z - o.y))
				big.c.append(col)
		return
	var k := sqrt(fill) if fill < 0.92 else 1.0
	var mid := (lo + hi) * 0.5
	var c := ax * mid.x + ay * mid.y
	if size.y > size.x and top - eaves > 0.5 and hip:
		ax = ay
		size = Vector2(size.y, size.x)
	_add(inst, c, ax, size.x * k, size.y * k, base, eaves - base, top - eaves, hip, c0, r0)


func _kit(res: Dictionary, i: int, j: int, inst: PackedFloat32Array) -> void:
	var hk: Dictionary = res.houses
	var list: Array = hk.get("inst", [])
	var col: PackedVector3Array = hk.get("col", PackedVector3Array())
	if list.is_empty() or col.size() % list.size() != 0: return
	var n := col.size() / list.size()
	var o := Vector2(i, j) * 1000.0
	for k in list.size():
		var b: Basis = (list[k][1] as Transform3D).basis
		var ax := Vector2(b.x.x, b.x.z).normalized()
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for p in col.slice(k * n, k * n + n):
			var q := Vector2(p.x - o.x, p.z - o.y)
			var v := Vector3(q.dot(ax), p.y, q.dot(Vector2(-ax.y, ax.x)))
			lo = lo.min(v)
			hi = hi.max(v)
		var m := (lo + hi) * 0.5
		var h := hi.y - lo.y
		_add(inst, ax * m.x + Vector2(-ax.y, ax.x) * m.z, ax, hi.x - lo.x, hi.z - lo.z, lo.y, h * 0.7, h * 0.3, false, TileBuilder.lin("#8d4f3a"), TileBuilder.lin("#4f423e"))


## Trees outside the woods, every second one: three rows of a transform each (MultiMesh.buffer).
func _single_trees(res: Dictionary, i: int, j: int) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	var tr: PackedFloat32Array = res.trees
	var l := Terrain.land(i, j)
	for k in range(0, tr.size() - 4, 5):
		var x := tr[k] - i * 1000.0
		var z := tr[k + 1] - j * 1000.0
		if _hash(floorf(tr[k]), floorf(tr[k + 1])) > 0.55 or x < 0.0 or z < 0.0 or x >= 1000.0 or z >= 1000.0: continue
		if l.size() == N * N and wood_of[l[int(z / 2.0) * N + int(x / 2.0)]] > 0.0: continue
		var h := roundf(tr[k + 4] * 4.0) / 4.0
		var w := roundf(h * 0.75 * 4.0) / 4.0
		b.append_array(PackedFloat32Array([w, 0.0, 0.0, roundf(x * 4.0) / 4.0, 0.0, h, 0.0, roundf(tr[k + 3] * 4.0) / 4.0, 0.0, 0.0, w, roundf(z * 4.0) / 4.0]))
	return b


## Roads, rails and their bridges where they stand clear of the ground, as they are.
func _decks(res: Dictionary, i: int, j: int, big: Big) -> void:
	var o := Vector3(i * 1000.0, 0, j * 1000.0)
	for a: Array in [[res.layers[2], 1.6, 1.0], [res.layers[5], 1.6, 1.0], [res.layers[6], 1.6, 1.0], [res.conc, 3.0, 0.0]]:
		var v: PackedVector3Array = a[0][0]
		var c: PackedColorArray = a[0][a[0].size() - 1]
		for k in range(0, v.size() - 2, 3):
			var m := (v[k] + v[k + 1] + v[k + 2]) / 3.0
			if (v[k + 1] - v[k]).cross(v[k + 2] - v[k]).length() < (0.8 if a[2] > 0.5 else 7.0): continue
			var g := Terrain.height(m.x, m.z)
			if m.y - g < a[1]: continue
			for e in 3:
				big.v.append(v[k + e] - o)
				var col := c[k + e]
				col.a = a[2]
				big.c.append(col)


# ---------- hand-made buildings ----------

static var tex_mean := {}

static func _mat_colour(m: Material) -> Color:
	if m is StandardMaterial3D:
		var c: Color = (m as StandardMaterial3D).albedo_color
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and c.a < 0.6: return Color(0, 0, 0, 0)
		var t: Texture2D = m.albedo_texture
		if t != null:
			var id := t.resource_path.get_base_dir().get_file()
			c = c * Color(Landmarks.TEX_MEAN.get(id, "#8a847a"))
		return c.srgb_to_linear()
	return Color("#857c70").srgb_to_linear()


func _models(key: String, i: int, j: int, res: Dictionary, inst: PackedFloat32Array) -> void:
	var made: Array = []
	build_lock.lock()
	for x in LmBridges.build(key, LmBridges.prepare(key)): made.append(x)
	var makers := LandmarkSets.factories(key)
	if key == "-2_0": makers.append(Landmarks.eastgate)
	if key == "2_0": makers.append(Landmarks.priestfield)
	for lm in res.landmarks:
		makers.append(Landmarks.make.bind(lm[0], lm[1], lm[2], lm[3] if lm.size() > 3 else 0.0, lm[4] if lm.size() > 4 else 0.0))
	for mk in makers:
		var x = (mk as Callable).call() if mk is Callable else mk
		if x is Array: made.append_array(x)
		else: made.append(x)
	# each square: height step -> [area facing up, colour sum]
	var cells := {}
	for top in made:
		if not top is Node: continue
		var stack := [[top, Transform3D.IDENTITY]]
		while not stack.is_empty():
			var e: Array = stack.pop_back()
			var xf: Transform3D = e[1]
			if e[0] is Node3D: xf = xf * (e[0] as Node3D).transform
			for ch in (e[0] as Node).get_children(): stack.append([ch, xf])
			if e[0] is MeshInstance3D and (e[0] as MeshInstance3D).mesh != null: _mesh_cells(e[0], xf, i, j, cells)
	for top in made:
		if top is Node: (top as Node).free()
	build_lock.unlock()
	var cols := {}          # Vector2i -> [bottom, top, colour]
	for c: Vector2i in cells:
		var steps: Dictionary = cells[c]
		var ks: Array = steps.keys()
		ks.sort()
		var at := Vector2(c) * CELL + Vector2(CELL, CELL) * 0.5
		var g := Terrain.height(i * 1000.0 + at.x, j * 1000.0 + at.y)
		var got := 0.0
		var hi := -INF
		var col := Color(0, 0, 0)
		for q in range(ks.size() - 1, -1, -1):
			got += steps[ks[q]][0]
			col += steps[ks[q]][1]
			hi = ks[q] * 1.5
			if got >= 5.0: break
		if got < 5.0 or hi - g < 2.5: continue
		var low: float = ks[0] * 1.5
		cols[c] = [low - 1.5 if low > g + 4.5 else floorf(g / 1.5) * 1.5 - 1.5, hi, col / got]
	# squares of one height together
	var order: Array = cols.keys()
	order.sort()
	for c: Vector2i in order:
		if not cols.has(c): continue
		var a: Array = cols[c]
		var w := 1
		var same := func(q: Vector2i) -> bool: return cols.has(q) and absf(cols[q][0] - a[0]) < 3.1 and absf(cols[q][1] - a[1]) < 2.0
		while w < 24 and same.call(c + Vector2i(0, w)): w += 1
		var d := 1
		var ok := true
		while ok and d < 24:
			for q in w:
				if not same.call(c + Vector2i(d, q)): ok = false
			if ok: d += 1
		var colr := Color(0, 0, 0)
		var up := 0.0
		for x in d:
			for y in w:
				colr += cols[c + Vector2i(x, y)][2]
				up += cols[c + Vector2i(x, y)][1]
				cols.erase(c + Vector2i(x, y))
		colr /= float(d * w)
		a[1] = up / (d * w)
		if a[1] - a[0] < 17.0 and colr.s < 0.25:      # a house: its roof's picture is darker than the colour it is made with
			colr = colr.lerp(TileBuilder.lin(["#47484c", "#564b46", "#5e4438"][absi(c.x * 5 + c.y * 11) % 3]), 0.85)
		_add(inst, (Vector2(c) + Vector2(d, w) * 0.5) * CELL, Vector2.RIGHT, d * CELL, w * CELL, a[0], a[1] - a[0], 0.0, false,
			colr if a[1] - a[0] > 17.0 else colr.lerp(TileBuilder.lin(["#9a6a52", "#c9bba4", "#8a5644"][absi(c.x * 7 + c.y * 3) % 3]), 0.6), colr)


func _mesh_cells(mi: MeshInstance3D, xf: Transform3D, i: int, j: int, cells: Dictionary) -> void:
	if mi.visibility_range_end > 0.0 and mi.visibility_range_end < 400.0: return
	var box := xf * mi.mesh.get_aabb()
	if box.size.length() < 6.0 or box.size.x > 1500.0 or box.size.z > 1500.0: return
	var o := Vector2(i, j) * 1000.0
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null: continue
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var vc: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var m: Material = mi.material_override
		if m == null: m = mi.get_active_material(s)
		var mc := _mat_colour(m)
		if mc.a <= 0.0: continue
		var by_vertex := not vc.is_empty() and (not m is StandardMaterial3D or (m as StandardMaterial3D).vertex_color_use_as_albedo)
		var n := ix.size() if not ix.is_empty() else v.size()
		for k in range(0, n - 2, 3):
			var i0 := ix[k] if not ix.is_empty() else k
			var a := xf * v[i0]
			var b := xf * v[ix[k + 1] if not ix.is_empty() else k + 1]
			var c := xf * v[ix[k + 2] if not ix.is_empty() else k + 2]
			var ar := absf((b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x)) * 0.5
			if ar < 0.02: continue
			var col := vc[i0] if by_vertex else mc
			if minf(col.r, minf(col.g, col.b)) > 0.75: col = Color("#6f655c").srgb_to_linear()      # (white: the picture on it has the colour)
			var lo := a.min(b).min(c)
			var hi := a.max(b).max(c)
			if hi.x - lo.x <= CELL * 1.5 and hi.z - lo.z <= CELL * 1.5:
				var g := (a + b + c) / 3.0
				_cell(cells, Vector2i(floori((g.x - o.x) / CELL), floori((g.z - o.y) / CELL)), g.y, ar, col)
				continue
			var pa := Vector2(a.x, a.z); var pb := Vector2(b.x, b.z); var pc := Vector2(c.x, c.z)
			var den := (pb - pa).cross(pc - pa)
			for cx in range(floori((lo.x - o.x) / CELL), floori((hi.x - o.x) / CELL) + 1):
				for cz in range(floori((lo.z - o.y) / CELL), floori((hi.z - o.y) / CELL) + 1):
					var q := o + Vector2(cx + 0.5, cz + 0.5) * CELL
					var u := (q - pa).cross(pc - pa) / den
					var w := (pb - pa).cross(q - pa) / den
					if u < 0.0 or w < 0.0 or u + w > 1.0: continue
					_cell(cells, Vector2i(cx, cz), a.y + (b.y - a.y) * u + (c.y - a.y) * w, CELL * CELL, col)


static func _cell(cells: Dictionary, c: Vector2i, y: float, area: float, col: Color) -> void:
	if not cells.has(c): cells[c] = {}
	var s := roundi(y / 1.5)
	var e: Array = cells[c].get(s, [0.0, Color(0, 0, 0)])
	e[0] += area
	e[1] += col * area
	cells[c][s] = e


## The biggest first: far off only the front of the list is drawn.
static func _by_size(inst: PackedFloat32Array) -> PackedFloat32Array:
	var order := []
	for k in range(0, inst.size(), 20):
		var lx := Vector2(inst[k], inst[k + 8]).length()
		var lz := Vector2(inst[k + 2], inst[k + 10]).length()
		order.append([lx * lz * inst[k + 5], k])
	order.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	var o := PackedFloat32Array()
	for e in order: o.append_array(inst.slice(e[1], e[1] + 20))
	return o


# ---------- the picture ----------

static func _hash(x: float, y: float) -> float:
	var a := Vector3(x, y, x) * 0.1031
	a -= a.floor()
	a += Vector3.ONE * a.dot(Vector3(a.y, a.z, a.x) + Vector3.ONE * 33.33)
	return fposmod((a.x + a.y) * a.z, 1.0)


static func _noise(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	var u := f * f * (Vector2(3, 3) - 2.0 * f)
	return lerpf(lerpf(_hash(i.x, i.y), _hash(i.x + 1, i.y), u.x), lerpf(_hash(i.x, i.y + 1), _hash(i.x + 1, i.y + 1), u.x), u.y)


static func _fbm(p: Vector2) -> float:
	var v := 0.0
	var a := 0.5
	for k in 4:
		v += a * _noise(p)
		p = p * 2.03 + Vector2(17.1, 9.2)
		a *= 0.5
	return v


## The colours the ground has with shaders/terrain_body.gdshaderinc, without its fine noise, and everything that lies on it.
func _paint(res: Dictionary, i: int, j: int) -> Image:
	var px := PackedColorArray()
	px.resize(N * N)
	var h := Terrain.tile(i, j)
	var land: Image = res.ground.get("land") if not res.ground.is_empty() else null
	var lp := land.get_data() if land != null else PackedByteArray()
	var grass := Color(0.36, 0.47, 0.25).srgb_to_linear()
	var dry := Color(0.52, 0.55, 0.33).srgb_to_linear()
	var mud := Color(0.40, 0.36, 0.29).srgb_to_linear()
	var soil := Color(0.45, 0.38, 0.28).srgb_to_linear()
	var chalk := Color(0.78, 0.76, 0.68).srgb_to_linear()
	var wl := Terrain.water_level
	var cache := {}
	# by squares of 10 m for what changes slowly
	for b in 100:
		for a in 100:
			var x := i * 1000.0 + a * 10.0 + 5.0
			var z := j * 1000.0 + b * 10.0 + 5.0
			var n := _fbm(Vector2(x, z) * 0.02)
			var under := grass.lerp(dry, smoothstep(0.35, 0.75, n))
			var y := 0.0
			var steep := 0.0
			if not h.is_empty():
				var k := (b * 2 + 1) * Terrain.n + a * 2 + 1
				y = h[k]
				steep = 1.0 - Vector3((h[k - 1] - h[k + 1]) / 10.0, 1.0, (h[k - Terrain.n] - h[k + Terrain.n]) / 10.0).normalized().y
			var wet := maxf(smoothstep(0.0, 0.3, _mask(x, z)), 1.0 if y <= wl else 0.0) * (1.0 - smoothstep(wl + 0.4, wl + 1.6, y))
			var s1 := smoothstep(0.12, 0.3, steep)
			var s2 := smoothstep(0.45, 0.65, steep) * smoothstep(8.0, 20.0, y)
			for v in 5:
				for u in 5:
					var q := (b * 5 + v) * N + a * 5 + u
					var c := under
					if not lp.is_empty() and lp[q * 4 + 3] > 0:
						var id := lp[q * 4] << 16 | lp[q * 4 + 1] << 8 | lp[q * 4 + 2]
						if not cache.has(id): cache[id] = Color8(lp[q * 4], lp[q * 4 + 1], lp[q * 4 + 2]).srgb_to_linear()
						c = c.lerp(cache[id], 0.92)
					if s1 > 0.0: c = c.lerp(soil, s1).lerp(chalk, s2)
					if wet > 0.0: c = c.lerp(mud, wet)
					var gr := smoothstep(0.0, 0.038, c.g - c.r)
					px[q] = c.lerp(Color(c.r * 0.78, c.g * 0.67, c.b * 0.77), gr)
	# what lies on it, in the order of its height; 7: the road markings are too fine
	for l in [0, 2, 4, 3, 5, 6]:
		if (res.layers[l][0] as PackedVector3Array).is_empty(): continue
		_tris(px, res.layers[l][0], res.layers[l][1], i, j, 1.0)
	_tris(px, res.conc[0], res.conc[2], i, j, 1.0)
	var tr: PackedFloat32Array = res.trees
	var leaf := TileBuilder.lin("#3c5228")
	for k in range(0, tr.size() - 4, 5):
		var x := (tr[k] - i * 1000.0) * 0.5
		var z := (tr[k + 1] - j * 1000.0) * 0.5
		var r := clampf(tr[k + 4] * 0.17, 0.7, 2.2)
		for b in range(maxi(floori(z - r), 0), mini(ceili(z + r), N)):
			for a in range(maxi(floori(x - r), 0), mini(ceili(x + r), N)):
				if Vector2(a + 0.5 - x, b + 0.5 - z).length() < r: px[b * N + a] = px[b * N + a].lerp(leaf, 0.75)
	_tris(px, res.roofs[0], res.roofs[2], i, j, 0.9)
	var by := PackedByteArray()
	by.resize(N * N * 3)
	for k in N * N:
		var c := px[k].linear_to_srgb()
		by[k * 3] = clampi(roundi(c.r * 255.0), 0, 255)
		by[k * 3 + 1] = clampi(roundi(c.g * 255.0), 0, 255)
		by[k * 3 + 2] = clampi(roundi(c.b * 255.0), 0, 255)
	var im := Image.create_from_data(N, N, false, Image.FORMAT_RGB8, by)
	im.resize(PX, PX, Image.INTERPOLATE_TRILINEAR)
	return im


func _mask(x: float, z: float) -> float:
	var u := int((x - meta.x0) / meta.w * mask.get_width())
	var v := int((z - meta.z0) / meta.h * mask.get_height())
	return mask.get_pixel(clampi(u, 0, mask.get_width() - 1), clampi(v, 0, mask.get_height() - 1)).r


static func _tris(px: PackedColorArray, v: PackedVector3Array, c: PackedColorArray, i: int, j: int, k: float) -> void:
	var ox := i * 1000.0
	var oz := j * 1000.0
	for t in range(0, v.size() - 2, 3):
		var ax := (v[t].x - ox) * 0.5; var ay := (v[t].z - oz) * 0.5
		var bx := (v[t + 1].x - ox) * 0.5; var by := (v[t + 1].z - oz) * 0.5
		var cx := (v[t + 2].x - ox) * 0.5; var cy := (v[t + 2].z - oz) * 0.5
		var den := (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
		if absf(den) < 1e-5: continue
		var x0 := maxi(ceili(minf(ax, minf(bx, cx)) - 0.5), 0)
		var x1 := mini(floori(maxf(ax, maxf(bx, cx)) - 0.5), N - 1)
		var y0 := maxi(ceili(minf(ay, minf(by, cy)) - 0.5), 0)
		var y1 := mini(floori(maxf(ay, maxf(by, cy)) - 0.5), N - 1)
		if x0 > x1 or y0 > y1: continue
		var col := c[t] * k
		col.a = 1.0
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var qx := x + 0.5 - ax
				var qy := y + 0.5 - ay
				var u := (qx * (cy - ay) - qy * (cx - ax)) / den
				var w := ((bx - ax) * qy - (by - ay) * qx) / den
				if u >= 0.0 and w >= 0.0 and u + w <= 1.0: px[y * N + x] = col


# ---------- the whole ----------

func _heights() -> void:
	var w := int(info.ni) * STEP + 1
	var hh := int(info.nj) * STEP + 1
	var m := 1000.0 / STEP
	var c: Dictionary = Terrain.info.coarse
	var raw := FileAccess.get_file_as_bytes("res://data/terrain/coarse.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var lands := {}
	var f := PackedFloat32Array()
	f.resize(w * hh)
	var wood := PackedByteArray()
	wood.resize(w * hh)
	var wl := Terrain.water_level
	for b in hh:
		for a in w:
			var x: float = info.i0 * 1000.0 + a * m
			var z: float = info.j0 * 1000.0 + b * m
			var i := mini(floori(x / 1000.0), int(info.i0 + info.ni) - 1)
			var j := mini(floori(z / 1000.0), int(info.j0 + info.nj) - 1)
			var t := Terrain.tile(i, j)
			var y := 0.0
			if t.is_empty():
				for d: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:      # on the line between two tiles
					if t.is_empty() and ((d.x < 0 and a % STEP == 0) or d.x == 0) and ((d.y < 0 and b % STEP == 0) or d.y == 0):
						var t2 := Terrain.tile(i + d.x, j + d.y)
						if not t2.is_empty():
							t = t2; i += d.x; j += d.y
			if not t.is_empty():
				y = t[clampi(roundi((z - j * 1000.0) / 5.0), 0, 200) * 201 + clampi(roundi((x - i * 1000.0) / 5.0), 0, 200)]
			else:
				var ca := clampi(roundi((x - c.x0) / c.res), 0, int(c.w) - 1)
				var cb := clampi(roundi((z - c.z0) / c.res), 0, int(c.h) - 1)
				y = raw.decode_s16((cb * int(c.w) + ca) * 2) * 0.1
			var k := Vector2i(i, j)
			if not lands.has(k): lands[k] = Terrain.land(i, j)
			var l: PackedByteArray = lands[k]
			if l.size() == N * N:
				var sum := 0.0
				var full := 0
				for v in range(-2, 3):
					for u in range(-2, 3):
						var q := clampi(int((z - j * 1000.0) / 2.0) + v * 2, 0, N - 1) * N + clampi(int((x - i * 1000.0) / 2.0) + u * 2, 0, N - 1)
						var e := wood_of[l[q]]
						sum += e
						if e > 0.0: full += 1
				if full >= 15:
					y += sum / 25.0 * (0.8 + 0.4 * _hash(a, b))
					wood[b * w + a] = 255
			if _mask(x, z) > 0.45: y = minf(y, wl - 1.5)
			f[b * w + a] = roundf(y * 8.0) / 8.0
	info.h = f.to_byte_array()
	info.hw = w
	info.hh = hh


func _pictures() -> void:
	var im := Image.create_empty(int(info.ni) * PX, int(info.nj) * PX, false, Image.FORMAT_RGB8)
	im.fill(Color("#5e6b3c"))
	for key: String in out:
		var ij := key.split("_")
		var at := Vector2i(int(ij[0]) - int(info.i0), int(ij[1]) - int(info.j0))
		im.blit_rect(out[key].img, Rect2i(0, 0, PX, PX), at * PX)
	im.save_png("user://simple_map.png")
	im.generate_mipmaps()
	im.compress_from_channels(Image.COMPRESS_S3TC, Image.USED_CHANNELS_RGB)
	info.col = im.get_data()
	info.col_format = im.get_format()
	print("SIMPLE pictures ", im.get_size(), " format ", im.get_format(), " ", (info.col as PackedByteArray).size(), " bytes")


func _save(keys: Array) -> void:
	info.stamp = stamp(keys)
	info.version = FarMap.VERSION
	var t := {}
	var blocks := 0
	var tris := 0
	var trees := 0
	for key: String in out:
		var o: Dictionary = out[key]
		blocks += (o.inst as PackedFloat32Array).size() / 20
		tris += (o.solid_v as PackedVector3Array).size() / 3
		var c8 := PackedByteArray()
		for c: Color in o.solid_c: c8.append_array(PackedByteArray([clampi(int(c.r * 255.0), 0, 255), clampi(int(c.g * 255.0), 0, 255), clampi(int(c.b * 255.0), 0, 255), clampi(int(c.a * 255.0), 0, 255)]))
		trees += (o.trees as PackedFloat32Array).size() / 12
		t[key] = [o.inst, o.solid_v, c8, o.trees, o.heads]
	info.tiles = t
	FarMap.write(info)
	print("SIMPLE done: ", blocks, " blocks, ", tris, " triangles of big shapes and decks, ", trees, " trees, file ", FileAccess.get_file_as_bytes(FarMap.FILE).size() / 1024, " KB, ", (Time.get_ticks_msec() - t0) / 1000, " s")
