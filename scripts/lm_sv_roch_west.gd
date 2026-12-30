class_name LmSvRochWest
## The west half of Rochester High Street corrected against a Street View survey (Dec 2026; looked at only, nothing copied):
## the brick terrace, three gabled houses, hotel with its open carriage way, bar and stone front, the Royal Crown and the
## Esplanade block with the white house and the red mews beside it, the corner pub, the Guildhall, the brick gable and the
## bus shelters on Corporation Street, the railway wall, and the street and yard pieces round them.
## Models: tools/blender/lm_sv_west_fronts.py, _ends.py, _guildhall.py and _parts.py (assets/models/sw_*.glb).
##
## HOW IT JOINS
##   main.gd, _job(), straight after LmRochD.apply(...):
##       LmSvRochWest.apply(res, data if data is Array else [], key)
##   landmark_sets.gd: LmSvRochWest.SKIP in the list of skipped(); in factories(), after LmRochD's line:
##       out.append_array(LmSvRochWest.factories(key))
##   lm_roch_a.gd factories(): only `func(): return _rail_girder(),` stays (this file draws the other five)
##   lm_roch_b.gd MODELS: only the "rb_guild" entry stays (this file draws the rest)
##   and `--import` for the sw_*.glb files.
##
## Outlines, materials, night glass and the way pieces are placed are those of LmRochA, LmRochB and LmRochD.

## First point of each mapped outline these models replace. All but the last two are in LmRochA.SKIP and LmRochB.SKIP as well.
const SKIP: Array[Vector2] = [
	Vector2(-1958.6, -145.7),   # the Royal Crown and the block behind it: both outlines start here
	Vector2(-1890.1, -128.5),   # corner pub
	Vector2(-1933.1, -136.1), Vector2(-1924.4, -126.3), Vector2(-1936.4, -115.8),      # brick terrace
	Vector2(-1921.0, -122.4), Vector2(-1915.8, -120.4), Vector2(-1913.6, -116.8),      # gabled houses
	Vector2(-1911.3, -113.2),   # Royal Victoria and Bull Hotel
	Vector2(-1898.1, -93.0),    # bar
	Vector2(-1900.9, -117.8),   # stone front
	Vector2(-1825.6, -96.9),    # yard building behind the bookshop: a windowless gable on Corporation Street
	Vector2(-1866.2, -147.3),   # a bus shelter that the map calls a building
]
## Outlines the map does not have: the white house on the river side beside the Esplanade block, and the yard gable, which
## reaches the bookshop's corner.
const VILLA := [-1961.3, -131.5, -1972.3, -121.6, -1965.9, -114.5, -1954.9, -124.4]
const GABLE := [-1822.3, -93.6, -1831.6, -99.8, -1852.7, -89.6, -1850.5, -78.7]
const TILE := "-2_-1"

## The hotel's carriage way, metres along its front from the left: clear from HOTEL_A to HOTEL_B at the street, to HOTEL_C
## behind the front rooms, right through to the yard.
const HOTEL_A := 6.54
const HOTEL_B := 12.04
const HOTEL_C := 10.3


