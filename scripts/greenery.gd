extends RefCounted
## The trees of a tile, from the plant kit in res://kit (2.6.0): plane, oak, birch, cherry, hawthorn, poplar and bushes in place
## of the round crowns on a pole. Where a tree stands and how tall it is comes from the map as before (tile_builder.gd, res.trees);
## which kind it is follows from its height and what is round it, always the same for one place.
##   main.gd _prebuild():       node.add_child(Greenery.trees(res)), and Greenery.trunks(res) among the collision pieces
##   main.gd _apply_quality():  PlaySettings.after_quality() -> Greenery.style(game)
## Trunks stop cars and people (Layers.TRUNKS), but neither the camera nor a line of sight.

const PlaySettings = preload("res://scripts/play_settings.gd")
const CELL := 40.0
const PARKED := 2.6              # nor nearer than this to the middle of a parked car
const TRUNK_ROAD := 1.0          # no solid trunk nearer than this to the edge of a road (their places are measured tree tops)


## The graphics preset and the player's tree distance, for what stands and what is still to come.
static func style(g: Node) -> void:
	PlantKit.style(g.quality, PlaySettings.TREES[PlaySettings.trees])


## x, z, chance, ground, height of tree i of res.trees; a height that was not measured is made up as before.
static func _height(tr: PackedFloat32Array, i: int) -> float:
	var h := tr[i + 4]
	return clampf(h, 2.0, 28.0) if h > 0.0 else 8.0 * (0.7 + tr[i + 2] * 0.8) * (0.85 + tr[i + 2] * 0.4)


static func trees(res: Dictionary) -> Node3D:
	var tr: PackedFloat32Array = res.trees
	var many := {}               # square of 40 m -> how many trees: a wood, a row or one alone
	for i in range(0, tr.size() - 4, 5):
		var c := Vector2i(floori(tr[i] / CELL), floori(tr[i + 1] / CELL))
		many[c] = many.get(c, 0) + 1
	var list := PackedFloat32Array()
	for i in range(0, tr.size() - 4, 5):
		var q := Vector2(tr[i], tr[i + 1])
		var h := _height(tr, i)
		var chance := fposmod(tr[i + 2] * 0.999, 1.0)
		var n: int = many[Vector2i(floori(q.x / CELL), floori(q.y / CELL))]
		var what: Array
		if h < 3.0:
			var b := int(chance * 97.0) % 3
			what = [18 + b, h / PlantKit.BUSH_TALL[b]]
		else:
			var place := "wood" if n >= 9 else ("garden" if h < 8.0 else "park")
			if n < 9 and h >= 5.0 and TileBuilder._road_dist(res.grid, res.segs, q) < 11.0: place = "street"
			what = PlantKit.pick(h, chance, place)
		PlantKit.add(list, what, Vector3(q.x, tr[i + 3] - 0.12, q.y), chance)
	return PlantKit.plants(list)


## A tree's place is that of its top in the survey, so now and then the trunk came to stand on a footpath or in a house.
## Off the path it goes, to the nearer edge that is free, and right out of a house. main.gd _job(), after all the others.
const PATH_CLEAR := 0.55         # from the edge of the path to the middle of the trunk
const PATH_CELL := 20.0

