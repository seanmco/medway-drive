extends RefCounted
## Ordinary houses of the map drawn as the five house types of Medway (house_types.gd) instead of plain blocks.
## Which street has which type is in data/house_types.json, by neighbourhood; streets that are not in it stay as they are.
##   main.gd _ready():        HouseSwap.warm()                    behind the loading screen, on the main thread
##   main.gd _job():          HouseSwap.apply(res, data, key)     on the tile's worker, when everything else has changed res and before _prebuild()
##   main.gd _prebuild():     HouseSwap.nodes(node, res, wall_mat, tiles_mat, pace)     the drawing nodes of the tile
##   main.gd _apply_quality():HouseSwap.quality(self)
## tile_builder.gd, terrain.gd and tile_bake.gd stay as they are (the baked ground carries their stamp), and so do all their solid parts: what stops a
## car is still the block of the map; bay windows and closed porches, which stand out before it, add their own (2.8, res.col). Else only the drawing changes: a house that fits a type loses its place in res.bspans, its painted door and
## chimney and the garden hedge or wall in front of it, and gets a list of parts. What does not fit keeps today's block; `why` says why.

const HouseKit = preload("res://scripts/house_kit.gd")
const HouseField = preload("res://scripts/house_field.gd")
const DATA := "res://data/house_types.json"
const REACH := 1500.0            # m from a street's middle to its furthest house
const TAGS := ["yes", "house", "terrace", "semidetached_house", "detached", "residential"]
const NOT := ["name", "shop", "_shop", "amenity", "_site", "leisure", "healthcare", "office", "tourism", "historic", "craft", "building:part", "man_made", "ref", "building:material", "building:colour", "roof:shape"]
## what a type may be stretched to. w: one house's front, d: depth of the main block, out: how far bays and porches reach
const FIT := {
	1: {"lo": 3.9, "hi": 6.0, "out": 0.75, "ridge": 8.70, "eave": 6.0}, 2: {"lo": 3.9, "hi": 6.0, "out": 0.15, "ridge": 8.70, "eave": 6.0},
	3: {"lo": 5.6, "hi": 8.6, "out": 0.95, "ridge": 8.40, "eave": 5.3}, 4: {"lo": 5.3, "hi": 7.8, "out": 0.95, "ridge": 7.75, "eave": 5.25},
	5: {"lo": 6.1, "hi": 9.1, "out": 1.05, "ridge": 7.00, "eave": 5.1}}
const DEEP := Vector2(0.82, 1.22)      # depth, times the model's
const TALL := Vector2(0.80, 1.28)      # measured ridge, times the model's: outside is no house of two storeys
const TALL_TO := Vector2(0.88, 1.14)   # and what the model is stretched to
const PAVE := 2.0                      # pavement behind the kerb, as HouseKit takes it
const PAVE_LEAST := 1.0                # ... and what must be left of it before a terrace straight on the pavement (type 2), which is where the map has its wall
const GARDEN_MOST := 12.0
const SLOPE := 1.9                     # m the ground may fall over a house's outline
const STEP := 0.05

static var streets := {}               # name -> [[x, z, type], ...]
static var only: Array = []            # when not empty: only these streets (names), for trying out
static var _lock := Mutex.new()


static func warm() -> void:
	HouseTypes.warm()
	_simple()
	_lock.lock()
	if streets.is_empty() and FileAccess.file_exists(DATA):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if d is Dictionary:
			for s: Array in d.get("streets", []):
				if not streets.has(s[0]): streets[s[0]] = []
				streets[s[0]].append([float(s[1]), float(s[2]), int(s[3])])
			only = d.get("only", [])
	_lock.unlock()


static func street_type(nm: String, q: Vector2) -> int:
	if not only.is_empty() and not only.has(nm): return 0
	var best := REACH
	var t := 0
	for s: Array in streets.get(nm, []):
		var d := q.distance_to(Vector2(s[0], s[1]))
		if d < best:
			best = d
			t = s[2]
	return t


# ---------- which houses, and where ----------

class House:                           # one outline of the map
	var i := 0                         # number among the tile's features
	var ring: PackedVector2Array       # open, in metres
	var c: Vector2
	var n: Vector2                     # out to the street
	var t: Vector2                     # along it, to the right as seen from the house (the model's x)
	var type := 0
	var street := ""
	var tags := {}
	var units: Array = []              # [left corner, right corner, depth, wings], from left to right
	var span := -1                     # its place in res.bspans, -1 when HouseKit drew it
	var kit := -1                      # the HouseKit model on it, -1 when it is a block
	var sy := 1.0
	var g := 0.0
	var top := 0.0
	var y0 := PackedFloat32Array()
	var on := [null, null]             # the house next to it on the left and right


static func _why(out: Dictionary, h, k: String) -> void:
	out["why"][k] = int(out["why"].get(k, 0)) + 1
	if out.has("tell"): out["tell"].append([h.c if h is House else h, k, h.type if h is House else 0])


## The outline in the house's own directions: x along the street, y out to it.
static func _own(h: House) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in h.ring: out.append(Vector2((q - h.c).dot(h.t), (q - h.c).dot(h.n)))
	return out


## Front and back of an outline (in its own directions) at u: Vector2(front, back) of the piece nearest to the street, or NAN.
static func _cut(own: PackedVector2Array, u: float) -> Vector2:
	var vs: Array[float] = []
	var n := own.size()
	for i in n:
		var a := own[i]
		var b := own[(i + 1) % n]
		if (a.x <= u) != (b.x <= u): vs.append(a.y + (b.y - a.y) * (u - a.x) / (b.x - a.x))
	if vs.size() < 2: return Vector2(NAN, NAN)
	vs.sort()
	return Vector2(vs[-1], vs[-2])


## Splits an outline into houses of its type side by side. "" when it worked, else why not.
static func _split(h: House) -> String:
	var fit: Dictionary = FIT[h.type]
	var size: Vector3 = HouseTypes.SIZE[h.type]
	var own := _own(h)
	var u0 := INF
	var u1 := -INF
	for q in own:
		u0 = minf(u0, q.x)
		u1 = maxf(u1, q.x)
	var w := u1 - u0
	var k := maxi(1, roundi(w / size.x))
	if h.type == 3:
		k = 2 if w >= fit.lo * 2.0 else 1
	if w / k > fit.hi and h.type != 3: k += 1
	if w / k < fit.lo and k > 1 and h.type != 3: k -= 1
	if w / k < fit.lo: return "too narrow"
	if w / k > fit.hi: return "width between one house and two" if k <= 2 else "width"
	var each := w / k
	for i in k:
		var a := u0 + each * i
		var fr: Array[float] = []
		var shallow := INF
		var deep := 0.0
		for s in [0.08, 0.22, 0.36, 0.5, 0.64, 0.78, 0.92]:
			var v := _cut(own, a + each * s)
			if is_nan(v.x): return "outline"
			fr.append(v.x)
		var sorted := fr.duplicate()
		sorted.sort()
		var f: float = sorted[3]
		if sorted[0] < f - 0.7 or sorted[6] > f + 1.3: return "front not straight"
		for s in [0.08, 0.22, 0.36, 0.5, 0.64, 0.78, 0.92]:
			var v := _cut(own, a + each * s)
			shallow = minf(shallow, f - v.y)
			deep = maxf(deep, f - v.y)
		if shallow < size.z * DEEP.x: return "not deep enough"
		var d := minf(shallow, size.z * DEEP.y)
		var wings: Array = []
		if deep - d > 1.2:
			var band := PackedVector2Array([Vector2(a + 0.02, f - d), Vector2(a + each - 0.02, f - d), Vector2(a + each - 0.02, f - 60.0), Vector2(a + 0.02, f - 60.0)])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(own, band):
				if absf(TileBuilder.area(piece)) < 3.0 or Geometry2D.is_polygon_clockwise(piece): continue      # a hole
				var out := PackedVector2Array()
				for q in piece: out.append(h.c + h.t * q.x + h.n * q.y)
				wings.append(out)
		if deep - d > 9.0: return "too deep"
		h.units.append([h.c + h.t * a + h.n * f, h.c + h.t * (a + each) + h.n * f, d, wings])
	return ""


