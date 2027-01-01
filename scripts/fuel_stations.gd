class_name FuelStations
## The fuel stations of the whole map, all of one invented firm, put together from the parts of one kit
## (assets/fuel, made by tools/blender/fuel) at the places in data/fuel_stations.json (tools/fuel_stations_bake.gd works
## those out: parts, forecourt and its heights, outline, lamps). To rename the firm: BRAND in fuel_kit.py and in the bake tool.
##
## Joins:
##   LandmarkSets.skipped()     += FuelStations.skips()          the blocks that stood there
##   LandmarkSets.factories()   += FuelStations.factories(key)   the station: near, middle and far
##   LandmarkSets.lamp_heads()  += FuelStations.lamp_heads(key)  for the night's pooled lights
##   main.gd _job()                FuelStations.before(data, key) in front of TileBuilder.build(), and
##                                 FuelStations.apply(res, key) after it, once the walkers' lines are made
##   lm_sv_tunnel_west.gd          no tree of its own where FuelStations.no_tree() says so
##   nav.gd load_all()             names through FuelStations.plain(), places = FuelStations.on_map(places)
## apply() runs on the tile's worker: inside a station's outline it cuts away the ground, the pavements and the service roads,
## takes out trees, lamps and parked cars, puts the forecourt in the tile's own ground collision and leads the walkers' lines
## round what is solid (the ways are worked out by the bake tool: field "walk").

const Layers = preload("res://scripts/layers.gd")
const DATA := "res://data/fuel_stations.json"
const DIR := "res://assets/fuel/"
const NEAR := 85.0            # metres to the middle detail
const MID := 400.0            # metres to the far detail
const GONE := 1500.0
const MARKS := 140.0
const ROWS := ["unleaded", "diesel", "super", "super_diesel"]
const HOLD := 1.5             # parked cars keep this far off the forecourt, so that the ways in stay open

static var _sites: Array = []
static var _by_tile := {}     # tile -> its sites
static var _mesh := {}        # part_lod -> Mesh
static var _held := {}        # part_lod -> the same as a Held, for _join()
static var _mat := {}
static var _slots: Array = []
static var _lock := Mutex.new()
static var lost: Array = []   # rows of "walk" that fit no line of the walking graph: then the bake tool must run again (test)


# ------------------------------------------------------------------------------------------------ the list

static func sites() -> Array:
	_lock.lock()
	if _sites.is_empty() and FileAccess.file_exists(DATA):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if d is Dictionary:
			_sites = d.sites
			for s: Dictionary in _sites:
				for k: String in s.tiles:
					_by_tile.get_or_add(k, []).append(s)
	_lock.unlock()
	return _sites


static func here(key: String) -> Array:
	sites()
	return _by_tile.get(key, [])


## First points of the mapped outlines the stations replace.
static func skips() -> Array:
	var out := []
	for s: Dictionary in sites():
		for q: Array in s.skip:
			out.append(Vector2(q[0], q[1]))
	return out


## For the map and its search: the stations, [name, kind, place, height], in place of the names of what stood there.
static func on_map(names: Array) -> Array:
	var gone := {}
	var out := []
	for s: Dictionary in sites():
		out.append([String(s.name), "fuel", Vector2(s.x, s.z), float(s.y)])
		for q: Array in s.get("hide", []): gone[Vector2i(int(q[0]), int(q[1]))] = true
	return names.filter(func(p): return not gone.has(Vector2i(((p[2] as Vector2) * 10.0).round()))) + out

## A road that the map calls after a firm's petrol station has a plain name here.
static func plain(nm: String) -> String:
	return "Service road" if nm.to_lower().ends_with("petrol station") else nm


## Is this place on a forecourt? (tools/satnav_search.gd)
static func on_forecourt(q: Vector2) -> bool:
	for s: Dictionary in sites():
		if Vector2(s.x, s.z).distance_to(q) < 200.0 and Cut.new(s).has(q): return true
	return false


static func lamp_heads(key: String) -> Array:
	var out := []
	for s: Dictionary in here(key):
		if s.tiles[0] == key:
			for h: Array in s.heads:
				out.append([Vector3(h[0], h[1], h[2]), Vector2(1, 0), 0.3, 0.3, h[3], h[4]])
	return out


static func factories(key: String) -> Array:
	var out: Array = []
	for s: Dictionary in here(key):
		if s.tiles[0] == key:
			out.append(build.bind(s))
	return out