static func off_paths(res: Dictionary, feats: Array) -> void:
	var tr: PackedFloat32Array = res.get("trees", PackedFloat32Array())
	if tr.is_empty(): return
	var ways := {}               # square -> [from, to, half the width]
	var houses := {}             # square -> outlines
	for f: Dictionary in feats:
		var t: Dictionary = f.get("t", {})
		var foot: bool = TileBuilder.FOOT.has(t.get("highway", "")) and t.get("area", "") != "yes" and t.get("bridge", "no") == "no" and t.get("tunnel", "no") == "no"
		var house: bool = t.has("building") and not t.has("highway") and str(t.building) != "roof"
		var raw: Array = f.get("p", [])
		if not foot and not house or raw.size() < 4: continue
		var p := TileBuilder._pts(raw)
		if house:
			var bb := Rect2(p[0], Vector2.ZERO)
			for q in p: bb = bb.expand(q)
			_note(houses, bb.position, bb.end, [p])
			continue
		var half := (float(t["_w"]) * 0.1 if t.has("_w") else float(TileBuilder.FOOT[t.highway])) * 0.5
		var reach := Vector2.ONE * (half + PATH_CLEAR)
		for k in p.size() - 1: _note(ways, p[k].min(p[k + 1]) - reach, p[k].max(p[k + 1]) + reach, [p[k], p[k + 1], half])
	var out := PackedFloat32Array()
	for i in range(0, tr.size() - 4, 5):
		var q := Vector2(tr[i], tr[i + 1])
		if _in_house(houses, q): continue
		var y := tr[i + 3]
		var on := _on_path(ways, q, 0.1)
		if not on.is_empty():
			var u := ((on[1] as Vector2) - (on[0] as Vector2)).normalized()
			var c := Geometry2D.get_closest_point_to_segment(q, on[0], on[1])
			var side := u.orthogonal() * (1.0 if (q - c).dot(u.orthogonal()) >= 0.0 else -1.0) * (float(on[2]) + PATH_CLEAR)
			var to := Vector2.INF
			for w: Vector2 in [c + side, c - side, c + side * 1.8, c - side * 1.8]:
				if _on_path(ways, w, PATH_CLEAR - 0.1).is_empty() and not _in_house(houses, w) and _clear_of_roads(res, w):
					to = w
					break
			if to == Vector2.INF: continue      # no room beside it: no tree
			if Terrain.available(): y += Terrain.ground(to.x, to.y) - Terrain.ground(q.x, q.y)
			q = to
		out.append_array(PackedFloat32Array([q.x, q.y, tr[i + 2], y, tr[i + 4]]))
	res["trees"] = out


static func _note(grid: Dictionary, lo: Vector2, hi: Vector2, what: Array) -> void:
	for x in range(floori(lo.x / PATH_CELL), floori(hi.x / PATH_CELL) + 1):
		for z in range(floori(lo.y / PATH_CELL), floori(hi.y / PATH_CELL) + 1):
			grid.get_or_add(Vector2i(x, z), []).append(what)


## The path whose edge q is nearest to, if it is less than `by` metres outside it.
static func _on_path(ways: Dictionary, q: Vector2, by: float) -> Array:
	var best := by
	var out := []
	for w: Array in ways.get(Vector2i(floori(q.x / PATH_CELL), floori(q.y / PATH_CELL)), []):
		var d := Geometry2D.get_closest_point_to_segment(q, w[0], w[1]).distance_to(q) - float(w[2])
		if d < best:
			best = d
			out = w
	return out


static func _in_house(houses: Dictionary, q: Vector2) -> bool:
	for r: Array in houses.get(Vector2i(floori(q.x / PATH_CELL), floori(q.y / PATH_CELL)), []):
		if Geometry2D.is_point_in_polygon(q, r[0]): return true
	return false
## The garden hedges of ordinary streets come from tile_builder.gd as plain green blocks 2 m long among the tile's small parts.
## (That file stays as it is: the baked tiles are worked out from it.) They are known by their colour: two greens, each lighter
## or darker by a tenth.
static var _greens: Array = []

static func _set_greens() -> void:
	var out := []
	for k in 2:
		var c := Color(TileBuilder.GARDEN_STYLES[k][0]).srgb_to_linear()
		out.append(Vector2(c.r / c.g, c.b / c.g))
	_greens = out


static func is_hedge(c: Color) -> bool:
	if _greens.is_empty(): _set_greens()
	if c.g < 0.05 or c.g > 0.12: return false
	for r: Vector2 in _greens:
		if absf(c.r - r.x * c.g) < 0.0004 and absf(c.b - r.y * c.g) < 0.0004: return true
	return false