static func _cells(ring: PackedVector2Array, size: float) -> Rect2i:
	var bb := Rect2(ring[0], Vector2.ZERO)
	for q in ring: bb = bb.expand(q)
	var a := Vector2i(floori(bb.position.x / size), floori(bb.position.y / size))
	return Rect2i(a, Vector2i(floori(bb.end.x / size), floori(bb.end.y / size)) - a + Vector2i.ONE)


static func _put(grid: Dictionary, r: Rect2i, what) -> void:
	for x in range(r.position.x, r.end.x):
		for z in range(r.position.y, r.end.y):
			var k := Vector2i(x, z)
			if not grid.has(k): grid[k] = []
			grid[k].append(what)


static func _inside(grid: Dictionary, q: Vector2, but: int) -> bool:
	for b: Array in grid.get(Vector2i(floori(q.x / 20.0), floori(q.y / 20.0)), []):
		if b[0] != but and Geometry2D.is_point_in_polygon(q, b[1]): return true
	return false


## Room between q and the nearest pavement, footway or lawful other thing: metres, below 0 on it. HouseKit's own question for the car roads.
static func _room(rc: Array, foot: Dictionary, q: Vector2, pave := PAVE) -> float:
	var out := 99.0
	var road := HouseKit._road_rc(rc, q)
	if road.z > 0.0: out = Vector2(road.x, road.y).distance_to(q) - road.z * 0.5 - pave
	for s: Array in foot.get(Vector2i(floori(q.x / 20.0), floori(q.y / 20.0)), []):
		out = minf(out, Geometry2D.get_closest_point_to_segment(q, s[0], s[1]).distance_to(q) - s[2])
	return out


## Any car road or service road, for what may not be built or driven across.
static func _tar(rc_all: Array, q: Vector2) -> float:
	var road := HouseKit._road_rc(rc_all, q)
	return 99.0 if road.z < 0.0 else Vector2(road.x, road.y).distance_to(q) - road.z * 0.5


## Finds the houses of a tile that fit. Plain data: {"houses": [e, ...] for HouseTypes, "blocks": [House, ...], "spans": {}, "kit": {}, "why": {}, "counts": {}}.
static func plan(res: Dictionary, feats: Array, key: String, tell := false) -> Dictionary:
	var out := {"houses": [], "blocks": [], "spans": {}, "kit": {}, "why": {}, "counts": {}, "streets": {}}
	if tell: out["tell"] = []
	if streets.is_empty(): return out
	var segs: PackedFloat32Array = res.segs
	var roads: Array = res.roads
	var listed := {}
	for k in roads.size():
		if streets.has(roads[k][0]) and (only.is_empty() or only.has(roads[k][0])): listed[k] = true
	if listed.is_empty(): return out
	var rc := HouseKit._road_ctx(segs, res.grid, roads)
	var rc_all := HouseKit._road_ctx(segs, res.grid, roads)
	var none := PackedByteArray()      # a list of its own: a cast may hand out a copy
	none.resize(roads.size())
	rc_all[3] = none                   # service roads and tracks count too
	# the 40 m squares of the road grid with a listed street in reach: houses elsewhere are asked nothing (_street() looks one square round)
	var near := {}
	for c: Vector2i in res.grid:
		for si in res.grid[c]:
			if not listed.has(int(segs[int(si) * 7 + 4])): continue
			for dx in range(-1, 2):
				for dz in range(-1, 2): near[c + Vector2i(dx, dz)] = true
			break
	var foot := {}
	var all := {}                      # 20 m square -> [[number, outline], ...] of every building
	# houses with a hand-made front before them (LmGillingham: York Avenue and the streets round it) stay as they are: points just behind each front
	var hand := {}                     # 20 m square -> points
	var rows: Array = LmGillingham.ME7_HOUSES.get(key, [])
	for i in range(0, rows.size() - 7, 8):
		var a := Vector2(rows[i], rows[i + 1])
		var d := Vector2(rows[i + 2], rows[i + 3]) - a
		var over := 1.5 / maxf(d.length(), 1.0)
		for along: float in [-over, 0.15, 0.5, 0.85, 1.0 + over]:      # one front may cover two outlines, and a house between two of them belongs to the row
			var q: Vector2 = a + d * along - Vector2(-d.y, d.x).normalized() * 0.6
			_put(hand, Rect2i(floori(q.x / 20.0), floori(q.y / 20.0), 1, 1), q)
	var list: Array[House] = []
	for i in feats.size():
		var f: Dictionary = feats[i]
		var t: Dictionary = f["t"]
		if not f.has("p"): continue
		if t.has("highway"):
			if TileBuilder.FOOT.has(t["highway"]):
				var p := TileBuilder._pts(f["p"])
				var half: float = (float(t["_w"]) * 0.1 if t.has("_w") else float(TileBuilder.FOOT[t["highway"]])) * 0.5
				for k in p.size() - 1:
					var bb := Rect2(p[k], Vector2.ZERO).expand(p[k + 1]).grow(half + 14.0)
					_put(foot, _cells(PackedVector2Array([bb.position, bb.end]), 20.0), [p[k], p[k + 1], half])
			continue
		if not t.has("building"): continue
		var ring := TileBuilder._pts(f["p"])
		if ring.size() < 4: continue
		ring = ring.slice(0, ring.size() - 1)
		_put(all, _cells(ring, 20.0), [i, ring])
		if String(t["building"]) not in TAGS: continue
		if not near.has(Vector2i(floori(ring[0].x / 40.0), floori(ring[0].y / 40.0))) and not near.has(Vector2i(floori(ring[ring.size() / 2].x / 40.0), floori(ring[ring.size() / 2].y / 40.0))): continue
		var area := absf(TileBuilder.area(ring))
		if area < 30.0: continue       # sheds, garages
		var h := House.new()
		h.i = i
		h.ring = ring
		h.tags = t
		var r := HouseKit._rect(ring)
		if r.is_empty(): continue
		h.c = r[0]
		var road := HouseKit._road_rc(rc, h.c)
		if road.z < 0.0: continue
		h.street = _street(rc, h.c, roads)
		h.type = street_type(h.street, h.c)
		if h.type == 0: continue
		out.counts["asked"] = int(out.counts.get("asked", 0)) + 1
		var bad := ""
		for k in NOT:
			if t.has(k): bad = "tagged " + k
		if bad == "" and t.has("building:levels") and String(t["building:levels"]) != "2": bad = "levels"
		if bad == "" and area > 1100.0: bad = "too big"
		if bad == "" and not t.has("_hr"): bad = "height not measured"
		if bad == "":
			h.g = float(t["_g"]) * 0.1
			h.top = float(t["_hr"]) * 0.1
			var tall: float = h.top / float(FIT[h.type].ridge)
			if tall < TALL.x or float(t["_hw"]) < 32.0: bad = "too low"
			elif tall > TALL.y: bad = "too high"
			h.sy = tall
		if bad == "" and not hand.is_empty():
			var sq := _cells(ring, 20.0)
			for x in range(sq.position.x, sq.end.x):
				for z in range(sq.position.y, sq.end.y):
					for q: Vector2 in hand.get(Vector2i(x, z), []):
						if Geometry2D.is_point_in_polygon(q, ring): bad = "hand-made front"
		if bad == "" and Vector2(1190, 2220).distance_to(ring[0]) < 157.0: bad = "hand-made street"
		if bad != "":
			_why(out, h, bad)
			continue
		# which side is the front: the one towards the street, unless another house stands against it
		var ax: Vector2 = r[1]
		var ay := Vector2(-ax.y, ax.x)
		var v := Vector2(road.x, road.y) - h.c
		var sides: Array = [[ax, r[2]], [-ax, r[2]], [ay, r[3]], [-ay, r[3]]]
		sides.sort_custom(func(a, b): return (a[0] as Vector2).dot(v) > (b[0] as Vector2).dot(v))
		h.set_meta("sides", sides)
		h.set_meta("v", v)
		list.append(h)
	var fits: Array[House] = []
	for h in list:
		var bad := "no side towards a street"
		for s: Array in h.get_meta("sides"):
			var n: Vector2 = s[0]
			if n.dot(h.get_meta("v")) < 0.3 * (h.get_meta("v") as Vector2).length(): break
			if _inside(all, h.c + n * (float(s[1]) * 0.5 + 1.2), h.i): continue
			h.n = n
			h.t = Vector2(n.y, -n.x)
			h.units = []
			bad = _split(h)
			if bad == "": break
		if bad == "" : bad = _stands(h, rc, rc_all, foot)
		if bad != "":
			_why(out, h, bad)
			continue
		fits.append(h)
	fits = _pairs(out, fits)
	_find(out, res, fits)
	fits = out["fits"]
	out.erase("fits")
	fits = _pairs(out, fits)           # again: _find() may have left one half out
	_houses(out, fits, rc, rc_all, foot, all)
	_paths(out, key, all)
	# neighbours hold each other: let go, or none of them is ever freed
	for h in list:
		h.on = [null, null]
		h.remove_meta("sides")
		h.remove_meta("v")
	return out


