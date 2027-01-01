extends RefCounted
## The ground under Strood station: what the map build lays there and the station does not want is taken out of the finished
## tile, and the ground is opened for the subway under the railway (lm_strood_platform.gd builds what stands in the opening).
## Called by FuelStations.apply(), which runs after TileBuilder.build() and before the meshes are made. No map file changes.
const KEY := "-3_-1"
const C := Vector2(-2064.3, -697.85)             # the station's own axes, as in lm_strood_station.gd: u along the front, v out of it
const AX := Vector2(0.690, -0.724)
const PASS := [59.3, 62.7, -34.8, -1.25]         # u0, u1, v0, v1: passage, way out to Station Road, landing and stairs
const RAMP := [36.0, 59.5, -6.8, -4.25]          # the ramp down from the station
const YARD := [-16.1, 18.6, 0.05, 15.3]          # the forecourt: only what is drawn goes, the ground stays solid
const TOWERS := [-37.0, -17.0, -31.5, 0.0]      # the footbridge's lift towers

## The paving and tarmac laid over the ground: u0, u1, v0, v1, height above _top(), material. _forecourt() draws them.
const SHEETS := [[-16.3, 18.8, 0.0, 2.6, 0.12, "st_paving"], [-16.3, 18.8, 2.6, 15.5, 0.11, "st_tarmac"],
	[18.8, 35.8, -6.6, -3.4, 0.12, "st_paving"], [15.8, 18.8, -6.6, 0.0, 0.12, "st_paving"]]
const SLOPE := 1.5                               # so wide is the slope at their open edges, and up to twice that where the drop is great
## Open edges, going round with the outside on the right: from, to, outside, material.
const RIMS := [[Vector2(-15.8, 0), Vector2(-16.3, 0), Vector2(0, -1), "st_paving"], [Vector2(-16.3, 0), Vector2(-16.3, 2.6), Vector2(-1, 0), "st_paving"], [Vector2(-16.3, 2.6), Vector2(-16.3, 15.5), Vector2(-1, 0), "st_tarmac"],
	[Vector2(-16.3, 15.5), Vector2(18.8, 15.5), Vector2(0, 1), "st_tarmac"], [Vector2(18.8, 15.5), Vector2(18.8, 2.6), Vector2(1, 0), "st_tarmac"], [Vector2(18.8, 2.6), Vector2(18.8, -3.4), Vector2(1, 0), "st_paving"],
	[Vector2(18.8, -3.4), Vector2(35.8, -3.4), Vector2(0, 1), "st_paving"], [Vector2(35.8, -3.4), Vector2(35.8, -4.25), Vector2(1, 0), "st_paving"]]

static var _edges := {}                          # tile -> outlines of its mapped platforms, kept by before()


## Called by FuelStations.before() with the map's own data: which lines are platforms and not tracks.
static func before(data: Variant, key: String) -> void:
	if not key in [KEY, "-2_-1"] or not data is Array: return      # (the platforms reach into the next tile)
	var got := []
	for f: Dictionary in data:
		if f.t.get("railway", "") != "platform" or uv(Vector2(f.p[0], f.p[1]) * 0.1).length() > 200.0: continue
		var line := PackedVector2Array()
		for i in range(0, f.p.size() - 1, 2): line.append(Vector2(f.p[i], f.p[i + 1]) * 0.1)
		got.append(line)
	_edges[key] = got


static func at(u: float, v: float) -> Vector2:
	var a := AX.normalized()
	return C + a * u + Vector2(-a.y, a.x) * v


static func uv(q: Vector2) -> Vector2:
	var a := AX.normalized()
	return Vector2((q - C).dot(a), (q - C).dot(Vector2(-a.y, a.x)))


static func _ring(r: Array) -> Array:
	var out := []
	for e in [[r[0], r[2]], [r[1], r[2]], [r[1], r[3]], [r[0], r[3]]]:
		var p := at(e[0], e[1])
		out.append_array([p.x, p.y])
	return out