## Takes the green blocks out of res.detail and gives back lines for PlantKit.hedges() in their places.
static func garden_hedges(res: Dictionary) -> Array:
	var v: PackedVector3Array = res.detail[0]
	var n: PackedVector3Array = res.detail[1]
	var c: PackedColorArray = res.detail[2]
	var out := []
	var keep := PackedInt32Array()      # runs [from, to] of what stays
	var from := 0
	var i := 0
	var last := {}
	var size := c.size()
	while i < size:
		if i + 36 > size or not is_hedge(c[i]) or c[i + 35] != c[i]:
			i += 3
			continue
		var lo := v[i]
		var hi := v[i]
		for k in range(1, 36):
			lo = lo.min(v[i + k])
			hi = hi.max(v[i + k])
		if i > from: keep.append_array([from, i])
		var mid := (lo + hi) * 0.5
		var along := Vector3(n[i].x, 0.0, n[i].z).normalized() * -1.0       # its first side looks back along the row
		var a := Vector3(mid.x, lo.y + 0.15, mid.z) - along
		var b := a + along * 2.0
		var tall := hi.y - lo.y - 0.2
		if not last.is_empty() and absf(last.high - tall) < 0.02 and last.way.dot(along) > 0.995 and Vector2(last.end.x - a.x, last.end.z - a.z).length() < 0.35 and absf(last.end.y - a.y) < 0.6:
			var l: PackedVector3Array = last.h.line
			l[l.size() - 1] = (l[l.size() - 1] + a) * 0.5
			l.append(b)
			last.h.line = l
		else:
			last = {"h": {"line": PackedVector3Array([a, b]), "high": tall * 1.04, "deep": 0.8 if tall < 1.2 else 0.9}, "high": tall}
			out.append(last.h)
		last.end = b
		last.way = along
		i += 36
		from = i
	if out.is_empty(): return out
	if size > from: keep.append_array([from, size])
	var v2 := PackedVector3Array()
	var n2 := PackedVector3Array()
	var c2 := PackedColorArray()
	for k in range(0, keep.size(), 2):
		v2.append_array(v.slice(keep[k], keep[k + 1]))
		n2.append_array(n.slice(keep[k], keep[k + 1]))
		c2.append_array(c.slice(keep[k], keep[k + 1]))
	var rest: Array = res.detail.duplicate()
	rest[0] = v2
	rest[1] = n2
	rest[2] = c2
	res.detail = rest
	for h: Dictionary in out: h.line = _fewer(h.line)
	return out


## The same line without the points that lie on a straight stretch: a round post stands at every one that stays.
static func _fewer(l: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([l[0]])
	for i in range(1, l.size() - 1):
		var a := out[-1]
		var b := l[i + 1]
		var k := Vector2(l[i].x - a.x, l[i].z - a.z).length() / maxf(Vector2(b.x - a.x, b.z - a.z).length(), 0.01)
		if a.lerp(b, k).distance_to(l[i]) > 0.06: out.append(l[i])
	out.append(l[l.size() - 1])
	return out


## Solid trunks: a square post for every tree that has a trunk to run into and stands clear of roads.
static func trunks(res: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	var tr: PackedFloat32Array = res.trees
	var cars := {}               # square of 4 m -> middles of the parked cars
	var pk: PackedFloat32Array = res.get("parked", PackedFloat32Array())
	for i in range(0, pk.size() - 5, 6):
		var c := Vector2i(floori(pk[i] / 4.0), floori(pk[i + 2] / 4.0))
		if not cars.has(c): cars[c] = PackedVector2Array()
		cars[c].append(Vector2(pk[i], pk[i + 2]))
	for i in range(0, tr.size() - 4, 5):
		var h := _height(tr, i)
		if h < 5.0: continue
		var q := Vector2(tr[i], tr[i + 1])
		if not _clear_of_roads(res, q) or not _clear_of_cars(cars, q): continue
		post(out, Vector3(q.x, tr[i + 3], q.y), h)
	return out


static func post(out: PackedVector3Array, at: Vector3, h: float) -> void:
	var r := clampf(h * 0.02, 0.12, 0.42)
	var c := [Vector3(-r, 0, -r), Vector3(r, 0, -r), Vector3(r, 0, r), Vector3(-r, 0, r)]
	var low := Vector3(0, -0.5, 0)
	var top := Vector3(0, minf(h * 0.35, 3.5), 0)
	for k in 4:
		var a: Vector3 = at + c[k]
		var b: Vector3 = at + c[(k + 1) % 4]
		out.append_array([a + low, a + top, b + top, a + low, b + top, b + low])


## A parked car can be driven off: no solid trunk stands in it.
static func _clear_of_cars(cars: Dictionary, q: Vector2) -> bool:
	var c := Vector2i(floori(q.x / 4.0), floori(q.y / 4.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for p: Vector2 in cars.get(c + Vector2i(dx, dz), PackedVector2Array()):
				if p.distance_to(q) < PARKED: return false
	return true


static func _clear_of_roads(res: Dictionary, q: Vector2) -> bool:
	var segs: PackedFloat32Array = res.segs
	var c := Vector2i(floori(q.x / 40.0), floori(q.y / 40.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for si in res.grid.get(c + Vector2i(dx, dz), []):
				var o := int(si) * TileBuilder.SEG
				var p := Geometry2D.get_closest_point_to_segment(q, Vector2(segs[o], segs[o + 1]), Vector2(segs[o + 2], segs[o + 3]))
				if p.distance_to(q) < float(res.roads[int(segs[o + 4])][3]) * 0.5 + TRUNK_ROAD: return false
	return true