static func ring(a: Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in range(0, a.size() - 1, 2):
		o.append(Vector2(a[i], a[i + 1]))
	return o


static func unpack(t: String) -> PackedFloat32Array:
	var c := t.find(":")
	if c < 0:
		return PackedFloat32Array()
	return Marshalls.base64_to_raw(t.substr(c + 1)).decompress(int(t.left(c)), FileAccess.COMPRESSION_ZSTD).to_float32_array()


## Packed triangles, three numbers a corner; x and z from the station's middle.
static func faces(t: String, by := Vector3.ZERO) -> PackedVector3Array:
	var f := unpack(t)
	var o := PackedVector3Array()
	o.resize(f.size() / 3)
	for i in o.size():
		o[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2]) + by
	return o


## Geometry2D.triangulate_polygon() gives up on corners in one line: then with each moved by a hair.
static func triangles(p: PackedVector2Array) -> PackedInt32Array:
	var ix := Geometry2D.triangulate_polygon(p)
	for tries in 12:
		if not ix.is_empty(): break
		var o := p.duplicate()
		for m in o.size(): o[m] += Vector2.from_angle(m * 2.4 + tries * 1.7) * 0.003
		ix = Geometry2D.triangulate_polygon(o)
	return ix


# ------------------------------------------------------------------------------------------------ the tile's data

## A mapped block of which only one arm is the station's keeps the rest of its outline.
static func before(data, key: String) -> void:
	preload("res://scripts/lm_strood_ground.gd").before(data, key)
	if not data is Array:
		return
	for s: Dictionary in here(key):
		ways_out(data, s.get("ways_out", []))
		if not s.has("arm"):
			continue
		var at := Vector2(s.arm.first[0], s.arm.first[1])
		for f: Dictionary in data:
			if f["t"].has("building") and Vector2(f["p"][0], f["p"][1]).distance_to(at * 10.0) < 2.0:
				var p := []
				for v: float in s.arm.ring:
					p.append(roundi(v * 10.0))
				p.append(p[0])
				p.append(p[1])
				f["p"] = p
				break


## Short ways whose place the forecourt takes.
static func ways_out(data: Array, firsts: Array) -> void:
	for q: Array in firsts:
		for i in range(data.size() - 1, -1, -1):
			var f: Dictionary = data[i]
			if f["t"].has("highway") and f["p"].size() > 1 and Vector2(f["p"][0], f["p"][1]).distance_to(Vector2(q[0], q[1]) * 10.0) < 2.0: data.remove_at(i)


static func apply(res: Dictionary, key: String) -> void:
	preload("res://scripts/lm_strood_ground.gd").apply(res, key)      # Strood station: the subway, the forecourt
	if not here(key).is_empty():
		for r: Array in res.roads: r[0] = plain(r[0])
	for s: Dictionary in here(key):
		_lay(res, s, key)


## The outline of one station, for cutting.
class Cut:
	var rings: Array = []
	var holes: Array = []
	var box := Rect2()

	func _init(s: Dictionary) -> void:
		for a: Array in s.rings: rings.append(FuelStations.ring(a))
		for a: Array in s.holes: holes.append(FuelStations.ring(a))
		box = Rect2(rings[0][0], Vector2.ZERO)
		for r: PackedVector2Array in rings:
			for q in r: box = box.expand(q)

	func has(q: Vector2) -> bool:
		if not box.has_point(q): return false
		for h: PackedVector2Array in holes:
			if Geometry2D.is_point_in_polygon(q, h): return false
		for r: PackedVector2Array in rings:
			if Geometry2D.is_point_in_polygon(q, r): return true
		return false

	func near(q: Vector2, by: float) -> bool:
		if not box.grow(by).has_point(q): return false
		if has(q): return true
		for r: PackedVector2Array in rings:
			for i in r.size():
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q, r[i], r[(i + 1) % r.size()])) < by: return true
		return false

	func far_from(a: Vector2, b: Vector2, c: Vector2) -> bool:
		return maxf(a.x, maxf(b.x, c.x)) < box.position.x or minf(a.x, minf(b.x, c.x)) > box.end.x or maxf(a.y, maxf(b.y, c.y)) < box.position.y or minf(a.y, minf(b.y, c.y)) > box.end.y

	## What is left of a triangle: null when all of it, else pieces as three weights a corner.
	func left(a: Vector2, b: Vector2, c: Vector2) -> Variant:
		var ar := (b - a).cross(c - a)
		if absf(ar) < 1e-4:
			return [] if has((a + b + c) / 3.0) else null
		var tri := PackedVector2Array([a, b, c])
		var bits: Array = [tri]
		var hit := false
		for r: PackedVector2Array in rings:
			var next := []
			for p: PackedVector2Array in bits:
				if Geometry2D.intersect_polygons(p, r).is_empty():
					next.append(p)
				else:
					hit = true
					next.append_array(Geometry2D.clip_polygons(p, r))
			bits = next
		if not hit: return null
		for h: PackedVector2Array in holes:
			bits.append_array(Geometry2D.intersect_polygons(tri, h))
		var out := PackedVector3Array()
		for p: PackedVector2Array in bits:
			var ix := FuelStations.triangles(p)
			for i in range(0, ix.size() - 2, 3):
				if absf((p[ix[i + 1]] - p[ix[i]]).cross(p[ix[i + 2]] - p[ix[i]])) < 0.002: continue
				# as the triangle was wound
				var turn := (p[ix[i + 1]] - p[ix[i]]).cross(p[ix[i + 2]] - p[ix[i]]) * ar < 0.0
				for k: int in ([0, 2, 1] if turn else [0, 1, 2]):
					var q := p[ix[i + k]]
					var v := (q - a).cross(c - a) / ar
					var w := (b - a).cross(q - a) / ar
					out.append(Vector3(1.0 - v - w, v, w))
		return out