## Sets the neighbours, and leaves out every half of a pair (type 3) without its other half, until all that stay are whole. What _find() had
## already taken for one that goes is given back: its block, or its HouseKit model with every other house under that model.
static func _pairs(out: Dictionary, fits: Array[House]) -> Array[House]:
	while true:
		_neighbours(fits)
		var gone := {}
		for h in fits:
			if h.type != 3: continue
			var beside := int(h.on[0] != null) + int(h.on[1] != null)
			var side: int = 0 if h.on[0] != null else 1
			if (h.units.size() == 1 and (beside != 1 or h.on[side].units.size() != 1)) or (h.units.size() == 2 and beside > 0): gone[h] = true
		if gone.is_empty(): break
		var kits := {}
		for h: House in gone:
			if h.kit >= 0: kits[h.kit] = true
		var keep: Array[House] = []
		for h in fits:
			if not gone.has(h) and not kits.has(h.kit):
				keep.append(h)
				continue
			_why(out, h, "not one of a pair")
			if h.span >= 0: out.spans.erase(h.span)
			if h.kit >= 0: out.kit.erase(h.kit)
			h.span = -1
			h.kit = -1
		fits = keep
	return fits


## The name of the street nearest to q.
static func _street(rc: Array, q: Vector2, roads: Array) -> String:
	var segs: PackedFloat32Array = rc[0]
	var skip: PackedByteArray = rc[3]
	var best := 45.0
	var nm := ""
	var c := Vector2i(floori(q.x / 40.0), floori(q.y / 40.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for si in rc[1].get(c + Vector2i(dx, dz), []):
				var ri := int(segs[si * 7 + 4])
				if skip[ri] != 0 or String(roads[ri][0]) == "": continue
				var d := TileBuilder.seg_dist(segs, si, q)
				if d < best:
					best = d
					nm = roads[ri][0]
	return nm


## Are the front, bays and porches clear of road, pavement and path, and is the ground level enough?
static func _stands(h: House, rc: Array, rc_all: Array, foot: Dictionary) -> String:
	var reach: float = FIT[h.type].out
	for u: Array in h.units:
		var a: Vector2 = u[0]
		var b: Vector2 = u[1]
		for q: Vector2 in [a, (a + b) * 0.5, b]:
			var room := minf(_room(rc, foot, q + h.n * reach), _tar(rc_all, q + h.n * reach) - 0.3)
			if room < 0.05:
				if h.type != 1 or minf(_room(rc, foot, q + h.n * 0.15, PAVE_LEAST), _tar(rc_all, q + h.n * 0.15) - 0.3) < 0.05: return "no room at the front"
		var lo := INF
		var hi := -INF
		for q: Vector2 in [a, b, a - h.n * float(u[2]), b - h.n * float(u[2]), (a + b) * 0.5]:
			var y := Terrain.ground(q.x, q.y)
			lo = minf(lo, y)
			hi = maxf(hi, y)
		if hi - lo > SLOPE: return "steep"
	return ""


## Which houses stand against each other, side by side in one row.
static func _neighbours(fits: Array[House]) -> void:
	var at := {}
	for h in fits:
		h.on = [null, null]
		for s in 2:
			var q: Vector2 = h.units[0][0] if s == 0 else h.units[-1][1]
			var k := Vector2i(floori(q.x / 4.0), floori(q.y / 4.0))
			if not at.has(k): at[k] = []
			at[k].append([h, s, q])
	for h in fits:
		var q: Vector2 = h.units[-1][1]
		var best = null
		var bd := 0.9
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for o: Array in at.get(Vector2i(floori(q.x / 4.0) + dx, floori(q.y / 4.0) + dz), []):
					var b: House = o[0]
					if o[1] != 0 or b == h or b.type != h.type or b.n.dot(h.n) < 0.94: continue
					var v: Vector2 = o[2] - q
					if absf(v.dot(h.n)) > 2.5: continue
					var d := absf(v.dot(h.t))
					if d < bd:
						bd = d
						best = b
		if best != null and best.on[0] == null:
			h.on[1] = best
			best.on[0] = h


## Where today's drawing of each house is: its span among the tile's blocks, or the HouseKit model that stands on it. A block that was cut back
## from a road or a bank, left out or changed by a hand-made street is none of these, and so it is left alone.
static func _find(out: Dictionary, res: Dictionary, fits: Array[House]) -> void:
	var spans: PackedInt32Array = res.get("bspans", PackedInt32Array())
	var wv: PackedVector3Array = res.walls[0]
	var at := {}
	for s in range(0, spans.size(), 5):
		if spans[s + 2] <= spans[s + 1]: continue
		var p := wv[spans[s + 1]]
		var k := Vector2i(roundi(p.x * 10.0), roundi(p.z * 10.0))
		if not at.has(k): at[k] = []
		at[k].append(s)
	var inst: Array = (res.get("houses", {}) as Dictionary).get("inst", [])
	var kits := {}                     # number of the model -> the houses under it
	var keep: Array[House] = []
	for h in fits:
		var first: Vector2 = h.ring[0] if TileBuilder.area(h.ring) >= 0.0 else h.ring[-1]
		for s: int in at.get(Vector2i(roundi(first.x * 10.0), roundi(first.y * 10.0)), []):
			var there := {}
			for k in range(spans[s + 1], spans[s + 2]): there[Vector2i(roundi(wv[k].x * 10.0), roundi(wv[k].z * 10.0))] = true
			var whole := there.size() <= h.ring.size() * 3
			for q in h.ring: whole = whole and there.has(Vector2i(roundi(q.x * 10.0), roundi(q.y * 10.0)))
			if whole and not out.spans.has(s):
				h.span = s
				out.spans[s] = true
				break
		if h.span >= 0:
			keep.append(h)
			continue
		var on := -1
		for k in inst.size():
			var x: Transform3D = inst[k][1]
			if Vector2(x.origin.x - h.c.x, x.origin.z - h.c.y).length_squared() > 400.0: continue
			var q := x.affine_inverse() * Vector3(h.c.x, x.origin.y, h.c.y)
			var md: Dictionary = HouseKit.MODELS[inst[k][0]]
			if absf(q.x) < float(md.w) * 0.5 and q.z < 0.0 and q.z > -float(md.back): on = k
		if on < 0:
			_why(out, h, "drawn by other means")
			continue
		if not kits.has(on): kits[on] = []
		kits[on].append(h)
	for k: int in kits:
		var x: Transform3D = inst[k][1]
		var wide := x.basis.x.length() * float(HouseKit.MODELS[inst[k][0]].w)
		var got := 0.0
		for h: House in kits[k]: got += (h.units[-1][1] as Vector2).distance_to(h.units[0][0])
		if got < wide * 0.9 and (kits[k] as Array).all(func(h): return h.units.size() == 1):
			for h: House in kits[k]: _why(out, h, "its other half does not fit")
			continue
		out.kit[k] = true
		for h: House in kits[k]:
			h.kit = k
			if not keep.has(h): keep.append(h)
	out["fits"] = keep


## The list for HouseTypes: one entry a house, with its place, garden and neighbours.
static func _houses(out: Dictionary, fits: Array[House], rc: Array, rc_all: Array, foot: Dictionary, all: Dictionary) -> void:
	var done := {}
	for start in fits:
		if done.has(start): continue
		# the whole row, from its left end
		var a: House = start
		var guard := 0
		while a.on[0] != null and guard < 200 and a.on[0] != start:
			a = a.on[0]
			guard += 1
		var row: Array[House] = []
		while a != null and not done.has(a):
			done[a] = true
			row.append(a)
			a = a.on[1]
		_row(out, row, rc, rc_all, foot, all)


static func _row(out: Dictionary, row: Array[House], rc: Array, rc_all: Array, foot: Dictionary, all: Dictionary) -> void:
	var list: Array = []               # [House, unit]
	for h in row:
		for u: Array in h.units: list.append([h, u])
	# neighbours share their corner, so nothing shows between them
	for i in list.size() - 1:
		var p: Vector2 = list[i][1][1]
		var q: Vector2 = list[i + 1][1][0]
		var n: Vector2 = list[i][0].n
		if absf((q - p).dot(n)) < 0.35:
			var m := (p + q) * 0.5
			list[i][1][1] = m
			list[i + 1][1][0] = m
		else:
			var half: Vector2 = list[i][0].t * ((q - p).dot(list[i][0].t) * 0.5)
			list[i][1][1] = p + half
			list[i + 1][1][0] = q - half
	var type: int = row[0].type
	var name: float = floorf(list[0][1][0].x) * 0.37 + floorf(list[0][1][0].y) * 0.73
	var made: Array = []
	var tight := 0
	for i in list.size():
		var h: House = list[i][0]
		var u: Array = list[i][1]
		var l: Vector2 = u[0]
		var r: Vector2 = u[1]
		var size: Vector3 = HouseTypes.SIZE[type]
		var x := (r - l) / size.x
		var n := Vector2(-x.y, x.x).normalized()
		if n.dot(h.n) < 0.0: n = -n
		var mid := (l + r) * 0.5
		# the ground: the house stands on what is in front of its door, no higher than its walls reach down behind
		var lo := INF
		for q: Vector2 in [l, r, l - n * float(u[2]), r - n * float(u[2])]: lo = minf(lo, Terrain.ground(q.x, q.y))
		var front := mid + n * 0.4
		var y := maxf(Terrain.ground(front.x, front.y), maxf(Terrain.ground(l.x, l.y), Terrain.ground(r.x, r.y)) - 0.30)
		var fit: Dictionary = FIT[type]
		var sy := clampf((h.g + h.top - y) / float(fit.ridge), TALL_TO.x, TALL_TO.y)
		var e := {"at": Transform3D(Basis(Vector3(x.x, 0, x.y), Vector3(0, sy, 0), Vector3(n.x, 0, n.y) * float(u[2]) / size.z), Vector3(mid.x, y, mid.y)), "type": type, "row": name}
		e["left"] = i == 0
		e["right"] = i == list.size() - 1
		if type < 3:                   # another building right against the free side: its wall would cover the small windows there
			for s: String in ["left", "right"]:
				if not e[s]: continue
				var side: Vector2 = l - x.normalized() * 0.12 if s == "left" else r + x.normalized() * 0.12
				for back: float in [3.3, 5.6]:
					if _inside(all, side - n * (back * float(u[2]) / size.z), h.i): e[s] = false
		if type == 3: e["flip"] = i % 2 == 0      # doors on the outer sides, chimneys together
		elif type > 3: e["flip"] = i == 0 if list.size() > 1 and (i == 0 or i == list.size() - 1) else (HouseTypes.h(floorf(mid.x), floorf(mid.y)) < 0.5 if list.size() == 1 else i % 2 == 1)
		else: e["flip"] = i % 2 == 1
		if type == 3:
			e["row"] = name + 0.5 + float(i / 2)
			e["left"] = false
			e["right"] = false
		_garden(e, l, r, n, h.i, rc, rc_all, foot, all)
		if type == 1:
			for q: Vector2 in [l, mid, r]:
				if minf(_room(rc, foot, q + n * 0.75), _tar(rc_all, q + n * 0.75) - 0.3) < 0.05: e["tight"] = true
			if e.has("tight"): tight += 1
		e["low"] = lo
		e["wings"] = u[3]
		e["width"] = l.distance_to(r)
		e["depth"] = float(u[2])
		e["n"] = n
		e["block"] = h.i
		made.append(e)
	if type == 1:                      # no room for a bay window: the small terrace straight on the pavement
		for e: Dictionary in made:
			if e.has("tight") or tight * 2 > made.size():
				e["type"] = 2
				e["garden"] = 0.0
	for e: Dictionary in made: e["square"] = _square(made, e)
	for e: Dictionary in made: out.houses.append(e)
	for h in row: out.blocks.append(h)
	var st: String = row[0].street
	if not out.streets.has(st): out.streets[st] = [0, type]
	out.streets[st][0] += made.size()


## The squares go by the first house of an outline, so today's block and the models that take its place change over together.
static func _square(made: Array, e: Dictionary) -> Vector3:
	for o: Dictionary in made:
		if o.block == e.block: return o.at.origin
	return e.at.origin


## How far the front garden reaches: to the back of the pavement or to a path, along the whole front; none where nothing ends it or something stands in it.
static func _garden(e: Dictionary, l: Vector2, r: Vector2, n: Vector2, me: int, rc: Array, rc_all: Array, foot: Dictionary, all: Dictionary) -> void:
	var g := 0.0
	var met := false
	var s := 0.5
	var clear := [0.0, 0.0, 0.0]       # so far out nothing can come nearer than the limit: the room shrinks no faster than one walks
	while s <= GARDEN_MOST and not met:
		for i in 3:
			var q := l.lerp(r, i * 0.5) + n * s
			if s >= clear[i]:
				var room := minf(_room(rc, foot, q), _tar(rc_all, q) - 0.2)
				if room < 0.12:
					met = true
					break
				clear[i] = s + minf(room - 0.12, 6.0)
			if _inside(all, q, me):
				e["garden"] = 0.0
				return
		if not met: g = s
		s += 0.25
	e["garden"] = g if met and g > 0.9 else 0.0
	if e["garden"] <= 0.0: return
	var o: Vector3 = e["at"].origin
	var a := l + n * g
	var b := r + n * g
	var ya := Terrain.ground(a.x, a.y)
	var yb := Terrain.ground(b.x, b.y)
	e["fall"] = (ya + yb) * 0.5 - o.y
	e["tilt"] = (yb - ya) / l.distance_to(r)
	if absf(e["fall"]) > 0.22 * g + 0.25 or absf(e["tilt"]) > 0.16:
		e["garden"] = 0.0
		e.erase("fall")
		e.erase("tilt")


## Every path and drive on the ground as it is drawn (2.8): it was one flat strip as far as the garden goes, so the grass lay over it where the ground
## rose between, and it ended in a step or on the grass before the pavement.
static func _paths(out: Dictionary, key: String, all: Dictionary) -> void:
	var ij := key.split("_")
	Terrain._mutex.lock()
	var d = Terrain._drawn.get(Vector2i(int(ij[0]), int(ij[1])))
	Terrain._mutex.unlock()
	if d == null: return
	for e: Dictionary in out.houses:
		var x := HouseTypes.path_span(e)
		if x != Vector2.ZERO: _path(e, x, d, all)


## The height of the ground of this tile, and a little beyond its edge.
static func _lie(d: TileBuilder.Drawn, q: Vector2) -> float:
	return d.edge_height(q)


## Does q lie on a road, its pavement or a path, as they are drawn?
static func _paved(d: TileBuilder.Drawn, q: Vector2) -> bool:
	var ix := d.index
	var cell = ix.close.get(Vector2i(floori(q.x / TileBuilder.VergeIndex.CELL), floori(q.y / TileBuilder.VergeIndex.CELL)))
	if cell == null: return false
	var c: PackedFloat32Array = cell
	for k in range(0, c.size(), 6):
		if q.x < c[k] or q.x > c[k + 1] or q.y < c[k + 2] or q.y > c[k + 3]: continue
		var o := int(c[k + 4])
		var p := q - Vector2(ix.row[o], ix.row[o + 1])
		var v := Vector2(ix.row[o + 2], ix.row[o + 3])
		var side := ix.row[o + 6 if v.cross(p) > 0.0 else o + 5]
		if (p - v * clampf(p.dot(v) * ix.row[o + 4], 0.0, 1.0)).length_squared() <= side * side: return true
	return false


const ON := 0.02                       # m the ground may stand over a piece's own height: its top lies 4.5 cm over that
const OFF := 0.06                      # ... and a piece over the ground
const LIP := 0.03                      # so much lower at the pavement: the edge there is 1.5 cm
const MOST := 1.0                      # the far edge of a path runs at most 45 degrees across it
const BEYOND := 6.0                    # m a path goes on over the grass to reach the pavement


## e["path"]: joints (metres out from the front, height over the house's own), lean across, skew of the far edge along the pavement, mid (the x they turn about).
static func _path(e: Dictionary, x: Vector2, d: TileBuilder.Drawn, all: Dictionary) -> void:
	var o3: Vector3 = e.at.origin
	var o := Vector2(o3.x, o3.z)
	var n: Vector2 = e.n
	var t := Vector2(e.at.basis.x.x, e.at.basis.x.z).normalized()
	var g: float = e.garden
	# where it meets the pavement, at both its edges
	var ends := [NAN, NAN]
	for i in 2:
		var from: Vector2 = o + t * x[i]
		var z := maxf(g - 1.0, 0.6)
		while z < g + BEYOND:
			var q := from + n * z
			if _paved(d, q):
				ends[i] = z
				break
			if _inside(all, q, e.block): break
			z += 0.1
	var to := g
	var skew := 0.0
	var met := not is_nan(ends[0]) or not is_nan(ends[1])
	if is_nan(ends[0]): ends[0] = ends[1] + (x.y - x.x) * MOST      # (both unknown: not met)
	if is_nan(ends[1]): ends[1] = ends[0] + (x.y - x.x) * MOST
	if met:
		skew = clampf((ends[1] - ends[0]) / (x.y - x.x), -MOST, MOST)
		to = maxf((ends[0] + ends[1]) * 0.5, maxf(ends[0] + skew * (x.y - x.x) * 0.5, ends[1] - skew * (x.y - x.x) * 0.5)) + 0.04
	var mid := (x.x + x.y) * 0.5
	var start := -absf(skew) * (x.y - x.x) * 0.5
	# the ground under both edges and the middle, and how it leans
	var many := maxi(2, ceili(to / 0.7)) + 1
	var h := PackedFloat32Array()
	var lean := 0.0
	var xs := PackedFloat32Array([x.x, mid, x.y])
	for i in many:
		var z := lerpf(0.0, to, float(i) / (many - 1))
		for k in 3: h.append(_lie(d, o + t * xs[k] + n * (z + skew * (xs[k] - mid))) - o3.y)
		lean += (h[i * 3 + 2] - h[i * 3]) / (x.y - x.x) * (1.0 if i < many - 1 else many * 0.5)      # the far end counts most: there it meets the pavement
	lean = clampf(lean / (many * 1.5 - 1.0), -0.16, 0.16)
	var need := PackedFloat32Array()
	for i in many:
		var y := -INF
		for k in 3: y = maxf(y, h[i * 3 + k] - lean * (xs[k] - mid))
		need.append(y)
	need[0] = maxf(need[0], 0.0)       # level with the house's own floor at the door
	need[many - 1] -= LIP
	# joints where one straight piece would leave the ground or go under it
	var at := [0, many - 1]
	while at.size() < 7:
		var worst := 0.0
		var where := -1
		for a in at.size() - 1:
			for i in range(at[a] + 1, at[a + 1]):
				var line := lerpf(need[at[a]], need[at[a + 1]], float(i - at[a]) / (at[a + 1] - at[a]))
				var off := maxf((need[i] - line) / ON, (line - need[i]) / OFF)
				if off > maxf(worst, 1.0):
					worst = off
					where = i
		if where < 0: break
		at.append(where)
		at.sort()
	var joints := PackedVector2Array()
	for i: int in at: joints.append(Vector2(start if i == 0 else to * i / (many - 1), need[i]))
	e["path"] = {"joints": joints, "lean": lean, "skew": skew, "mid": mid}


# ---------- into the tile ----------

const CELL := 62.5                     # today's blocks near the player: four to a 250 m block of main.gd
const SUB := 31.25                     # the models


static func apply(res: Dictionary, data, key: String) -> void:
	if key == "global" or not (data is Array) or streets.is_empty() or not res.has("bspans"): return
	var t0 := Time.get_ticks_usec()
	var p := plan(res, data, key)
	if (p.houses as Array).is_empty(): return
	p["plan_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	# today's drawing of them goes (the solid blocks stay in res.walls)
	var spans: PackedInt32Array = res.bspans
	var rest := PackedInt32Array()
	for s in range(0, spans.size(), 5):
		if not p.spans.has(s): rest.append_array(spans.slice(s, s + 5))
	if rest.is_empty(): rest = PackedInt32Array([0, 0, 0, 0, 0])      # an empty list would mean "all of it" to main.gd
	p["old"] = spans
	res["bspans"] = rest
	if not p.kit.is_empty():
		var hk: Dictionary = (res.houses as Dictionary).duplicate()
		var inst := []
		for k in (hk.inst as Array).size():
			if not p.kit.has(k): inst.append(hk.inst[k])
		hk["inst"] = inst
		res["houses"] = hk
	_clear_detail(res, p)
	var solid := PackedVector3Array()
	for e: Dictionary in p.houses: solid.append_array(HouseTypes.solid(e))
	res["col"] = (res.col as PackedVector3Array) + solid
	p["solid"] = solid.size() / 3
	p["cells"] = _pack(p.houses)
	p["ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	res["types"] = p


## Is there one whole box of Solid.block() at i: 36 corners of one colour, first side against second, bottom, top, third against fourth?
static func _is_block(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, i: int) -> bool:
	return i + 36 <= v.size() and c[i] == c[i + 35] and n[i + 12].y < -0.99 and n[i + 18].y > 0.99 and absf(n[i].y) < 0.01 and n[i].dot(n[i + 6]) < -0.99 and n[i + 24].dot(n[i + 30]) < -0.99


## Takes the painted doors, steps and chimneys of the old blocks, and the hedges and low walls on the new gardens, out of the tile's small parts.
## The old ones stood 2.15 m from the kerb, so where a footway runs behind the pavement they are up to 2 m before the new garden.
## A box goes whole or stays whole, by its middle: a hedge runs on over the line between two houses, and Greenery.garden_hedges() knows it by its 36 corners.
static func _clear_detail(res: Dictionary, p: Dictionary) -> void:
	var v: PackedVector3Array = res.detail[0]
	var vn: PackedVector3Array = res.detail[1]
	var vc: PackedColorArray = res.detail[2]
	var boxes := {}                    # 8 m square -> [[to its own directions, x half, z from, z to, y from, y to, garden?], ...]
	for e: Dictionary in p.houses:
		var at: Transform3D = e.at
		var flat := Transform3D(Basis(at.basis.x.normalized(), Vector3.UP, at.basis.z.normalized()), at.origin).affine_inverse()
		var w: float = e.width * 0.5
		for b: Array in ([[w + 0.12, -float(e.depth) - 9.0 if not (e.wings as Array).is_empty() else -float(e.depth) - 0.7, 0.72, -6.0, 14.0]] + [[w + (0.6 if e.left or e.right or e.type == 3 else 0.0), float(e.garden) - 1.6 if e.garden > 0.0 else 0.3, float(e.garden) + 2.4, -2.5, 2.6]]):
			var ring := PackedVector2Array()
			for q: Vector3 in [Vector3(-b[0], 0, b[1]), Vector3(b[0], 0, b[1]), Vector3(b[0], 0, b[2]), Vector3(-b[0], 0, b[2])]:
				var z := flat.affine_inverse() * q
				ring.append(Vector2(z.x, z.z))
			_put(boxes, _cells(ring, 8.0), [flat, b[0], b[1], b[2], b[3], b[4], b[3] > -4.0])
	var keep := PackedInt32Array()
	var from := 0
	var i := 0
	var size := v.size()
	while i < size:
		var whole := _is_block(v, vn, vc, i)
		var step := 36 if whole else 3
		var a := v[i]
		var wide := 0.0
		if whole:                      # its first two sides hold all eight corners
			a = Vector3.ZERO
			for k in 12: a += v[i + k] - v[i]
			a = v[i] + a / 12.0
			wide = absf((v[i + 6] - v[i]).dot(vn[i]))
		var gone := false
		for b: Array in boxes.get(Vector2i(floori(a.x / 8.0), floori(a.z / 8.0)), []):
			if b[6]:                   # on the garden: only the pieces of TileBuilder._garden_fronts(), 2.02 m, and their copings, 2.06 m
				gone = whole and absf(wide - 2.04) < 0.03 and _in_box(b, a)
			elif whole and maxf(wide, absf((v[i + 30] - v[i + 24]).dot(vn[i + 24]))) < 1.4:      # door, step, chimney, pot
				gone = _in_box(b, a)
			else:
				gone = true
				for k in (12 if whole else 3):
					if not _in_box(b, v[i + k]):
						gone = false
						break
			if gone: break
		if gone:
			if i > from: keep.append_array([from, i])
			from = i + step
		i += step
	if from == 0: return
	if size > from: keep.append_array([from, size])
	var n2 := PackedVector3Array()
	var v2 := PackedVector3Array()
	var c2 := PackedColorArray()
	for k in range(0, keep.size(), 2):
		v2.append_array(v.slice(keep[k], keep[k + 1]))
		n2.append_array(vn.slice(keep[k], keep[k + 1]))
		c2.append_array(vc.slice(keep[k], keep[k + 1]))
	var d: Array = (res.detail as Array).duplicate()
	d[0] = v2
	d[1] = n2
	d[2] = c2
	res["detail"] = d
	p["cleared"] = (size - v2.size()) / 3


static func _in_box(b: Array, p: Vector3) -> bool:
	var q: Vector3 = b[0] * p
	return absf(q.x) <= b[1] and q.z >= b[2] and q.z <= b[3] and q.y >= b[4] and q.y <= b[5]


static func _add_row(to: PackedFloat32Array, t: Transform3D, c: Color) -> PackedFloat32Array:
	var b := t.basis
	to.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z, c.r, c.g, c.b, c.a]))
	return to


## The rows of every part, ready for the graphics card, by square of 31.25 m: {square: [box, {part: rows} near, {part: rows} middle]}. Relative to the tile's corner.
static func _pack(houses: Array) -> Dictionary:
	var out := {}
	for e: Dictionary in houses:
		var o: Vector3 = e.at.origin
		var k := Vector2i(floori(e.square.x / SUB), floori(e.square.z / SUB))
		if not out.has(k): out[k] = [AABB(o, Vector3.ZERO), {}, {}]
		var c: Array = out[k]
		c[0] = (c[0] as AABB).merge(AABB(o - Vector3(5, 1, 5), Vector3(10, 10, 10))).merge(AABB(e.at * Vector3(0, 0, -10), Vector3.ZERO))
		var ps := HouseTypes.pieces(e)
		for q: Array in ps[0]:
			var to: Dictionary = c[1 + int(q[2])]
			if not to.has(q[0]): to[q[0]] = PackedFloat32Array()
			to[q[0]] = _add_row(to[q[0]], q[1], ps[1])
	return out


# ---------- nodes ----------

const FAR_FROM := 1000.0               # ... and all of the tile's as one mesh from here, as main.gd's BuildingsFar (FAR_BEGIN)
const BLOCK_FROM := 480.0              # today's blocks by 250 m squares from here, measured to their middle (main.gd: the same squares)


static func _mesh(v: Array, wall: bool, mat: Material) -> ArrayMesh:
	return TileBuilder.array_mesh(v[0], v[1], v[2], v[3] if wall else PackedVector2Array(), mat)


## Adds the drawing nodes of a tile's houses to its node. Runs on the tile's worker; nothing is in the tree yet.
static func nodes(node: Node3D, res: Dictionary, wall_mat: Material, tiles_mat: Material, pace: Callable) -> void:
	var p: Dictionary = res.get("types", {})
	if p.is_empty(): return
	var w: Array = res.walls
	var r: Array = res.roofs
	var by := {}                       # number of the outline -> its first house
	for e: Dictionary in p.houses:
		if not by.has(e.block): by[e.block] = e
	# today's blocks of these houses, in the colours of the new ones, sorted by 62.5 m squares
	var cells := {}                    # square -> [walls [v, n, c, uv], roofs [v, n, c], extra walls, extra roofs]
	var edge := {}                     # square -> the box round its houses
	var fresh := func() -> Array: return [[PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()], [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]]
	for h: House in p.blocks:
		var e: Dictionary = by[h.i]
		var k := Vector2i(floori(e.square.x / CELL), floori(e.square.z / CELL))
		if not cells.has(k): cells[k] = fresh.call() + [TileBuilder.Solid.new(), TileBuilder.Solid.new()]
		var c: Array = cells[k]
		var col := HouseTypes.colours(HouseTypes.look(e).custom)
		if h.span >= 0:
			var s: PackedInt32Array = p.old
			var a := s[h.span + 1]
			var b := s[h.span + 2]
			c[0][0].append_array((w[0] as PackedVector3Array).slice(a, b))
			c[0][1].append_array((w[1] as PackedVector3Array).slice(a, b))
			c[0][3].append_array((w[3] as PackedVector2Array).slice(a, b))
			var paint := PackedColorArray()
			paint.resize(b - a)
			paint.fill(col[0])
			c[0][2].append_array(paint)
			a = s[h.span + 3]
			b = s[h.span + 4]
			c[1][0].append_array((r[0] as PackedVector3Array).slice(a, b))
			c[1][1].append_array((r[1] as PackedVector3Array).slice(a, b))
			paint = PackedColorArray()
			paint.resize(b - a)
			paint.fill(col[1])
			c[1][2].append_array(paint)
		else:
			_plain(h, e, c, col)
	for e: Dictionary in p.houses:
		var k := Vector2i(floori(e.square.x / CELL), floori(e.square.z / CELL))
		var o: Vector3 = e.at.origin
		var box := AABB(o - Vector3(6, 1, 6), Vector3(12, 10, 12))
		edge[k] = (edge[k] as AABB).merge(box) if edge.has(k) else box
		_extras(e, cells[k][2], cells[k][3])
	pace.call()
	var field := HouseField.new()
	field.name = "TypeField"
	var holder := Node3D.new()
	holder.name = "TypeCells"
	var blocks := {}                   # 250 m square -> the walls and roofs of its cells
	for k: Vector2i in cells:
		var b := Vector2i(floori(k.x / 4.0), floori(k.y / 4.0))
		if not blocks.has(b): blocks[b] = fresh.call()
		for part in 2:
			for j in (cells[k][part] as Array).size(): blocks[b][part][j].append_array(cells[k][part][j])
	# far off: all of them in one mesh of two surfaces in place of the squares. In a holder of its own, not straight under the tile: the wet
	# mirror of the rain pack copies every wall mesh it finds there, and only knows BuildingsFar as one to leave out.
	var far := false
	if blocks.size() > 1:
		var sum: Array = fresh.call()
		for b: Vector2i in blocks:
			for part in 2:
				for j in (sum[part] as Array).size(): sum[part][j].append_array(blocks[b][part][j])
		var mi := _pair(sum[0], sum[1], wall_mat, tiles_mat)
		if mi != null:
			far = true
			mi.name = "TypesFar"
			mi.visibility_range_begin = FAR_FROM
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var up := Node3D.new()
			up.name = "TypeFar"
			up.add_child(mi)
			node.add_child(up)
			pace.call()
	for b: Vector2i in blocks:
		var box := AABB()
		var pair := []
		for part in 2:
			var arr: Array = blocks[b][part]
			if (arr[0] as PackedVector3Array).is_empty(): continue
			var mi := MeshInstance3D.new()
			mi.name = "Types%s_%d_%d" % [["Walls", "Roofs"][part], b.x, b.y]
			mi.mesh = _mesh(arr, part == 0, [wall_mat, tiles_mat][part])
			box = mi.mesh.get_aabb() if pair.is_empty() else box.merge(mi.mesh.get_aabb())
			pair.append(mi)
			node.add_child(mi)
		for mi: MeshInstance3D in pair:
			mi.custom_aabb = box       # one box: both come and go together
			mi.visibility_range_begin = BLOCK_FROM
			if far: mi.visibility_parent = NodePath("../TypeFar/TypesFar")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pace.call()
	for k: Vector2i in cells:
		var b := Vector2i(floori(k.x / 4.0), floori(k.y / 4.0))
		var up := NodePath("../../TypesWalls_%d_%d" % [b.x, b.y])
		var c: Array = cells[k]
		var today := _pair(c[0], c[1], wall_mat, tiles_mat)
		var extra := _pair([c[2].v, c[2].n, c[2].c, c[2].uv], [c[3].v, c[3].n, c[3].c], wall_mat, tiles_mat)
		for mi: MeshInstance3D in [today, extra]:
			if mi == null: continue
			mi.visibility_parent = up
			holder.add_child(mi)
		if today != null: today.name = "Today_%d_%d" % [k.x, k.y]
		if extra != null:
			extra.name = "Extra_%d_%d" % [k.x, k.y]
			extra.visible = false
		field.cells[k] = [edge[k], today, extra, false]
	node.add_child(holder)
	field.fill(p.cells)
	node.add_child(field)
	p.erase("cells")
	p.erase("old")


static func _pair(walls: Array, roofs: Array, wall_mat: Material, tiles_mat: Material) -> MeshInstance3D:
	if (walls[0] as PackedVector3Array).is_empty() and (roofs[0] as PackedVector3Array).is_empty(): return null
	var m := ArrayMesh.new()
	for part in 2:
		var a: Array = [walls, roofs][part]
		if (a[0] as PackedVector3Array).is_empty(): continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = a[0]
		arr[Mesh.ARRAY_NORMAL] = a[1]
		arr[Mesh.ARRAY_COLOR] = a[2]
		if part == 0: arr[Mesh.ARRAY_TEX_UV] = a[3]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(m.get_surface_count() - 1, [wall_mat, tiles_mat][part])
	var mi := MeshInstance3D.new()
	mi.mesh = m
	return mi


static func _prism(ring_in: PackedVector2Array, from: float, eave: float, rise: float, walls: TileBuilder.Solid, roofs: TileBuilder.Solid, wc: Color, rc: Color) -> void:
	var ring := ring_in.duplicate()
	var a0 := TileBuilder.area(ring)
	if a0 < 0.0: ring.reverse()
	var u := 0.0
	var floors := maxf(1.0, roundf((eave - from) / 3.1))
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var long := a.distance_to(b)
		if long < 0.05: continue
		var nn := Vector3((b.y - a.y) / long, 0, -(b.x - a.x) / long)
		var u1 := u + maxf(1.0, roundf(long / 3.2)) if long > 2.0 else u + 0.1
		var p := [Vector3(a.x, from, a.y), Vector3(b.x, from, b.y), Vector3(b.x, eave, b.y), Vector3(a.x, eave, a.y)]
		walls.tri_uv(p[0], p[1], p[2], Vector2(u, 0), Vector2(u1, 0), Vector2(u1, floors), nn, wc)
		walls.tri_uv(p[0], p[2], p[3], Vector2(u, 0), Vector2(u1, floors), Vector2(u, floors), nn, wc)
		u = ceilf(u1)
	if not TileBuilder._gable(ring, absf(a0), eave, rise, false, wc, rc, walls, roofs):
		var idx := Geometry2D.triangulate_polygon(ring)
		for i in range(0, idx.size(), 3):
			var q := [ring[idx[i]], ring[idx[i + 1]], ring[idx[i + 2]]]
			roofs.tri(Vector3(q[0].x, eave, q[0].y), Vector3(q[1].x, eave, q[1].y), Vector3(q[2].x, eave, q[2].y), Vector3.UP, rc)


## A house that HouseKit drew has no block among today's: a plain one for the distance.
static func _plain(h: House, e: Dictionary, c: Array, col: Array) -> void:
	var walls := TileBuilder.Solid.new()
	var roofs := TileBuilder.Solid.new()
	var ring := PackedVector2Array()
	for u: Array in h.units: ring.append(u[0])
	ring.append(h.units[-1][1])
	for k in range(h.units.size() - 1, -1, -1):
		ring.append((h.units[k][1] as Vector2) - h.n * float(h.units[k][2]))
	ring.append((h.units[0][0] as Vector2) - h.n * float(h.units[0][2]))
	var sy: float = e.at.basis.y.y
	var o: Vector3 = e.at.origin
	var ridge: float = float(FIT[e.type].ridge) * sy
	var eave: float = float(FIT[e.type].eave) * sy
	_prism(ring, o.y - 0.5, o.y + eave, ridge - eave, walls, roofs, col[0], col[1])
	c[0][0].append_array(walls.v); c[0][1].append_array(walls.n); c[0][2].append_array(walls.c); c[0][3].append_array(walls.uv)
	c[1][0].append_array(roofs.v); c[1][1].append_array(roofs.n); c[1][2].append_array(roofs.c)


## What the model has not: the back wing of an outline that reaches further back, and a footing where the ground falls away.
static func _extras(e: Dictionary, walls: TileBuilder.Solid, roofs: TileBuilder.Solid) -> void:
	var col := HouseTypes.colours(HouseTypes.look(e).custom)
	var at: Transform3D = e.at
	var sy := at.basis.y.y
	var eave: float = float(FIT[e.type].eave) * sy
	for ring: PackedVector2Array in e.wings:
		var lo: float = e.low
		for q in ring: lo = minf(lo, Terrain.ground(q.x, q.y))
		_prism(ring, minf(lo - 0.2, at.origin.y - 0.4), at.origin.y + eave - 0.9, 0.0, walls, roofs, col[0], col[1])
	if e.low < at.origin.y - 0.55 * sy:
		var w: float = e.width * 0.5
		var x := at.basis.x.normalized()
		var z := at.basis.z.normalized()
		var plain := Vector2(0.05, 0.05)
		var p := [at.origin - x * w, at.origin + x * w, at.origin + x * w - z * float(e.depth), at.origin - x * w - z * float(e.depth)]
		for i in 4:
			var a: Vector3 = p[i]
			var b: Vector3 = p[(i + 1) % 4]
			var nn: Vector3 = [z, x, -z, -x][i]
			var y0: float = e.low - 0.3
			var y1 := at.origin.y - 0.55 * sy
			var q := [Vector3(a.x, y0, a.z), Vector3(b.x, y0, b.z), Vector3(b.x, y1, b.z), Vector3(a.x, y1, a.z)]
			walls.tri_uv(q[0], q[1], q[2], plain, plain, plain, nn, col[0])
			walls.tri_uv(q[0], q[2], q[3], plain, plain, plain, nn, col[0])


static func quality(g: Node) -> void:
	HouseField.preset = clampi(g.quality, 0, 3)
	HouseField.stamp += 1
	_simple()


static func _simple() -> void:
	if HouseTypes.wall_mat == null: return
	for m: ShaderMaterial in [HouseTypes.wall_mat, HouseTypes.trim_mat]: m.set_shader_parameter("simple", HouseField.preset == 0)


## For warmup.gd: one of each kind of part, so that the first street of them compiles nothing.
static func samples(parent: Node) -> void:
	for part: String in ["body", "door_0", "mid_0", "s_body_0", "d_body", "c_body_0", "e_body", "e_mid_00", "e_door_0"]:
		if not HouseTypes._m.has(part): continue
		var mi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = HouseTypes._m[part]
		mm.instance_count = 1
		mi.multimesh = mm
		parent.add_child(mi)