## Pieces standing exactly at x, z and facing x, z, stretched along their length: as LmRochD.PLACES "at".
const PLACES := [
	["sw_gate", "at", -1893.92, -107.41, -0.904, 0.427, 1.0],
	# museum yard on Corporation Street: two large evergreens behind the railings
	["sw_yard_gate", "at", -1849.7, -106.75, 0.314, -0.95, 1.0],
	["sw_evergreen", "at", -1844.6, -102.9, 0.4, -0.9, 1.25],
	["sw_evergreen", "at", -1857.6, -106.4, -0.8, 0.5, 1.4],
	["sw_yard_wall", "at", -1863.46, -102.4, 0.851, -0.524, 1.0],
	# the two bus shelters of Corporation Street
	["bus_shelter", "at", -1864.3, -146.0, -0.41, 0.912, 1.0],
	["bus_shelter", "at", -1824.3, -98.0, 0.555, -0.832, 1.0],
	["sw_board_gate", "at", -1879.4, -119.4, 0.2, -0.98, 1.0],
	# forecourt of the first shops, and before the Royal Crown
	["sw_tree", "at", -1922.6, -132.2, 1.0, 0.0, 1.0],
	["sw_tree", "at", -1928.2, -135.4, -0.3, 1.0, 1.15],
	["sw_cycle", "at", -1926.3, -139.0, 0.745, -0.667, 1.0],
	["sw_bins", "at", -1922.4, -134.9, 0.745, -0.667, 1.0],
	["bench", "at", -1926.2, -135.4, 0.745, -0.667, 1.0],
	["bench", "at", -1919.6, -128.4, 0.745, -0.667, 1.0],
	["sw_tub", "at", -1939.4, -146.1, 0.78, -0.62, 1.0],                               # wooden tubs, clear of the pub's black door
	["sw_tub", "at", -1944.1, -152.0, 0.78, -0.62, 1.0],
	["rs_cafe_set:#5a4632", "at", -1937.5, -144.6, 0.78, -0.62, 1.0],
	["rs_cafe_set:#5a4632", "at", -1942.5, -151.2, 0.78, -0.62, 1.0],
	["bench", "at", -1943.2, -153.9, 0.72, -0.69, 1.0],
	["bench", "at", -1944.9, -155.5, 0.72, -0.69, 1.0],
]

## Fences made of one piece repeated: model, length of the piece, closed gaps [centre x, z, width], then the line.
const RUNS := [
	["sw_yard_rail", 2.4, [-1849.7, -106.75, 4.2], [-1868.6, -113.0, -1849.7, -106.75, -1839.0, -103.1]],
	["sw_handrail", 2.0, [], [-1951.6, -206.6, -1947.0, -202.4, -1942.1, -197.7, -1937.0, -193.1, -1933.5, -189.9, -1928.7, -185.6, -1925.4, -182.7, -1922.0, -179.7]],
	["sw_palisade", 2.4, [], [-1945.5, -203.4, -1940.5, -198.6, -1935.4, -194.0, -1930.6, -189.6, -1926.6, -186.1, -1923.0, -182.8]],
]

## Taken away from LmRochD's list: its short railings (the gate stands there), the lanterns the real walls do not have, and
## the two benches across the Royal Crown's door.
const DROP := {
	"bench": [Vector2(-1942.0, -148.4), Vector2(-1939.6, -145.3)],
	"rs_railings": [Vector2(-1893.92, -107.41), Vector2(-1889.5, -109.9)],
	"rs_lantern_wall": [Vector2(-1905.71, -104.65), Vector2(-1900.64, -96.88), Vector2(-1892.1, -101.85)],
}

## Solid boxes of the pieces: [centre along, up, out; size]. Kerb-side railings and the palisade are looked at, not run into.
const SOLID := {
	"sw_gate": [[Vector3(-2.08, 1.0, 0), Vector3(1.44, 2.0, 0.12)], [Vector3(2.08, 1.0, 0), Vector3(1.44, 2.0, 0.12)],
		[Vector3(-1.17, 1.0, -0.28), Vector3(0.32, 2.0, 0.56)], [Vector3(1.17, 1.0, -0.28), Vector3(0.32, 2.0, 0.56)],
		[Vector3(-0.87, 1.0, -0.84), Vector3(0.32, 2.0, 0.56)], [Vector3(0.87, 1.0, -0.84), Vector3(0.32, 2.0, 0.56)]],
	"sw_yard_wall": [[Vector3(0, 2.5, 0.9), Vector3(8.6, 6.0, 1.8)], [Vector3(0, 2.5, 2.3), Vector3(5.2, 6.0, 1.4)]],
	"bus_shelter": [[Vector3(0, 1.2, -1.35), Vector3(3.2, 2.4, 0.08)]],
	"sw_yard_rail": [[Vector3(0, 0.9, 0), Vector3(2.4, 1.8, 0.14)]],
	"sw_yard_gate": [[Vector3(0, 1.0, 0), Vector3(4.2, 2.0, 0.2)]],
	"sw_board_gate": [[Vector3(0, 1.0, 0), Vector3(2.6, 2.0, 0.1)]],
	"sw_handrail": [[Vector3(0, 0.4, 0), Vector3(2.0, 1.5, 0.3)]],
	"sw_evergreen": [[Vector3(0, 1.5, 0), Vector3(0.7, 3.0, 0.7)]],
	"sw_tub": [[Vector3(0, 0.4, 0), Vector3(0.95, 0.8, 0.95)]],
}
const RANGE := {"sw_yard_wall": 600.0, "bus_shelter": 300.0,"sw_tree": 900.0, "sw_evergreen": 900.0, "sw_yard_rail": 300.0, "sw_yard_gate": 300.0, "sw_gate": 300.0, "sw_handrail": 300.0, "sw_palisade": 300.0, "sw_board_gate": 300.0}
const SHADOW := ["sw_tree", "sw_evergreen", "sw_gate", "sw_yard_gate", "sw_yard_rail", "sw_board_gate", "sw_tub", "sw_yard_wall", "bus_shelter"]