## Everything between the track beside platform 1 and the path behind it, as one outline.
static func _edge_ring() -> Array:
	var out := []
	for q in [[-26.0, -13.6], [-15.2, -13.6], [-4.9, -13.4], [8.7, -12.7], [22.4, -12.0], [36.6, -11.7], [50.9, -11.4], [58.0, -11.3], [64.7, -11.5], [75.0, -11.9], [84.0, -12.75], [92.0, -14.0], [92.0, -8.5], [74.0, -8.0], [60.0, -4.0], [16.4, -4.0], [16.4, -9.2], [-26.0, -9.2]]:
		var p := at(q[0], q[1])
		out.append_array([p.x, p.y])
	return out


static func _cut(rings: Array) -> FuelStations.Cut:
	return FuelStations.Cut.new({"rings": rings.map(func(r: Array) -> Array: return _ring(r)), "holes": []})


static func apply(res: Dictionary, key: String) -> void:
	if _edges.has(key):
		_no_rails(res, _edges[key])
		_edges.erase(key)
	if key != KEY or not res.has("ground"):
		return
	var open := _cut([PASS, RAMP])
	var yard := _cut([YARD])
	var L := TileBuilder
	_layers(res, open, [L.L_LAND, L.L_PAVE, L.L_FOOT, L.L_MINOR], INF)
	_layers(res, _cut([[36.0, 63.2, -9.6, -3.9], [56.4, 63.2, -4.0, -1.3], [58.6, 63.4, -41.0, -27.0]]), [L.L_FOOT], INF)      # the old path over the ramp
	# the map build draws the edges of a platform as railway lines: out where platform 1 now stands
	var plat := FuelStations.Cut.new({"rings": [_edge_ring()], "holes": []})
	_layers(res, plat, [L.L_RAIL, L.L_MARK], INF)
	_layers(res, _cut([[PASS[0], PASS[1], -12.2, PASS[3]], RAMP]), [L.L_RAIL, L.L_MARK], INF)
	var strips := _cut([[18.8, 35.8, -6.6, -3.4], [16.2, 18.8, -6.6, 0.0]])
	var paved := _cut([YARD, [18.8, 35.8, -6.6, -3.4], [16.2, 18.8, -6.6, 0.0]])
	_layers(res, strips, [L.L_LAND, L.L_PAVE, L.L_FOOT, L.L_MINOR, L.L_MARK], INF)
	_solid(res, paved, 7.6, -INF)
	_low(res, _cut([[PASS[0], PASS[1], -14.0, -11.0]]), [L.L_RAIL, L.L_MARK], 4.93)      # (the rest of it under the real track)
	_earth(res, _cut([[15.0, 82.0, -11.0, -2.0], [56.0, 66.5, -37.0, -28.0]]), 8.0)
	_layers(res, yard, [L.L_LAND, L.L_PAVE, L.L_FOOT, L.L_MINOR, L.L_MARK], INF)
	_earth(res, open, 8.0)
	_earth(res, yard, 12.0)
	# the paths inside the lift towers are mapped as ways that climb 6 m in 5 m: their banks and floors, not the bridge itself
	var tower := _cut([TOWERS])
	_earth(res, tower, INF)
	_layers(res, _cut([[-34.0, -21.5, -15.5, -4.0], [-34.0, -21.5, -29.0, -20.8]]), [L.L_FOOT], 11.6)
	_solid(res, tower, 11.6, 6.75)
	_solid(res, open, 8.0, -INF)
	for lod: String in ["near", "mid"]:
		if res.ground.has(lod):
			FuelStations._less_mesh(open, res.ground[lod])
			FuelStations._less_mesh(yard, res.ground[lod])
	if res.ground.has("faces"):
		var got := FuelStations._less(open, res.ground.faces, PackedColorArray())
		if not got.is_empty(): res.ground.faces = got[0]
	_lay(key, res)
	# solid with the tile, not with the station's model: a scene may put its people here before that is up
	var col: PackedVector3Array = res.get("col", PackedVector3Array())
	for m: String in sheets(): col.append_array(sheets()[m])
	res.col = col
	_trees(res)
	_walkers(res, open)