static func _lay(res: Dictionary, s: Dictionary, key: String) -> void:
	var own: bool = s.tiles[0] == key
	var cut := Cut.new(s)
	var ground: Dictionary = res.ground
	for li: int in [TileBuilder.L_LAND, TileBuilder.L_WATER, TileBuilder.L_PAVE, TileBuilder.L_FOOT, TileBuilder.L_MINOR, TileBuilder.L_MARK]:
		var l: Array = res.layers[li]
		var got := _less(cut, l[0], l[1])
		if not got.is_empty():
			l[0] = got[0]
			l[1] = got[1]
	var earth: Array = res.get("earth", [])      # verges and banks: corners, normals, colours
	if earth.size() == 3:
		var tones := PackedColorArray()          # (the normals go the way of the colours)
		for n: Vector3 in earth[1]: tones.append(Color(n.x, n.y, n.z))
		var bits := _less(cut, earth[0], tones, float(s.y) + 6.0)
		if not bits.is_empty():
			var ns := PackedVector3Array()
			for c: Color in bits[1]: ns.append(Vector3(c.r, c.g, c.b))
			earth[2] = _less(cut, earth[0], earth[2], float(s.y) + 6.0)[1]
			earth[0] = bits[0]
			earth[1] = ns
	for lod: String in ["near", "mid"]:
		if ground.has(lod):
			_less_mesh(cut, ground[lod])
	var top := faces(s.solid, Vector3(s.x, 0, s.z))
	if ground.has("faces"):
		var got := _less(cut, ground.faces, PackedColorArray())
		var f: PackedVector3Array = ground.faces if got.is_empty() else got[0]
		if own:
			f.append_array(top)
		ground.faces = f
	var col: PackedVector3Array = res.get("col", PackedVector3Array())
	var got := _less(cut, col, PackedColorArray(), float(s.y) + 2.5)      # (a footway's own floor; not a bridge)
	if not got.is_empty():
		res.col = got[0]
	_clear(res, s, cut)
	var floor_mesh := TriangleMesh.new()
	floor_mesh.create_from_faces(top)
	_walkers(res, s, key, cut, floor_mesh)


## Triangles without what lies inside the outline; [] when nothing does.
static func _less(cut: Cut, v: PackedVector3Array, c: PackedColorArray, below := INF) -> Array:
	var nv := PackedVector3Array()
	var nc := PackedColorArray()
	var from := 0                # not copied yet
	var tint := not c.is_empty()
	for i in range(0, v.size() - 2, 3):
		var p := v[i]
		if absf(p.x - cut.box.position.x) > 160.0 or absf(p.z - cut.box.position.y) > 160.0:
			continue
		var a := Vector2(p.x, p.z)
		var b := Vector2(v[i + 1].x, v[i + 1].z)
		var d := Vector2(v[i + 2].x, v[i + 2].z)
		if cut.far_from(a, b, d) or p.y > below:
			continue
		var left = cut.left(a, b, d)
		if left == null:
			continue
		nv.append_array(v.slice(from, i))
		if tint: nc.append_array(c.slice(from, i))
		from = i + 3
		for w: Vector3 in left:
			nv.append(v[i] * w.x + v[i + 1] * w.y + v[i + 2] * w.z)
			if tint: nc.append(c[i])
	if from == 0:
		return []
	nv.append_array(v.slice(from))
	if tint: nc.append_array(c.slice(from))
	return [nv, nc]