## Worn stone slabs over bare ground, cut back from every road and building of the finished tile: before the Royal Crown,
## its Esplanade side, the island and corner at the bridge, the strips between the carriageways, the footway along the
## railway wall, and the museum yard with the pavement before it.
const SLABS := [
	[-1937.0, -141.0, -1934.0, -139.6, -1928.7, -144.2, -1925.3, -147.8, -1921.6, -153.6, -1927.6, -156.5, -1935.1, -160.5, -1942.0, -164.4, -1949.0, -168.4, -1951.0, -160.0, -1950.5, -152.0, -1945.6, -151.5],
	[-1950.0, -152.0, -1950.5, -167.0, -1955.2, -163.5, -1961.6, -157.9, -1968.1, -151.7, -1975.2, -143.5, -1965.4, -138.4, -1958.6, -145.2],
	[-1949.0, -168.4, -1946.0, -175.0, -1945.2, -180.2, -1953.1, -193.0, -1957.0, -199.4, -1964.0, -199.0, -1969.4, -186.6, -1959.2, -177.5],
	[-1935.1, -160.5, -1921.6, -153.6, -1908.5, -147.7, -1896.6, -152.4, -1912.2, -161.9, -1928.4, -172.7, -1949.0, -168.4],
	[-1908.5, -147.7, -1895.1, -141.9, -1885.3, -134.4, -1868.1, -126.6, -1847.0, -117.3, -1820.2, -104.4, -1804.2, -94.6, -1799.8, -103.2, -1820.6, -115.6, -1846.3, -128.4, -1873.3, -141.3, -1896.6, -152.4],
	[-1919.0, -181.0, -1911.0, -175.2, -1903.3, -169.4, -1897.8, -165.5, -1891.5, -162.0, -1879.0, -155.2, -1866.5, -148.5, -1854.0, -141.7, -1840.9, -134.5, -1820.3, -122.7,
		-1814.0, -112.0, -1820.6, -115.6, -1846.3, -128.4, -1873.3, -141.3, -1896.6, -152.4, -1912.2, -161.9, -1928.4, -172.7, -1937.6, -182.1, -1930.0, -186.0],
	[-1873.0, -128.8, -1868.4, -112.8, -1868.0, -109.6, -1859.3, -95.3, -1838.9, -102.5, -1831.0, -99.8, -1812.0, -94.4, -1809.6, -98.2, -1820.2, -104.4, -1847.0, -117.3, -1861.0, -123.5],
	[-1933.1, -136.4, -1933.9, -139.6, -1928.7, -144.2, -1920.0, -141.0, -1920.0, -133.0, -1926.0, -129.0],
]
static var _plan := {}
static var _lock := Mutex.new()


# ------------------------------------------------------------------------------------------------- worker thread