static func _layers(res: Dictionary, cut: FuelStations.Cut, which: Array, below: float) -> void:
	for li: int in which:
		var l: Array = res.layers[li]
		var got := FuelStations._less(cut, l[0], l[1], below)
		if not got.is_empty():
			l[0] = got[0]
			l[1] = got[1]


## The map build lays rails along the outline of every mapped platform: 3.6 m of ballast and two steel lines 0.72 m from the
## middle. Those pieces are told from the real tracks beside them by lying exactly so along an outline.
static func _no_rails(res: Dictionary, lines: Array) -> void:
	if lines.is_empty(): return
	var box := Rect2(lines[0][0], Vector2.ZERO)
	for line: PackedVector2Array in lines:
		for p in line: box = box.expand(p)
	box = box.grow(2.0)
	for e in [[TileBuilder.L_RAIL, [1.8]], [TileBuilder.L_MARK, [0.67, 0.77]]]:
		var l: Array = res.layers[e[0]]
		var out := [PackedVector3Array(), PackedColorArray()]
		var from := 0
		for i in range(0, l[0].size() - 2, 3):
			if not box.has_point(Vector2(l[0][i].x, l[0][i].z)): continue
			var q := PackedVector2Array()
			for k in 3: q.append(Vector2(l[0][i + k].x, l[0][i + k].z))
			if not lines.any(func(line: PackedVector2Array) -> bool: return _along(line, q, e[1])): continue
			for n in 2: out[n].append_array(l[n].slice(from, i))
			from = i + 3
		if from == 0: continue
		for n in 2: l[n] = out[n] + l[n].slice(from)


## Is this triangle a piece of the band along the line: all corners beside one stretch, or round one bend?
static func _along(line: PackedVector2Array, q: PackedVector2Array, off: Array) -> bool:
	const E := 0.02
	for i in line.size():
		if absf(line[i].x - q[0].x) > 40.0 or absf(line[i].y - q[0].y) > 40.0: continue
		var bend := true
		for p in q:
			var r := p.distance_to(line[i])
			if r > E and not off.any(func(o: float) -> bool: return absf(r - o) < E): bend = false
		if bend: return true
		if i == line.size() - 1: break
		var d := line[i + 1] - line[i]
		var L := d.length()
		if L < 0.01: continue
		d /= L
		var beside := true
		for p in q:
			var t := (p - line[i]).dot(d); var s := absf((p - line[i]).cross(d))
			if t < -E or t > L + E or not off.any(func(o: float) -> bool: return absf(s - o) < E): beside = false
		if beside: return true
	return false


## Nobody walks on the footbridge: its lift towers are solid, and its mapped ways climb 6 m in 5 m inside them.
static func _no_bridge(wg: Object) -> void:
	var up := PackedByteArray()
	for p: Vector3 in wg.pos:
		var a := uv(Vector2(p.x, p.z))
		up.append(int(p.y > 7.5 and a.x > TOWERS[0] and a.x < TOWERS[1] and a.y > TOWERS[2] and a.y < TOWERS[3]))
	var start := PackedInt32Array()
	var keep := PackedInt32Array()
	for i in up.size():
		start.append(keep.size())
		if up[i]: wg.weight[i] = 0.0
		for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
			if not up[i] and not up[wg.adj[k]]: keep.append(k)
	start.append(keep.size())
	if keep.size() == wg.adj.size(): return
	wg.adj_start = start
	for what: String in ["adj", "adj_flag", "adj_prof", "adj_pn", "adj_k0", "adj_k1"]:
		var old: Variant = wg.get(what)
		var now: Variant = old.duplicate()
		now.resize(keep.size())
		for n in keep.size(): now[n] = old[keep[n]]
		wg.set(what, now)