## The same for the drawn ground: [corners, normals, places in the picture, order].
static func _less_mesh(cut: Cut, m: Array) -> void:
	if m.size() < 4:
		return
	var v: PackedVector3Array = m[0]
	var n: PackedVector3Array = m[1]
	var uv: PackedVector2Array = m[2]
	var idx: PackedInt32Array = m[3]
	var out := PackedInt32Array()
	var more := PackedInt32Array()
	var from := 0
	for i in range(0, idx.size() - 2, 3):
		if idx[i] == idx[i + 1]: continue      # taken out by the station before
		var p := v[idx[i]]
		if absf(p.x - cut.box.position.x) > 160.0 or absf(p.z - cut.box.position.y) > 160.0:
			continue
		var a := Vector2(p.x, p.z)
		var b := Vector2(v[idx[i + 1]].x, v[idx[i + 1]].z)
		var d := Vector2(v[idx[i + 2]].x, v[idx[i + 2]].z)
		if cut.far_from(a, b, d):
			continue
		var left = cut.left(a, b, d)
		if left == null:
			continue
		# GroundMesh.mesh() finds a cell of the ground by its place in this list: one corner three times fills the place, and what
		# is left of the triangle goes to the end
		out.append_array(idx.slice(from, i))
		out.append_array(PackedInt32Array([idx[i], idx[i], idx[i]]))
		from = i + 3
		for w: Vector3 in left:
			more.append(v.size())
			v.append(v[idx[i]] * w.x + v[idx[i + 1]] * w.y + v[idx[i + 2]] * w.z)
			n.append((n[idx[i]] * w.x + n[idx[i + 1]] * w.y + n[idx[i + 2]] * w.z).normalized())
			uv.append(uv[idx[i]] * w.x + uv[idx[i + 1]] * w.y + uv[idx[i + 2]] * w.z)
	if from == 0:
		return
	out.append_array(idx.slice(from))
	out.append_array(more)
	m[0] = v
	m[1] = n
	m[2] = uv
	m[3] = out


## How far a tree's crown reaches to the side (its size as main.gd _prebuild() works it out).
static func _crown(rnd: float, high: float) -> float:
	var s := 0.7 + rnd * 0.8
	if high > 0.0: s = clampf(clampf(high / 8.0, 0.4, 3.5) * (0.8 + rnd * 0.4), 0.45, 2.6)
	return s * 3.0


## Would a tree here grow through the roof, hang over the way in, or stand between the sign and the drivers?
static func _in_way(s: Dictionary, box: Rect2, q: Vector2, crown: float) -> bool:
	if box.grow(12.0).has_point(q):
		for a: Array in s.canopies:
			var r := ring(a)
			if Geometry2D.is_point_in_polygon(q, r): return true
			for k in r.size():
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q, r[k], r[(k + 1) % r.size()])) < maxf(3.0, crown + 0.4): return true
		for w: String in ["in", "out"]:
			var r := ring(s.drive.get(w, []))
			for k in r.size() - 1:
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q, r[k], r[k + 1])) < crown + 0.6: return true
	var see: Array = s.get("see", [])          # the sign, and two places on the road
	if see.size() == 6 and q.distance_to(Vector2(see[0], see[1])) < 24.0:
		for k in [2, 4]:
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(see[0], see[1]), Vector2(see[k], see[k + 1]))) < crown * 0.8: return true
	return false


## The same for those who plant trees of their own (lm_sv_tunnel_west.gd).
static func no_tree(q: Vector2, crown: float) -> bool:
	for s: Dictionary in sites():
		if absf(s.x - q.x) > 90.0 or absf(s.z - q.y) > 90.0: continue
		var cut := Cut.new(s)
		if cut.near(q, 0.8) or _in_way(s, cut.box, q, crown): return true
	return false


## Trees, parked cars, street lamps and small things that stood where the station is.
static func _clear(res: Dictionary, s: Dictionary, cut: Cut) -> void:
	var tr: PackedFloat32Array = res.trees
	var keep := PackedFloat32Array()
	for i in range(0, tr.size() - 4, 5):
		var q := Vector2(tr[i], tr[i + 1])
		if not (cut.near(q, 0.8) or _in_way(s, cut.box, q, _crown(tr[i + 2], tr[i + 4]))): keep.append_array(tr.slice(i, i + 5))
	res.trees = keep
	var pk: PackedFloat32Array = res.get("parked", PackedFloat32Array())
	var cars := PackedFloat32Array()
	for i in range(0, pk.size() - 5, 6):
		var along := Vector2(sin(pk[i + 3]), cos(pk[i + 3])) * 1.8
		var q := Vector2(pk[i], pk[i + 2])
		if not (cut.near(q, HOLD) or cut.near(q + along, HOLD) or cut.near(q - along, HOLD)): cars.append_array(pk.slice(i, i + 6))
	res.parked = cars
	# a lamp goes with its arm and lantern, wherever those hang
	var dt: Array = res.detail
	var v: PackedVector3Array = dt[0]
	var feet := PackedVector2Array()
	var gone := {}
	for i in range(0, v.size() - 2, 3):
		if not cut.box.grow(4.0).has_point(Vector2(v[i].x, v[i].z)): continue
		var m := (v[i] + v[i + 1] + v[i + 2]) / 3.0
		if m.y < float(s.y) + 12.0 and cut.has(Vector2(m.x, m.z)):
			gone[i] = true
			if maxf(v[i].y, maxf(v[i + 1].y, v[i + 2].y)) - minf(v[i].y, minf(v[i + 1].y, v[i + 2].y)) > 2.4: feet.append(Vector2(m.x, m.z))
	var arms := []
	var heads := []
	for h: Array in res.get("heads", []):
		var q := Vector2(h[0].x, h[0].z)
		var out := cut.has(q)
		if not out and cut.box.grow(4.0).has_point(q):
			for t in feet:
				if t.distance_to(q) < 3.4:
					out = true
					arms.append([t, q, h[0].y])
					break
		if not out: heads.append(h)
	if res.has("heads"): res.heads = heads
	if not arms.is_empty():
		for i in range(0, v.size() - 2, 3):
			var m := (v[i] + v[i + 1] + v[i + 2]) / 3.0
			for a: Array in arms:
				if absf(m.x - a[1].x) < 5.0 and absf(m.z - a[1].y) < 5.0 and m.y > a[2] - 2.0 \
						and Vector2(m.x, m.z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(m.x, m.z), a[0], a[1])) < 0.9: gone[i] = true
	if gone.is_empty():
		return
	for part in dt.size():
		var src = dt[part]
		if src.size() != v.size(): continue
		var dst = src.slice(0, 0)
		var from := 0
		var order: Array = gone.keys()
		order.sort()
		for i: int in order:
			dst.append_array(src.slice(from, i))
			from = i + 3
		dst.append_array(src.slice(from))
		dt[part] = dst