## After LmRochD.apply(): takes the pieces of DROP out of its list and works out where this file's own stand.
static func apply(res: Dictionary, feats: Array, key: String) -> void:
	if key != TILE:
		return
	LmRochD._lock.lock()
	var theirs: Dictionary = LmRochD._plan.get(key, {})
	LmRochD._lock.unlock()
	var dark := []
	if theirs.has("put"):
		var put: Dictionary = theirs.put
		for m: String in DROP:
			var keep := []
			for xf: Transform3D in put.get(m, []):
				var q := Vector2(xf.origin.x, xf.origin.z)
				var out := false
				for p: Vector2 in DROP[m]:
					out = out or p.distance_to(q) < 0.6
				if not out:
					keep.append(xf)
				elif m == "rs_lantern_wall":
					dark.append(xf * Vector3(0, 0.75, 0.68))
			if put.has(m):
				put[m] = keep
				if keep.is_empty():
					put.erase(m)
	if res.has("heads"):                       # their light at night goes with them
		res.heads = (res.heads as Array).filter(func(h: Array) -> bool:
			return dark.all(func(c: Vector3) -> bool: return c.distance_to(h[0]) > 0.1))
	# LmRochD's two trees of the forecourt are drawn here with real leaves
	var trees: PackedFloat32Array = res.trees
	for t: Array in LmRochD.TREES[key]:
		for i in range(trees.size() - 5, -1, -5):
			if absf(trees[i] - t[0]) < 0.05 and absf(trees[i + 1] - t[1]) < 0.05:
				trees = trees.slice(0, i) + trees.slice(i + 5)
	res.trees = trees
	var rings := LmRochD._rings(feats).filter(func(r: PackedVector2Array) -> bool:      # no building where the shelter stands
		return r[0].distance_to(SKIP[-1]) > 1.5)
	for flat: Array in [VILLA, GABLE]:
		var r := PackedVector2Array()
		for i in range(0, flat.size(), 2):
			r.append(Vector2(flat[i], flat[i + 1]))
		rings.append(r)
	var mine := {}
	var left_out := []
	for row: Array in PLACES:
		var xf = LmRochD._place(row, res, rings)
		if xf == null:
			left_out.append("%s %.1f %.1f" % [row[0], row[2], row[3]])
		else:
			LmRochD._add(mine, row[0], xf)
	for run: Array in RUNS:
		_run(run, res, mine)
	_lock.lock()
	_plan = {"put": mine, "slabs": _lay(res, _slabs(res, rings, SLABS), rings), "left_out": left_out}
	# the raised pavements either side of the hotel's carriage way, under the building; the road cuts them to width
	_plan.slabs.append_array(_lay(res, _slabs(res, [], [_way_side(HOTEL_A - 0.1, 8.6, -18.0), _way_side(9.2, HOTEL_B + 0.1, -4.6)]), []))
	_lock.unlock()
	if res.has("walk"):
		_unlink(res.walk, VILLA)


## Takes away the walkers' links that cross an outline: the steps from the Esplanade end at the white house's door, and the
## walking graph had joined their end to Gundolph Square straight through it.
static func _unlink(wg: Object, flat: Array) -> void:
	var ring := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		ring.append(Vector2(flat[i], flat[i + 1]))
	ring.append(ring[0])
	var start := PackedInt32Array()
	var adj := PackedInt32Array()
	var flags := PackedByteArray()
	var prof_at := PackedInt32Array()
	var prof_n := PackedInt32Array()
	var kerb0 := PackedFloat32Array()
	var kerb1 := PackedFloat32Array()
	for i in wg.pos.size():
		start.append(adj.size())
		var a := Vector2(wg.pos[i].x, wg.pos[i].z)
		for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
			var b := Vector2(wg.pos[wg.adj[k]].x, wg.pos[wg.adj[k]].z)
			var through := false
			for e in ring.size() - 1:
				through = through or Geometry2D.segment_intersects_segment(a, b, ring[e], ring[e + 1]) != null
			if not through:
				adj.append(wg.adj[k])
				flags.append(wg.adj_flag[k])
				prof_at.append(wg.adj_prof[k])
				prof_n.append(wg.adj_pn[k])
				kerb0.append(wg.adj_k0[k])
				kerb1.append(wg.adj_k1[k])
	start.append(adj.size())
	wg.adj_start = start
	wg.adj = adj
	wg.adj_flag = flags
	wg.adj_prof = prof_at      # each link's own heights go with it, else walkers step on another link's
	wg.adj_pn = prof_n
	wg.adj_k0 = kerb0          # ... and the places of its kerbs (2.3.0), else they stop for the road at another link's
	wg.adj_k1 = kerb1