## The same, but only what reaches down below a height.
static func _low(res: Dictionary, cut: FuelStations.Cut, which: Array, y: float) -> void:
	for li: int in which:
		var l: Array = res.layers[li]
		var low := [PackedVector3Array(), PackedColorArray()]
		var keep := [PackedVector3Array(), PackedColorArray()]
		var from := 0
		for i in range(0, l[0].size() - 2, 3):
			if minf(l[0][i].y, minf(l[0][i + 1].y, l[0][i + 2].y)) >= y or cut.far_from(Vector2(l[0][i].x, l[0][i].z), Vector2(l[0][i + 1].x, l[0][i + 1].z), Vector2(l[0][i + 2].x, l[0][i + 2].z)): continue
			for n in 2:
				keep[n].append_array(l[n].slice(from, i))
				low[n].append_array(l[n].slice(i, i + 3))
			from = i + 3
		if from == 0: continue
		var left := FuelStations._less(cut, low[0], low[1])
		for n in 2:
			keep[n].append_array(l[n].slice(from))
			keep[n].append_array(low[n] if left.is_empty() else left[n])
			l[n] = keep[n]


static func _earth(res: Dictionary, cut: FuelStations.Cut, below: float) -> void:
	var earth: Array = res.get("earth", [])
	if earth.size() != 3: return
	var tones := PackedColorArray()
	for n: Vector3 in earth[1]: tones.append(Color(n.x, n.y, n.z))
	var bits := FuelStations._less(cut, earth[0], tones, below)
	if bits.is_empty(): return
	var ns := PackedVector3Array()
	for c: Color in bits[1]: ns.append(Vector3(c.r, c.g, c.b))
	earth[2] = FuelStations._less(cut, earth[0], earth[2], below)[1]
	earth[0] = bits[0]
	earth[1] = ns


## Solid faces inside the outline whose middle lies between the two heights.
static func _solid(res: Dictionary, cut: FuelStations.Cut, below: float, above: float) -> void:
	var col: PackedVector3Array = res.get("col", PackedVector3Array())
	if above == -INF:
		var got := FuelStations._less(cut, col, PackedColorArray(), below)
		if not got.is_empty(): res.col = got[0]
		return
	var out := PackedVector3Array()
	var from := 0
	for i in range(0, col.size() - 2, 3):
		var m := (col[i] + col[i + 1] + col[i + 2]) / 3.0
		if m.y < below and maxf(col[i].y, maxf(col[i + 1].y, col[i + 2].y)) > above and cut.has(Vector2(m.x, m.z)):
			out.append_array(col.slice(from, i))
			from = i + 3
	if from > 0:
		out.append_array(col.slice(from))
		res.col = out


## No tree on platform 1, on the ramp or at the mouths of the subway.
static func _trees(res: Dictionary) -> void:
	var tr: PackedFloat32Array = res.trees
	var keep := PackedFloat32Array()
	for i in range(0, tr.size() - 4, 5):
		var q := uv(Vector2(tr[i], tr[i + 1]))
		if (q.x > -25.0 and q.x < 73.0 and q.y > -16.5 and q.y < -3.0) or (q.x > 56.5 and q.x < 65.5 and q.y > -38.0 and q.y < 1.5): continue
		keep.append_array(tr.slice(i, i + 5))
	res.trees = keep


## Walkers do not cross the opening; before the station they keep a step away from its wall, on the paving.
static func _walkers(res: Dictionary, open: FuelStations.Cut) -> void:
	var wg: Object = res.get("walk")
	if wg == null: return
	var gone: Array[Vector2] = []
	var walk := []
	for i in wg.pos.size():
		var p: Vector3 = wg.pos[i]
		var a := uv(Vector2(p.x, p.z))
		if a.x < -45.0 or a.x > 90.0 or a.y < -60.0 or a.y > 45.0: continue
		if a.x > -19.0 and a.x < 20.0 and a.y > -0.6 and a.y < 1.2:
			var q := at(a.x, 1.35)
			walk.append({"t": KEY, "a": [p.x, p.z], "to": [q.x, p.y, q.y]})
		for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
			var j: int = wg.adj[k]
			if j < i: continue
			var b := uv(Vector2(wg.pos[j].x, wg.pos[j].z))
			var n := maxi(1, ceili(a.distance_to(b) / 0.25))
			for s in n + 1:
				var c := a.lerp(b, float(s) / n)
				var w := at(c.x, c.y)
				var in_house: bool = c.x > -16.3 and c.x < 16.3 and c.y < -0.6 and c.y > -13.0
				if open.has(w) or in_house or (c.x > 16.0 and c.x < 66.0 and c.y < -7.0 and c.y > -12.0):
					walk.append({"t": KEY, "a": [p.x, p.z], "b": [wg.pos[j].x, wg.pos[j].z], "cut": true})
					break
	_no_bridge(wg)
	FuelStations._walkers(res, {"id": "strood_station", "walk": walk}, KEY, _cut([[-17.8, 20.3, 0.05, 17.0], [18.8, 37.3, -6.6, -1.9]]), _floor())