## People who cross the forecourt walk on it, and round what is solid there.
static func _walkers(res: Dictionary, s: Dictionary, key: String, cut: Cut, top: TriangleMesh) -> void:
	var wg: Object = res.get("walk")
	if wg == null:
		return
	var pos: PackedVector3Array = wg.pos
	var box := cut.box.grow(80.0)
	var close := PackedInt32Array()
	for i in pos.size():
		if box.has_point(Vector2(pos[i].x, pos[i].z)): close.append(i)
	var find := func(q: Array) -> int:
		for i in close:
			if absf(pos[i].x - float(q[0])) < 0.03 and absf(pos[i].z - float(q[1])) < 0.03: return i
		return -1
	# the lines as they are to be: from the lower end up, "cut", or corners and the heights along each piece
	var changed := {}
	var moved := {}
	for r: Dictionary in s.get("walk", []):
		if r.t != key: continue
		var i: int = find.call(r.a)
		if r.has("to"):
			if i < 0: _miss(s, r)
			else: moved[i] = Vector3(r.to[0], r.to[1], r.to[2])
			continue
		var j: int = find.call(r.b)
		if i < 0 or j < 0 or not j in wg.adj.slice(wg.adj_start[i], wg.adj_start[i + 1]): _miss(s, r)
		else: changed[(mini(i, j) << 20) | maxi(i, j)] = [r, i]
	# heights: a line that touches the forecourt gets its own, every 0.4 m
	var prof: PackedFloat32Array = wg.prof
	var own := {}                 # link -> [start in prof, steps], from the lower end up
	for i in close:
		for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
			var j: int = wg.adj[k]
			var lk := (i << 20) | j
			if i > j or changed.has(lk): continue
			var a := Vector2(pos[i].x, pos[i].z)
			var b := Vector2(pos[j].x, pos[j].z)
			if cut.far_from(a, b, b): continue
			var m := maxi(1, ceili(a.distance_to(b) / 0.4))
			var hs := PackedFloat32Array()
			var touch := false
			for st in m + 1:
				var q := pos[i].lerp(pos[j], float(st) / m)
				var y: float = wg.foot_y(i, k, float(st) / m)
				if cut.has(Vector2(q.x, q.z)):
					touch = true
					y = on(top, q, y)
				hs.append(y)
			if touch:
				own[lk] = [prof.size(), m]
				prof.append_array(hs)
	for i in close:
		if cut.has(Vector2(pos[i].x, pos[i].z)): pos[i].y = on(top, pos[i], pos[i].y)
	for i: int in moved:
		_shift(wg, i, pos[i], moved[i])
		pos[i] = moved[i]
	var kind: PackedByteArray = wg.kind
	var weight: PackedFloat32Array = wg.weight
	# new corners, and the pieces between them
	var more := {}                # end -> [[to, flags, start in prof, steps, kerb, kerb], ...]
	for lk: int in changed:
		var r: Dictionary = changed[lk][0]
		if r.has("cut"): continue
		var from: int = changed[lk][1]
		var to: int = (lk & 0xFFFFF) if lk >> 20 == from else lk >> 20
		var way := [from]
		for n in range(0, r.p.size(), 2):
			var h: Array = r.h[n / 2]
			way.append(pos.size())
			var q := Vector3(r.p[n], h[-1], r.p[n + 1])
			pos.append(q)
			kind.append(WALK_FOOT)
			weight.append(0.0)
			_shift(wg, pos.size() - 1, Vector3.INF, q)
		way.append(to)
		for n in way.size() - 1:
			var a: int = way[n]
			var b: int = way[n + 1]
			var o := prof.size()
			for y: float in r.h[n]: prof.append(y)
			var m: int = r.h[n].size() - 1
			var qa := Vector2(pos[a].x, pos[a].z)
			var qb := Vector2(pos[b].x, pos[b].z)
			var sp: Vector2 = wg.road_span(qa, qb)
			var fl := WALK_NARROW
			if sp.x <= 1.0:
				fl |= WALK_ROAD
				var by := 0.35 / maxf(qa.distance_to(qb), 0.5)
				sp = Vector2(maxf(sp.x - by, 0.0), minf(sp.y + by, 1.0))
			more.get_or_add(a, []).append([b, fl, o, m, sp.x, sp.y])
			more.get_or_add(b, []).append([a, fl, o, -m, 1.0 - sp.y if sp.x <= 1.0 else 2.0, 1.0 - sp.x if sp.x <= 1.0 else 2.0])
	wg.pos = pos
	wg.kind = kind
	wg.weight = weight
	wg.prof = prof
	if changed.is_empty() and own.is_empty(): return
	var start := PackedInt32Array()
	var adj := PackedInt32Array()
	var flags := PackedByteArray()
	var at := PackedInt32Array()
	var many := PackedInt32Array()
	var k0 := PackedFloat32Array()
	var k1 := PackedFloat32Array()
	var had: int = wg.adj_start.size() - 1
	for i in pos.size():
		start.append(adj.size())
		if i < had:
			for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
				var j: int = wg.adj[k]
				var lk := (mini(i, j) << 20) | maxi(i, j)
				if changed.has(lk): continue
				var mine: Array = own.get(lk, [])
				adj.append(j)
				flags.append(wg.adj_flag[k])
				at.append(wg.adj_prof[k] if mine.is_empty() else mine[0])
				many.append(wg.adj_pn[k] if mine.is_empty() else (mine[1] if i < j else -int(mine[1])))
				k0.append(wg.adj_k0[k])
				k1.append(wg.adj_k1[k])
		for e: Array in more.get(i, []):
			adj.append(e[0]); flags.append(e[1]); at.append(e[2]); many.append(e[3]); k0.append(e[4]); k1.append(e[5])
	start.append(adj.size())
	wg.adj_start = start
	wg.adj = adj
	wg.adj_flag = flags
	wg.adj_prof = at
	wg.adj_pn = many
	wg.adj_k0 = k0
	wg.adj_k1 = k1