## A fence along a line, its pieces stretched a little to fit and tilted with the ground.
static func _run(run: Array, res: Dictionary, out: Dictionary) -> void:
	var pts: Array = run[3]
	var gap: Array = run[2]
	for i in range(0, pts.size() - 3, 2):
		var a := Vector2(pts[i], pts[i + 1])
		var b := Vector2(pts[i + 2], pts[i + 3])
		var u := (b - a).normalized()
		if not gap.is_empty():
			var g := Vector2(gap[0], gap[1])
			if a.distance_to(g) < 0.1:
				a += u * float(gap[2]) * 0.5
			if b.distance_to(g) < 0.1:
				b -= u * float(gap[2]) * 0.5
		var L := a.distance_to(b)
		var n := maxi(1, roundi(L / float(run[1])))
		for k in n:
			var p := a + u * (L * k / n)
			var q := a + u * (L * (k + 1) / n)
			var p3 := Vector3(p.x, LmRochD._top(res, p), p.y)
			var q3 := Vector3(q.x, LmRochD._top(res, q), q.y)
			var along := (q3 - p3) / float(run[1])
			# the front faces the street: +z of the piece is to the right of the line
			LmRochD._add(out, run[0], Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP).normalized()), (p3 + q3) * 0.5))


## One side of the hotel's carriage way, from its front back to o1. Turned so that _slabs() does not widen it.
static func _way_side(u0: float, u1: float, o1: float) -> Array:
	return _hotel(u0, 0.1) + _hotel(u1, 0.1) + _hotel(u1, o1) + _hotel(u0, o1)


static func _slabs(res: Dictionary, rings: Array, flats: Array) -> Array:
	var out := []
	var segs: PackedFloat32Array = res.segs
	var laid := []
	for flat: Array in flats:
		var whole := PackedVector2Array()
		var box := Rect2(flat[0], flat[1], 0, 0)
		for i in range(0, flat.size(), 2):
			whole.append(Vector2(flat[i], flat[i + 1]))
			box = box.expand(whole[-1])
		box = box.grow(8.0)
		# laid out a little over the edges, so that roads, buildings and the slabs before it cut it and no grass is left between
		for q: PackedVector2Array in Geometry2D.offset_polygon(whole, 1.3, Geometry2D.JOIN_MITER):
			if not Geometry2D.is_polygon_clockwise(q):
				whole = q
		var cuts := laid.duplicate()
		laid.append(whole)
		for r: PackedVector2Array in rings:
			var rb := Rect2(r[0], Vector2.ZERO)
			for q in r:
				rb = rb.expand(q)
			if rb.intersects(box):
				cuts.append(r)
		for o in range(0, segs.size(), TileBuilder.SEG):
			var a := Vector2(segs[o], segs[o + 1])
			var b := Vector2(segs[o + 2], segs[o + 3])
			if a.distance_to(b) > 0.01 and Rect2(a, Vector2.ZERO).expand(b).grow(0.1).intersects(box):
				var u := (b - a).normalized()
				var n := Vector2(-u.y, u.x) * (float(res.roads[int(segs[o + 4])][3]) * 0.5 + 0.12)
				u *= 0.3
				cuts.append(PackedVector2Array([a - u + n, b + u + n, b + u - n, a - u - n]))
				for e: Vector2 in [a, b]:              # and the outside of the bends
					var disc := PackedVector2Array()
					for i in 20:
						disc.append(e + n.rotated(TAU * i / 20.0) * 1.012)
					cuts.append(disc)
		var left := [whole]
		for c: PackedVector2Array in cuts:
			var next := []
			for p: PackedVector2Array in left:
				for q: PackedVector2Array in Geometry2D.clip_polygons(p, c):
					if not Geometry2D.is_polygon_clockwise(q) and absf(TileBuilder.area(q)) > 0.5:
						next.append(q)
			left = next
		for p: PackedVector2Array in left:
			for q: PackedVector2Array in Geometry2D.offset_polygon(p, -0.03):
				if not Geometry2D.is_polygon_clockwise(q) and not Geometry2D.triangulate_polygon(q).is_empty():
					out.append(q)
	return out


# ------------------------------------------------------------------------------------------------------- the nodes