## The paving as walkers feel it, with the two low steps before the doors.
static func _floor() -> TriangleMesh:
	var f := PackedVector3Array()
	for m: String in sheets(): f.append_array(sheets()[m])
	for t in [[-3.4, 9.4, 0.0, 1.5, 6.84], [-3.4, 9.4, 1.5, 2.3, 6.70]]:
		var c := []
		for e in [[t[0], t[2]], [t[1], t[2]], [t[1], t[3]], [t[0], t[3]]]:
			var q := at(e[0], e[1])
			c.append(Vector3(q.x, t[4], q.y))
		f.append_array([c[0], c[1], c[2], c[0], c[2], c[3]])
	var m := TriangleMesh.new()
	m.create_from_faces(f)
	return m


# ------------------------------------------------------------------------- the paving as the ground everybody stands on

## The ground without the paving.
static func under(x: float, z: float) -> float:
	Terrain._mutex.lock()
	var d = Terrain._drawn.get(Vector2i(floori(x / Terrain.TILE), floori(z / Terrain.TILE)))
	Terrain._mutex.unlock()
	return d.bare(x, z) if d is Laid else Terrain.ground(x, z)


## The highest ground near by: no grass comes through.
static func top(x: float, z: float) -> float:
	var y := -INF
	for o in [Vector2.ZERO, Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0, 0.7), Vector2(0, -0.7)]: y = maxf(y, under(x + o.x, z + o.y))
	return y


## Material -> triangles of the sheets, the very ones _drape() draws, and of the slopes at their edges.
static func sheets() -> Dictionary:
	if _faces.is_empty(): _work_out()
	return _faces


static var _faces := {}


static func _work_out(solid: TriangleMesh = null) -> void:
	var out := {"st_paving": PackedVector3Array(), "st_tarmac": PackedVector3Array(), "slope st_paving": PackedVector3Array(), "slope st_tarmac": PackedVector3Array()}
	for t in SHEETS:
		var nu := ceili((t[1] - t[0]) / 1.5); var nv := ceili((t[3] - t[2]) / 1.5)
		var p := func(i: int, j: int) -> Vector3:
			var q := at(lerpf(t[0], t[1], float(i) / nu), lerpf(t[2], t[3], float(j) / nv))
			return Vector3(q.x, top(q.x, q.y) + t[4], q.y)
		for i in nu:
			for j in nv:
				var a: Vector3 = p.call(i, j); var c: Vector3 = p.call(i + 1, j + 1)
				out[t[5]].append_array([a, p.call(i + 1, j), c, a, c, p.call(i, j + 1)])
	var flat := TriangleMesh.new()
	var all: PackedVector3Array = out.st_paving + out.st_tarmac
	flat.create_from_faces(all)
	var edge := func(q: Vector2, n: Vector2) -> Vector3:       # just inside the edge, moved on to it
		var w := at(q.x - n.x * 0.01, q.y - n.y * 0.01); var o := at(q.x, q.y)
		var h: Dictionary = flat.intersect_ray(Vector3(w.x, 30.0, w.y), Vector3.DOWN)
		return Vector3(o.x, h.position.y if not h.is_empty() else top(o.x, o.y) + 0.11, o.y)
	var foot := func(q: Vector2, n: Vector2) -> Vector3:
		var y: float = edge.call(q, n).y; var w := SLOPE; var o := Vector2.ZERO; var h := 0.0
		for again in 2:
			o = at(q.x + n.x * w, q.y + n.y * w)
			h = under(o.x, o.y)
			var hit: Dictionary = solid.intersect_ray(Vector3(o.x, h + 0.5, o.y), Vector3.DOWN) if solid != null else {}
			if not hit.is_empty() and hit.position.y > h - 0.6: h = hit.position.y
			if again == 0: w = clampf((y - h) / 0.14, SLOPE, SLOPE * 2.0)
		return Vector3(o.x, h - 0.02, o.y)
	for r in range(RIMS.size()):
		var e: Array = RIMS[r]
		var to: PackedVector3Array = out["slope " + e[3]]
		var n := ceili(e[0].distance_to(e[1]) / 0.75)
		for i in n:
			var a: Vector2 = e[0].lerp(e[1], float(i) / n); var b: Vector2 = e[0].lerp(e[1], float(i + 1) / n)
			var pa: Vector3 = edge.call(a + (b - a) * 0.01, e[2]); var pb: Vector3 = edge.call(b - (b - a) * 0.01, e[2])
			_up(to, [pa, pb, foot.call(b, e[2]), foot.call(a, e[2])])
		# round an outer corner
		var after: Array = RIMS[r + 1] if r + 1 < RIMS.size() else e
		if after[0] == e[1] and e[2] != after[2] and (e[1] - e[0]).dot(after[2]) > 0.0:
			var c: Vector3 = edge.call(e[1] + (e[0] - e[1]).normalized() * 0.02, e[2])
			for i in 4:
				_up(to, [c, c, foot.call(e[1], e[2].slerp(after[2], (i + 1) / 4.0)), foot.call(e[1], e[2].slerp(after[2], i / 4.0))])
		out["slope " + e[3]] = to
	_faces = out