const WALK_FOOT := 1          # walk_graph.gd K_FOOT
const WALK_ROAD := 1          # ... F_ROAD
const WALK_NARROW := 12       # ... F_OFF_NEG | F_OFF_POS: in the middle of the line, nobody spreads to its sides


static func _miss(s: Dictionary, r: Dictionary) -> void:
	_lock.lock()
	lost.append("%s %s" % [s.id, r.a])
	_lock.unlock()


## A point of the walking graph that is new or has moved: the graph's lists of what lies where.
static func _shift(wg: Object, i: int, was: Vector3, now: Vector3) -> void:
	var c := Vector2i(floori(now.x / 20.0), floori(now.z / 20.0))      # (walk_graph.gd CELL)
	if was.is_finite():
		var b := Vector2i(floori(was.x / 20.0), floori(was.z / 20.0))
		if b == c: return
		var l: PackedInt32Array = wg.grid.get(b, PackedInt32Array())
		if i in l: l.remove_at(l.find(i))
		wg.grid[b] = l
	var n: PackedInt32Array = wg.grid.get(c, PackedInt32Array())
	n.append(i)
	wg.grid[c] = n
	var k: PackedStringArray = wg.key.split("_")
	if not was.is_finite() and k.size() == 2 and not Rect2(int(k[0]) * 1000.0, int(k[1]) * 1000.0, 1000.0, 1000.0).grow(-14.0).has_point(Vector2(now.x, now.z)):
		var e: PackedInt32Array = wg.edge_nodes
		e.append(i)
		wg.edge_nodes = e

static func on(top: TriangleMesh, q: Vector3, none: float) -> float:
	for by: float in [0.0, 0.011, -0.013]:          # (a line exactly between two triangles may miss both)
		var h := top.intersect_segment(Vector3(q.x + by, 400.0, q.z + by * 0.7), Vector3(q.x + by, -60.0, q.z + by * 0.7))
		if not h.is_empty(): return (h.position as Vector3).y
	return none


# ------------------------------------------------------------------------------------------------ the kit