## Nodes for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	if key != TILE:
		return []
	LmRochA._materials()
	var kept := {}
	return [
		func(): return _front(kept, "sw_terrace", "High Street West End", [
			[6.2, 16.0, [-1936.4, -115.8, -1932.6, -111.8, -1921.0, -122.4, -1924.4, -126.3]],
			[6.0, 16.0, [-1924.4, -126.3, -1928.6, -131.0, -1940.8, -120.5, -1936.4, -115.8]],
			[6.0, 16.0, [-1933.1, -136.1, -1944.7, -124.7, -1940.8, -120.5, -1928.6, -131.0]]]),
		func(): return _front(kept, "sw_gables", "High Street gabled houses", [
			[6.4, 14.0, [-1921.0, -122.4, -1918.4, -124.3, -1915.8, -120.4, -1925.6, -112.3, -1927.6, -114.6, -1930.9, -111.9, -1928.9, -109.5, -1932.1, -106.8, -1934.7, -110.2, -1932.6, -111.8]],
			[6.6, 14.0, [-1915.8, -120.4, -1913.6, -116.8, -1925.7, -106.9, -1926.0, -107.4, -1930.4, -104.4, -1932.1, -106.8, -1928.9, -109.5, -1925.6, -112.3]],
			[6.6, 14.0, [-1913.6, -116.8, -1911.3, -113.2, -1922.9, -104.4, -1926.5, -101.8, -1928.6, -104.1, -1925.7, -106.9]]]),
		func(): return _front(kept, "sw_hotel", "Royal Victoria and Bull Hotel", _hotel_walls()),
		func(): return _front(kept, "sw_bar", "High Street bar", [
			[6.8, 19.0, [-1898.1, -93.0, -1897.9, -92.71, -1899.06, -91.92, -1895.75, -87.1, -1894.6, -87.89, -1894.4, -87.6, -1905.2, -78.4, -1906.2, -77.3, -1907.1, -78.1, -1918.9, -66.3, -1922.3, -69.8]]]),
		func(): return _front(kept, "sw_stone", "High Street Stone Front", [
			[5.4, 16.0, [-1900.9, -117.8, -1896.3, -110.1, -1880.6, -118.8, -1885.2, -127.2, -1888.5, -125.4]]]),
		func(): return LmRochA._model("sw_royal_crown.glb", "The Royal Crown", -1948.0, 7.6, -143.0,
			[-1937.3, -141.6, -1945.6, -152.0, -1946.9, -152.9, -1948.4, -153.2, -1950.5, -152.5, -1958.6, -145.7,
			 -1952.9, -138.8, -1946.8, -132.7], 16.0, 6.0),
		func(): return _esplanade(),
		func(): return LmRochA._model("sw_yard_gable.glb", "Corporation Street gable", -1836.0, 6.0, -91.0, GABLE, 9.4, 4.8),
		func(): return LmRochA._model("sw_corner_pub.glb", "Corner pub", -1898.0, 7.1, -126.0,
			[-1890.1, -128.5, -1904.6, -134.6, -1908.2, -130.4, -1900.9, -117.8, -1888.5, -125.4], 14.0, 5.5),
		func(): return _guildhall(),
		func(): return _rail_wall(),
		func(): return _street(),
	]


## A model of the B kit with its far version (in sw_far.glb) and its walls, as LmRochB.tile_m2_m1().
static func _front(kept: Dictionary, file: String, nm: String, walls: Array) -> Node3D:
	var root := LmRochA.pair_in(file, "sw_far", LmRochB.ORIGIN, LmRochB.NEAR, LmRochB.FAR, kept)
	root.name = nm
	_rings_solid(root, walls)
	return root


static func _esplanade() -> Node3D:
	var n := LmRochA._model("sw_crown_rear.glb", "Esplanade block", -1955.0, 7.2, -136.0,
		[-1958.6, -145.7, -1965.4, -138.9, -1952.1, -124.1, -1946.1, -132.1, -1952.9, -138.8], 18.0, 5.5)
	_rings_solid(n, [[4.5, 17.5, VILLA]])
	return n


## Walls that stop things, each [bottom, top, outline].
static func _rings_solid(root: Node3D, walls: Array) -> void:
	var faces := PackedVector3Array()
	for w: Array in walls:
		var ring: Array = w[2]
		var n := ring.size() / 2
		for i in n:
			var j := (i + 1) % n
			var a0 := Vector3(ring[i * 2], w[0], ring[i * 2 + 1])
			var b0 := Vector3(ring[j * 2], w[0], ring[j * 2 + 1])
			var up := Vector3(0, float(w[1]) - float(w[0]), 0)
			faces.append_array([a0, b0, b0 + up, a0, b0 + up, a0 + up])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	LmRochA._body(root, sh, Transform3D.IDENTITY)