## A piece with its face up, as the sheets have it.
static func _up(to: PackedVector3Array, q: Array) -> void:
	for t in [[0, 1, 2], [0, 2, 3]]:
		var a: Vector3 = q[t[0]]; var b: Vector3 = q[t[1]]; var c: Vector3 = q[t[2]]
		var y := (b - a).cross(c - a).y
		if absf(y) < 1e-6: continue
		to.append_array([a, b, c] if y < 0.0 else [a, c, b])


## Terrain.ground() gives the paving where it lies, so that whatever is put down by it stands on what is drawn.
static func _lay(key: String, res: Dictionary) -> void:
	var ij := key.split("_")
	var tile := Vector2i(int(ij[0]), int(ij[1]))
	Terrain._mutex.lock()
	var d = Terrain._drawn.get(tile)
	Terrain._mutex.unlock()
	if d == null: return
	# what is solid round about: at the road and its pavement it lies up to 0.2 m under what Terrain.ground() says
	var near := PackedVector3Array(); var mid := at(10.0, 5.0)
	var x0 := mid.x - 45.0; var x1 := mid.x + 45.0; var z0 := mid.y - 45.0; var z1 := mid.y + 45.0
	for from: PackedVector3Array in [res.get("col", PackedVector3Array()), res.ground.get("faces", PackedVector3Array())]:
		for i in range(0, from.size() - 2, 3):
			var p := from[i]
			if p.x < x1 and p.x > x0 and p.z < z1 and p.z > z0:
				near.append(p); near.append(from[i + 1]); near.append(from[i + 2])
	var solid := TriangleMesh.new()
	if not near.is_empty(): solid.create_from_faces(near)
	_work_out(solid if not near.is_empty() else null)
	if d is Laid: return
	var l := Laid.new()
	for p: Dictionary in d.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE: l.set(p.name, d.get(p.name))
	var f := PackedVector3Array()
	for m: String in _faces: f.append_array(_faces[m])
	l.sheet.create_from_faces(f)
	for p in f: l.box = l.box.expand(Vector2(p.x, p.z)) if l.box.has_area() else Rect2(p.x, p.z, 0.01, 0.01)
	Terrain.set_drawn(tile.x, tile.y, l)


class Laid extends TileBuilder.Drawn:
	var sheet := TriangleMesh.new()
	var box := Rect2()

	func bare(x: float, z: float) -> float:
		return super.height(x, z)

	func height(x: float, z: float) -> float:
		var y := super.height(x, z)
		if not box.has_point(Vector2(x, z)): return y
		var h := sheet.intersect_ray(Vector3(x, 30.0, z), Vector3.DOWN)
		return y if h.is_empty() else maxf(y, h.position.y)