## A mesh whose corners lie in memory. SurfaceTool.append_from() asks a mesh for them, and an ordinary one fetches them back from the
## graphics card: the whole game waits for that, some 10 ms for every part. That was felt whenever a station came in while driving.
class Held extends Mesh:
	var arrays: Array = []
	var mats: Array = []

	func _init(m: Mesh = null) -> void:
		if m == null: return
		for i in m.get_surface_count():
			arrays.append(m.surface_get_arrays(i))
			mats.append(m.surface_get_material(i))

	func _get_surface_count() -> int: return arrays.size()
	func _surface_get_arrays(i: int) -> Array: return arrays[i]
	func _surface_get_material(i: int) -> Material: return mats[i]
	func _surface_get_primitive_type(_i: int) -> int: return Mesh.PRIMITIVE_TRIANGLES
	func _surface_get_blend_shape_arrays(_i: int) -> Array[Array]: return []
	func _surface_get_lods(_i: int) -> Dictionary: return {}
	func _surface_get_array_len(i: int) -> int: return arrays[i][Mesh.ARRAY_VERTEX].size()
	func _surface_get_array_index_len(i: int) -> int: return 0 if arrays[i][Mesh.ARRAY_INDEX] == null else arrays[i][Mesh.ARRAY_INDEX].size()
	func _surface_get_format(_i: int) -> int: return 0
	func _surface_set_material(i: int, m: Material) -> void: mats[i] = m
	func _get_blend_shape_count() -> int: return 0
	func _get_aabb() -> AABB: return AABB()


## Loads the parts once: main.gd calls it at the start, behind the loading screen, before any worker makes models.
static func warm() -> void:
	_prepare()


static func _prepare() -> void:
	if not _mesh.is_empty():
		return
	var trim := ShaderMaterial.new()
	trim.shader = load("res://shaders/fuel.gdshader")
	for e: Array in [["color_tex", "color"], ["glow_tex", "glow"], ["orm_tex", "orm"], ["normal_tex", "normal"]]:
		trim.set_shader_parameter(e[0], load(DIR + "textures/fuel_trim_%s.png" % e[1]))
	var brand := ShaderMaterial.new()
	brand.shader = trim.shader
	brand.set_shader_parameter("plain", true)
	for e: Array in [["color_tex", "color"], ["glow_tex", "glow"]]:
		brand.set_shader_parameter(e[0], load(DIR + "textures/fuel_brand_%s.png" % e[1]))
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.05, 0.07, 0.065, 0.16)
	glass.roughness = 0.05
	glass.metallic_specular = 0.7
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var marks := ShaderMaterial.new()
	marks.shader = load("res://shaders/fuel_marks.gdshader")
	marks.set_shader_parameter("color_tex", load(DIR + "textures/fuel_trim_color.png"))
	marks.render_priority = -1
	_mat = {"fuel_trim": trim, "fuel_brand": brand, "fuel_glass": glass, "fuel_decal": marks}
	var lay = JSON.parse_string(FileAccess.get_file_as_string(DIR + "fuel_parts.json"))
	if lay is Dictionary: _slots = lay.digits
	var root := (load(DIR + "fuel_parts.glb") as PackedScene).instantiate()
	for c in root.find_children("*", "MeshInstance3D", true, false):
		_mesh[String(c.name)] = c.mesh
		_held[String(c.name)] = Held.new(c.mesh)
	root.free()


static func place(p: Array) -> Transform3D:
	var b := Basis(Vector3.UP, deg_to_rad(p[4]))
	if p.size() > 8: b = b * Basis(Vector3.BACK, p[8])
	return Transform3D(b * Basis.from_scale(Vector3(p[5], p[6], p[7])), Vector3(p[1], p[2], p[3]))


## All levels change at one distance, measured to one box.
static func _box(s: Dictionary) -> AABB:
	var box := AABB(Vector3.ZERO, Vector3.ZERO)
	for a: Array in s.rings:
		for i in range(0, a.size() - 1, 2): box = box.expand(Vector3(a[i] - s.x, 0.0, a[i + 1] - s.z))
	return box.expand(Vector3(0, 7, 0)).expand(Vector3(0, -3, 0))


## The forecourts of a tile, drawn with the tile itself: its ground is cut out there, and the models may come later.
static func forecourts(key: String) -> Array:
	var out := []
	for s: Dictionary in here(key):
		if s.tiles[0] == key: out.append(forecourt(s))
	return out