## A point of the hotel: u metres along its front from the left, o metres out from it (behind it: negative).
static func _hotel(u: float, o: float) -> Array:
	var a := Vector2(-1898.1, -93.0)
	var d := (Vector2(-1911.3, -113.2) - a).normalized()
	var p := a + d * u + Vector2(-d.y, d.x) * o
	return [p.x, p.y]


## Walls either side of the carriage way, and above it.
static func _hotel_walls() -> Array:
	var left := _hotel(0, 0) + _hotel(HOTEL_A, 0) + _hotel(HOTEL_A, -18.22) + [-1916.2, -87.8, -1927.5, -75.9, -1922.3, -69.8]
	var right := _hotel(HOTEL_B, 0) + [-1911.3, -113.2, -1922.9, -104.4, -1920.8, -101.4, -1938.4, -87.3, -1933.8, -82.2, -1926.8, -89.2, -1920.8, -92.3] \
		+ _hotel(HOTEL_C, -19.05) + _hotel(HOTEL_C, -4.5) + _hotel(HOTEL_B, -4.5)
	var over := _hotel(HOTEL_A, 0) + _hotel(HOTEL_B, 0) + _hotel(HOTEL_B, -4.5) + _hotel(HOTEL_C, -4.5) + _hotel(HOTEL_C, -19.05) + _hotel(HOTEL_A, -18.22)
	return [[6.8, 18.5, left], [6.8, 18.5, right], [11.5, 18.5, over]]


## The Guildhall: walls, arcade floor, columns and clock tower as in LmRochA._guildhall(), with the corrected model.
static func _guildhall() -> Node3D:
	var n := LmRochA._model("sw_guildhall.glb", "Rochester Guildhall", -1880.0, 6.8, -100.0,
		[-1870.1, -92.5, -1868.0, -88.8, -1882.1, -81.9, -1884.0, -85.2, -1879.6, -87.8, -1872.68, -91.82, -1878.32, -101.51, -1881.35, -99.75, -1883.21, -102.96, -1887.1, -100.7,
		 -1890.5, -99.1, -1893.7, -104.6, -1871.9, -117.8, -1868.3, -112.6, -1871.7, -110.4, -1870.0, -108.2,
		 -1868.1, -109.4, -1859.3, -95.1, -1860.5, -94.4, -1862.2, -97.2], 19.6)
	var mid := Vector2(-1883.35, -94.25)
	var ax := Vector2(0.50262, 0.86451)
	var ay := Vector2(0.86451, -0.50262)
	var yaw := atan2(-ax.y, ax.x)
	var c := mid + ay * 4.0
	LmRochA._solid(n, Vector3(c.x, 8.17, c.y), Vector3(14.9, 0.3, 8.0), yaw)
	for row: Array in [[0.45, [-7.13, -3.75, 0.0, 3.75, 7.13], [0.62, 1.22, 1.22, 1.22, 0.62]], [4.0, [0.0, 3.75], [0.5, 0.5]]]:
		for i in (row[1] as Array).size():
			var p := mid + ax * float(row[1][i]) + ay * float(row[0])
			LmRochA._solid(n, Vector3(p.x, 10.2, p.y), Vector3(row[2][i], 4.0, 0.56), yaw)
	LmRochA._solid(n, Vector3(LmRochA.TOWER.x, 14.6, LmRochA.TOWER.y), Vector3(4.0, 18.0, 4.0), LmRochA.TOWER_YAW)
	return n


static func _rail_wall() -> Node3D:
	var n := LmRochA._model("sw_rail_wall.glb", "Rail wall", -1840.0, 0.0, -135.0, [], 0.0)
	var faces := PackedVector3Array()
	for run: Array in LmRochA.WALL:
		for i in range(0, run.size() - 3, 2):
			var a := Vector3(run[i], 3.2, run[i + 1])
			var b := Vector3(run[i + 2], 3.2, run[i + 3])
			var up := Vector3(0, 9.0, 0)
			faces.append_array([a, b, b + up, a, b + up, a + up])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	LmRochA._body(n, sh, Transform3D.IDENTITY)
	return n


static func _street() -> Node3D:
	var root := Node3D.new()
	root.name = "Rochester west yards and forecourts"
	_lock.lock()
	var plan := _plan
	_lock.unlock()
	if plan.is_empty():
		push_warning("LmSvRochWest.apply() was not called: no yard pieces or paving there")
		return root
	for model: String in plan.put:
		var mesh := LmRochD._model(model)
		if mesh == null:
			continue
		var nm := model.get_slice(":", 0)
		var list: Array = plan.put[model]
		var mid := Vector3.ZERO
		for xf: Transform3D in list:
			mid += xf.origin / list.size()
			for s: Array in SOLID.get(nm, []):
				var bx := BoxShape3D.new()
				bx.size = (s[1] as Vector3) * Vector3(xf.basis.x.length(), 1, 1)
				LmRochA._body(root, bx, Transform3D(xf.basis.orthonormalized(), xf * (s[0] as Vector3)))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var xf: Transform3D = list[i]
			xf.origin -= mid
			mm.set_instance_transform(i, xf)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		mi.visibility_range_end = float(RANGE.get(nm, 180.0)) + mm.get_aabb().size.length() * 0.5
		mi.visibility_range_end_margin = 20.0
		if nm not in SHADOW:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	for part: PackedVector3Array in plan.slabs:
		var mid := (part[0] + part[part.size() - 1]) * 0.5
		var v := PackedVector3Array()
		for q in part:
			v.append(q - mid)
		var up := PackedVector3Array()
		up.resize(v.size())
		up.fill(Vector3.UP)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = up
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var laid := MeshInstance3D.new()
		laid.mesh = mesh
		laid.name = "Stone slabs west"
		laid.position = mid
		laid.material_override = LmRochD._flagstones()
		laid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		laid.visibility_range_end = 500.0
		root.add_child(laid)
	return root


## The slabs as triangles no longer than 1.8 m, 13 cm over the ground (more by a wall, where the ground's coarse mesh rises),
## or over the grass bank that tile_builder makes beside a road standing higher than the ground.
static func _lay(res: Dictionary, rings: Array, walls: Array) -> Array:
	var out := []
	var top := func(q: Vector2) -> Vector3:
		var near := 3.0
		for w: PackedVector2Array in walls:
			if w[0].distance_to(q) < 60.0:
				for i in w.size():
					near = minf(near, q.distance_to(Geometry2D.get_closest_point_to_segment(q, w[i], w[(i + 1) % w.size()])))
		var y := Terrain.height(q.x, q.y) + lerpf(0.27, 0.13, clampf((near - 1.0) / 2.0, 0.0, 1.0))
		var r := LmRochD._road(res, q)
		if r[0] < 8.0:
			y = maxf(y, float(r[1]) + 0.12 - maxf(0.0, float(r[0]) - 1.3) / 2.2)
		return Vector3(q.x, y, q.y)
	for ring: PackedVector2Array in rings:
		var idx := Geometry2D.triangulate_polygon(ring)
		var work := []
		for t in range(0, idx.size(), 3):
			work.append([ring[idx[t]], ring[idx[t + 1]], ring[idx[t + 2]]])
		var vs := PackedVector3Array()
		while not work.is_empty():
			var tri: Array = work.pop_back()
			var side := 0
			for i in 3:
				if (tri[i] as Vector2).distance_to(tri[(i + 1) % 3]) > (tri[side] as Vector2).distance_to(tri[(side + 1) % 3]):
					side = i
			var a: Vector2 = tri[side]
			var b: Vector2 = tri[(side + 1) % 3]
			var c: Vector2 = tri[(side + 2) % 3]
			if a.distance_to(b) > 1.8:
				var m := (a + b) * 0.5
				work.append([a, m, c])
				work.append([m, b, c])
				continue
			var pa: Vector3 = top.call(a)
			var pb: Vector3 = top.call(b)
			var pc: Vector3 = top.call(c)
			vs.append_array([pa, pc, pb] if (pb - pa).cross(pc - pa).y > 0.0 else [pa, pb, pc])
		if not vs.is_empty():
			out.append(vs)
	return out