static func build(s: Dictionary) -> Node3D:
	_prepare()
	var root := Node3D.new()
	root.name = "Fuel_" + String(s.id)
	root.position = Vector3(s.x, s.y, s.z)
	var ground := -Vector3.UP * float(s.y)
	var box := _box(s)
	var pumps: Array[Transform3D] = []
	var cost := 0.0
	for lod: String in ["near", "mid", "far"]:
		var st := {}
		for p: Array in s.parts:
			if lod == "near" and p[0] == "pump":
				pumps.append(place(p))
				continue
			var m: Mesh = _held.get("%s_%s" % [p[0], lod])
			if m == null: continue
			var xf := place(p)
			_join(st, m, xf)
			if p[0] == "sign" and lod != "far": _digits(st, xf, s.price)
		var am := ArrayMesh.new()
		for k: String in st:
			(st[k] as SurfaceTool).set_material(_mat[k])
			am = (st[k] as SurfaceTool).commit(am)
			cost += Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * am.surface_get_array_len(am.get_surface_count() - 1)
		var mi := _show(root, am, box, {"near": 0.0, "mid": NEAR, "far": MID}[lod], {"near": NEAR, "mid": MID, "far": GONE}[lod])
		mi.name = lod.capitalize()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _mesh.pump_near
	for i in mm.mesh.get_surface_count():
		var had := mm.mesh.surface_get_material(i)
		if had != null and _mat.has(had.resource_name): mm.mesh.surface_set_material(i, _mat[had.resource_name])
	mm.instance_count = pumps.size()
	for i in pumps.size(): mm.set_instance_transform(i, pumps[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Pumps"
	mmi.multimesh = mm
	mmi.custom_aabb = box
	mmi.visibility_range_end = NEAR
	root.add_child(mmi)
	# solid: boxes, and the walls at the edges
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = Layers.WORLD
	body.collision_mask = Layers.STATIC_MASK
	for q: Array in s.boxes:
		var c := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(q[5], q[6], q[7])
		c.shape = sh
		c.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(q[4])), Vector3(q[1], q[2], q[3]))
		body.add_child(c)
	var hard := faces(s.hard, ground)
	if not hard.is_empty():
		var c := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(hard)
		c.shape = sh
		body.add_child(c)
	root.add_child(body)
	Landmarks.pace(cost)
	return root


## The forecourt with its kerbs and walls, and what is painted on it.
static func forecourt(s: Dictionary) -> Node3D:
	_prepare()
	var root := Node3D.new()
	root.name = "Forecourt_" + String(s.id)
	root.position = Vector3(s.x, s.y, s.z)
	var ground := -Vector3.UP * float(s.y)
	var box := _box(s)
	for e: Array in [["floor", "fuel_trim", GONE], ["marks", "fuel_decal", MARKS]]:
		var f := unpack(s[e[0]])
		if f.is_empty(): continue
		var g := SurfaceTool.new()
		g.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(0, f.size() - 14, 15):
			var a := Vector3(f[i], f[i + 1], f[i + 2])
			var b := Vector3(f[i + 5], f[i + 6], f[i + 7])
			var c := Vector3(f[i + 10], f[i + 11], f[i + 12])
			var up := (c - a).cross(b - a).normalized()
			g.set_normal(Vector3.UP if up.y > 0.3 and up.y < 0.96 else up)      # (a sliver in a corner would show as a dark crease)
			g.set_uv(Vector2(f[i + 3], f[i + 4]))
			g.add_vertex(a + ground)
			g.set_uv(Vector2(f[i + 8], f[i + 9]))
			g.add_vertex(b + ground)
			g.set_uv(Vector2(f[i + 13], f[i + 14]))
			g.add_vertex(c + ground)
		g.generate_tangents()
		g.set_material(_mat[e[1]])
		var mi := _show(root, g.commit(), box, 0.0, e[2])
		mi.name = String(e[0]).capitalize()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


static func _show(root: Node3D, m: Mesh, box: AABB, from: float, to: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.custom_aabb = box
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	root.add_child(mi)
	return mi


static func _join(st: Dictionary, m: Mesh, xf: Transform3D) -> void:
	for i in m.get_surface_count():
		var had := m.surface_get_material(i)
		var k := had.resource_name if had != null and _mat.has(had.resource_name) else "fuel_trim"
		if not st.has(k):
			st[k] = SurfaceTool.new()
			st[k].begin(Mesh.PRIMITIVE_TRIANGLES)
		(st[k] as SurfaceTool).append_from(m, i, xf)


## Four digits a row: 142.9 is 1, 4, 2 and the small raised 9.
static func _digits(st: Dictionary, sign_at: Transform3D, price: Dictionary) -> void:
	for q: Array in _slots:
		var t := "%04d" % clampi(roundi(float(price[ROWS[int(q[0])]]) * 10.0), 0, 9999)
		var b := Basis(Vector3.UP, deg_to_rad(q[5])) * Basis.from_scale(Vector3(q[6], q[7], 1.0))
		_join(st, _held["digit_" + t[int(q[1])]], sign_at * Transform3D(b, Vector3(q[2], q[3], q[4])))
