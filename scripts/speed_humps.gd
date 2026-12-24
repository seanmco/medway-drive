extends RefCounted
## Speed humps on residential streets (plan 2.1, "Speed humps and the lowered car"): round-top humps 75 mm high
## and 3.7 m long, the size tools/mods_test.gd drives over. A standard car clears one at 20 mph, a slammed one
## scrapes its sills.
##
## WHERE. The map tiles carry no traffic_calming tag today. If a way ever has one that means a hump it gets humps,
## and one that says "no" (or a chicane and the like) gets none. Otherwise a sparing rule that always gives the same answer: named, two-way or one-way
## residential streets with an asphalt surface, at least MIN_LEN long and MIN_W wide; every one signed 20 mph, and
## SHARE per cent of the rest, picked by a hash of the street's name so that the whole of a street agrees with
## itself. Never on a bridge or in a tunnel, a road with a number (A or B road), one tagged as a bus route, near a
## junction, a drive, a crossing, a footpath over the road or a railway, on a bend, or where the gradient changes.
##
## HOW. apply() runs on the tile's worker thread between TileBuilder.build() and _prebuild(). It adds triangles to
## arrays the tile already has (road layer, markings layer, road collision, "detail" for the signs), so a tile gets
## no new mesh, material, draw call or body for them. Heights are the finished road heights in res.segs.
##
## main.gd, _job(), straight after `var res := TileBuilder.build(...)`:
##     SpeedHumps.apply(res, data if data is Array else [], key)
##
## Traffic: a road with humps has an eighth entry, road[HUMPS]: 4 floats a hump (x, z, direction x, z). Use
## limit() for the speed and lift() for the height; both return at once for a road without humps.
## Test: godot --headless --path . --script res://tools/speed_humps_test.gd

const HEIGHT := 0.075
const LENGTH := 3.7
const MIN_LEN := 130.0        # metres of street in one piece
const MIN_W := 5.5
const SPACING := 90.0
const MAX_EACH := 4           # humps on one piece of street
const END_GAP := 35.0         # clear of either end, which is where the junctions are
const SHARE := 30             # per cent of the streets not signed 20 mph
const ROAD_CLEAR := 15.0      # from another road's centre line
const DRIVE_CLEAR := 7.0      # from a drive's or service road's
const FOOT_CLEAR := 7.0       # along the street from a path that crosses or joins it
const MAX_GRADE := 0.08
const HUMPS := 7              # index in a road's Array
const SLOW := 6.7             # m/s, traffic over a hump (15 mph)
const SLOW_ACC := 1.5         # m/s2, how gently traffic comes down to it

const GUTTER := 0.3           # flat strip left along each kerb for the rain
const TAPER := 0.35           # the sides ramp down to it over this
const SLICES := 12
const COL_Y := 0.04           # TileBuilder's road collision lies this far above the road heights
const DRAWN_Y := 0.036        # just over the minor road surface (0.032)
const MARK_Y := 0.012         # triangles over the hump
const TRI_W := 0.75
const TRI_L := 1.6

const BUS_KEYS := ["bus", "psv", "bus_route", "route", "busway", "lanes:bus", "lanes:psv", "trolley_wire"]
const FOOT := ["footway", "path", "cycleway", "bridleway", "steps", "pedestrian"]


# ---------- the tile pipeline ----------

## Adds this tile's humps to `res` (what TileBuilder.build() returned); returns how many.
## res["humps"] lists them: [{p, y, dir, w, name, road}].
static func apply(res: Dictionary, feats: Array, key := "") -> int:
	if key == "global":
		return 0
	var humps := plan(res, feats, key)
	res["humps"] = humps
	if humps.is_empty():
		return 0
	var lift_li: Array = res.layers[TileBuilder.L_MINOR]
	var mark_li: Array = res.layers[TileBuilder.L_MARK]
	var road := TileBuilder.Flat.new(0.0)
	var marks := TileBuilder.Flat.new(0.0)
	var col := PackedVector3Array()
	for h: Dictionary in humps:
		_draw(h, road, marks, col)
		var r: Array = res.roads[h.road]
		if r.size() <= HUMPS:
			r.append(PackedFloat32Array())
		var list: PackedFloat32Array = r[HUMPS]
		list.append_array(PackedFloat32Array([h.p.x, h.p.y, h.dir.x, h.dir.y]))
		r[HUMPS] = list
	_join(lift_li, 0, road.v)
	_join_c(lift_li, 1, road.c)
	_join(mark_li, 0, marks.v)
	_join_c(mark_li, 1, marks.c)
	var c: PackedVector3Array = res.col
	c.append_array(col)
	res["col"] = c
	_signs(res, feats, humps)
	return humps.size()


static func _join(a: Array, i: int, add: PackedVector3Array) -> void:
	var v: PackedVector3Array = a[i]
	v.append_array(add)
	a[i] = v


static func _join_c(a: Array, i: int, add: PackedColorArray) -> void:
	var v: PackedColorArray = a[i]
	v.append_array(add)
	a[i] = v


# ---------- where ----------

## May this street have humps at all, going by its tags?
static func suits(t: Dictionary) -> bool:
	if t.get("highway", "") not in ["residential", "living_street"] or t.get("area", "") == "yes":
		return false
	if t.get("bridge", "no") != "no" or t.get("tunnel", "no") != "no" or t.get("ref", "") != "":
		return false
	if t.get("junction", "") != "" or int(str(t.get("lanes", "0"))) > 2 or t.get("access", "") in ["private", "no"]:
		return false
	if t.get("surface", "asphalt") not in ["asphalt", "paved"]:
		return false
	for k in BUS_KEYS:
		if t.has(k) and str(t[k]) != "no":
			return false
	var tc: String = t.get("traffic_calming", "")
	if tc != "":
		return tc in ["hump", "bump", "table", "cushion", "yes"]
	var nm: String = t.get("name", "")
	if nm == "":
		return false
	return str(t.get("maxspeed", "")).begins_with("20") or nm.hash() % 100 < SHARE


## The humps of one tile, in the order of its roads.
static func plan(res: Dictionary, feats: Array, key := "") -> Array:
	var out: Array = []
	var segs: PackedFloat32Array = res.segs
	var roads: Array = res.roads
	# res.roads keeps no tags, so the suitable ways are found again by their first stretch
	var want := {}
	for f in feats:
		var t: Dictionary = f["t"]
		if t.has("highway") and suits(t):
			var p: Array = f["p"]
			if p.size() >= 4:
				want[Vector4i(int(p[0]), int(p[1]), int(p[2]), int(p[3]))] = true
	if want.is_empty():
		return out
	var near := {}
	var S := TileBuilder.SEG
	var i := 0
	var n := segs.size() / S
	while i < n:
		var ri := int(segs[i * S + 4])
		var first := i
		while i < n and int(segs[i * S + 4]) == ri:
			i += 1
		var o := first * S
		if ri >= roads.size() or float(roads[ri][3]) < MIN_W:
			continue
		if not want.has(Vector4i(roundi(segs[o] * 10.0), roundi(segs[o + 1] * 10.0), roundi(segs[o + 2] * 10.0), roundi(segs[o + 3] * 10.0))):
			continue
		# the street as one line: points, heights, metres along
		var p := PackedVector2Array([Vector2(segs[o], segs[o + 1])])
		var h := PackedFloat32Array([segs[o + 5]])
		var s := PackedFloat32Array([0.0])
		for k in range(first, i):
			var q := k * S
			var b := Vector2(segs[q + 2], segs[q + 3])
			var d := b.distance_to(p[p.size() - 1])
			if d < 0.01:
				continue
			s.append(s[s.size() - 1] + d)
			p.append(b)
			h.append(segs[q + 6])
		var length := s[s.size() - 1]
		if length < MIN_LEN:
			continue
		if near.is_empty():
			near = _obstacles(feats, key)
		var count := mini(1 + int((length - MIN_LEN) / SPACING), MAX_EACH)
		var room := (length - END_GAP * 2.0) / count
		for k in count:
			var mid := END_GAP + room * (k + 0.5)
			var reach := minf(room * 0.5 - 0.5, 24.0)
			# the first clear spot, looking either side of the even spacing
			var step := 0
			while step * 3.0 <= reach:
				var hit := {}
				for sgn: float in ([1.0, -1.0] if step > 0 else [1.0]):
					hit = _spot(p, h, s, mid + sgn * step * 3.0, ri, res, near)
					if not hit.is_empty():
						break
				if not hit.is_empty():
					var alone := true
					for q: Dictionary in out:
						if (q.p as Vector2).distance_to(hit.p) < 45.0:
							alone = false
					if alone:
						out.append(hit)
					break
				step += 1
	return out


## What a hump keeps clear of and res.segs does not hold: paths, railways, bridges, crossings and the roads of the
## next tiles. 40 m cells -> [a, b, clearance, is a path].
static func _obstacles(feats: Array, key: String) -> Dictionary:
	var g := {"any": []}
	for f in feats:
		var t: Dictionary = f["t"]
		var clear := 0.0
		var path := false
		var hw: String = t.get("highway", "")
		if t.get("bridge", "no") != "no":
			clear = ROAD_CLEAR
		elif hw in ["crossing", "bus_stop"] or t.has("crossing") or t.get("footway", "") == "crossing" or (t.has("railway") and t.get("tunnel", "no") == "no"):
			clear = ROAD_CLEAR
		elif hw in FOOT:
			path = true
			clear = FOOT_CLEAR
		else:
			continue
		var p: Array = f["p"]
		if p.size() == 2:
			var c := Vector2(p[0], p[1]) * 0.1
			TileBuilder._grid_add(g, c.x, c.y, c.x, c.y, [c, c, clear, false])
		for k in range(0, p.size() - 3, 2):
			var a := Vector2(p[k], p[k + 1]) * 0.1
			var b := Vector2(p[k + 2], p[k + 3]) * 0.1
			TileBuilder._grid_add(g, minf(a.x, b.x), minf(a.y, b.y), maxf(a.x, b.x), maxf(a.y, b.y), [a, b, clear, path])
	var lanes := "res://data/terrain/lanes_%s.bin" % key
	if key != "" and FileAccess.file_exists(lanes):
		var e := FileAccess.get_file_as_bytes(lanes).to_float32_array()
		for k in range(0, e.size() - 6, 7):
			var a := Vector2(e[k], e[k + 1])
			var b := Vector2(e[k + 2], e[k + 3])
			TileBuilder._grid_add(g, minf(a.x, b.x), minf(a.y, b.y), maxf(a.x, b.x), maxf(a.y, b.y), [a, b, ROAD_CLEAR, false])
	return g


## Point and height at `at` metres along a line.
static func _along(p: PackedVector2Array, h: PackedFloat32Array, s: PackedFloat32Array, at: float) -> Vector3:
	var k := clampi(s.bsearch(at), 1, s.size() - 1)
	var f := (at - s[k - 1]) / (s[k] - s[k - 1])
	var q := p[k - 1].lerp(p[k], f)
	return Vector3(q.x, lerpf(h[k - 1], h[k], f), q.y)


## A hump at `at` metres along the street, or {} if that is no place for one.
static func _spot(p: PackedVector2Array, h: PackedFloat32Array, s: PackedFloat32Array, at: float, ri: int, res: Dictionary, near: Dictionary) -> Dictionary:
	var a := _along(p, h, s, at - 6.0)
	var b := _along(p, h, s, at + 6.0)
	var c2 := Vector2(b.x - a.x, b.z - a.z)
	if c2.length() < 11.95 or absf(b.y - a.y) / 12.0 > MAX_GRADE:
		return {}
	var dir := c2.normalized()
	# straight and on an even gradient for 6 m either side
	for k in range(-5, 6):
		var q := _along(p, h, s, at + k)
		var r := Vector2(q.x - a.x, q.z - a.z)
		if absf(r.cross(dir)) > 0.12 or absf(q.y - lerpf(a.y, b.y, (k + 6.0) / 12.0)) > 0.025:
			return {}
	var mid := _along(p, h, s, at)
	var c := Vector2(mid.x, mid.z)
	var w: float = res.roads[ri][3]
	var segs: PackedFloat32Array = res.segs
	var grid: Dictionary = res.grid
	var u0 := c - dir * FOOT_CLEAR
	var u1 := c + dir * FOOT_CLEAR
	var cell := Vector2i(floori(c.x / 40.0), floori(c.y / 40.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var ck := cell + Vector2i(dx, dz)
			for si in grid.get(ck, []):
				var o := int(si) * TileBuilder.SEG
				var other := int(segs[o + 4])
				var sa := Vector2(segs[o], segs[o + 1])
				var sb := Vector2(segs[o + 2], segs[o + 3])
				var d := Geometry2D.get_closest_point_to_segment(c, sa, sb).distance_to(c)
				if other == ri:
					# this street again, come round in a loop
					if d < ROAD_CLEAR and absf((sb - sa).normalized().dot(dir)) < 0.9:
						return {}
				elif d < (DRIVE_CLEAR if String(res.roads[other][2]) == "service" else ROAD_CLEAR):
					return {}
			for ob: Array in near.get(ck, []):
				if ob[3]:
					# a path along the pavement does no harm: only one that reaches the carriageway
					var pr := Geometry2D.get_closest_points_between_segments(u0, u1, ob[0], ob[1])
					if pr[0].distance_to(pr[1]) < w * 0.5 - 0.2:
						return {}
				elif Geometry2D.get_closest_point_to_segment(c, ob[0], ob[1]).distance_to(c) < float(ob[2]):
					return {}
	var under := PackedFloat32Array()
	for k in SLICES + 1:
		under.append(_along(p, h, s, at + LENGTH * (float(k) / SLICES - 0.5)).y)
	return {"p": c, "y": mid.y, "base": under, "dir": dir, "grade": (b.y - a.y) / 12.0, "w": w, "name": res.roads[ri][0], "road": ri,
		"at": at, "ow": int(res.roads[ri][4]),
		"sign0": _sign_spots(p, h, s, at, 1.0, w), "sign1": _sign_spots(p, h, s, at, -1.0, w)}


## Places for the sign on the nearside, best first: 25 m ahead of the hump, then up to 9 m either way from there.
## [foot of the post, height, direction of the traffic it faces], for traffic going along the street (way 1) or back (-1).
static func _sign_spots(p: PackedVector2Array, h: PackedFloat32Array, s: PackedFloat32Array, at: float, way: float, w: float) -> Array:
	var out := []
	for k in 25:
		var off := 0.75 * ((k + 1) >> 1) * (1.0 if k % 2 == 0 else -1.0)
		var x := clampf(at + way * (off - 25.0), 6.0, s[s.size() - 1] - 6.0)
		var q := _along(p, h, s, x)
		var q2 := _along(p, h, s, x + way)
		var d := Vector2(q2.x - q.x, q2.z - q.z).normalized()
		out.append([Vector2(q.x, q.z) + Vector2(d.y, -d.x) * (w * 0.5 + 0.55), q.y, d])
	return out


# ---------- shape ----------

## Height of the hump `u` metres along the road from its middle and `v` metres across, on a street `w` wide.
static func shape(u: float, v: float, w: float) -> float:
	if absf(u) >= LENGTH * 0.5:
		return 0.0
	var side := clampf((w * 0.5 - GUTTER - absf(v)) / TAPER, 0.0, 1.0)
	return HEIGHT * pow(cos(PI * u / LENGTH), 2.0) * side


## The road's own height `u` metres along from the hump's middle (it may bend a little under the hump).
static func base(h: Dictionary, u: float) -> float:
	var b: PackedFloat32Array = h.base
	var x := clampf((u / LENGTH + 0.5) * SLICES, 0.0, SLICES)
	var k := mini(int(x), SLICES - 1)
	return lerpf(b[k], b[k + 1], x - k)


static func _draw(h: Dictionary, road: TileBuilder.Flat, marks: TileBuilder.Flat, col: PackedVector3Array) -> void:
	var c: Vector2 = h.p
	var dir: Vector2 = h.dir
	var nr := Vector2(-dir.y, dir.x)
	var w: float = h.w
	var tar := TileBuilder.lin("#2b2d30")
	var white := TileBuilder.lin("#e6e3d8")
	var edge := w * 0.5 - GUTTER
	var across: Array[float] = [-edge, -edge + TAPER, edge - TAPER, edge]
	for k in SLICES:
		var u0 := LENGTH * (float(k) / SLICES - 0.5)
		var u1 := LENGTH * (float(k + 1) / SLICES - 0.5)
		var g0 := base(h, u0)
		var g1 := base(h, u1)
		for j in 3:
			var a := c + dir * u0 + nr * across[j]
			var b := c + dir * u1 + nr * across[j]
			var d := c + dir * u1 + nr * across[j + 1]
			var e := c + dir * u0 + nr * across[j + 1]
			var ya := g0 + shape(u0, across[j], w)
			var yb := g1 + shape(u1, across[j], w)
			var yd := g1 + shape(u1, across[j + 1], w)
			var ye := g0 + shape(u0, across[j + 1], w)
			var from := road.v.size()
			road.quad(a, b, d, e, tar, ya + DRAWN_Y, yb + DRAWN_Y, yd + DRAWN_Y, ye + DRAWN_Y)
			for q in range(from, road.v.size()):
				col.append(road.v[q] + Vector3(0.0, COL_Y - DRAWN_Y, 0.0))
	# a white triangle in each lane, its point up the ramp, for drivers coming the way `f` (diagram 1062)
	var ow: int = h.ow
	for f: float in [1.0, -1.0]:
		if ow != 0 and (ow > 0) != (f > 0.0):
			continue
		# driving on the left: that is -nr for a car going along dir
		for lane: float in ([-f] if ow == 0 else [-1.0, 1.0]):
			var o := lane * w * 0.25
			for k in SLICES / 2:
				var t0 := LENGTH * float(k) / SLICES
				var t1 := minf(LENGTH * float(k + 1) / SLICES, TRI_L + 0.1)
				if t0 >= t1:
					break
				t0 = maxf(t0, 0.1)
				var w0 := TRI_W * 0.5 * (1.0 - (t0 - 0.1) / TRI_L)
				var w1 := TRI_W * 0.5 * (1.0 - (t1 - 0.1) / TRI_L)
				var u0 := f * (t0 - LENGTH * 0.5)
				var u1 := f * (t1 - LENGTH * 0.5)
				var y0 := base(h, u0) + shape(u0, o, w) + DRAWN_Y + MARK_Y
				var y1 := base(h, u1) + shape(u1, o, w) + DRAWN_Y + MARK_Y
				marks.quad(c + dir * u0 + nr * (o - w0), c + dir * u1 + nr * (o - w1), c + dir * u1 + nr * (o + w1), c + dir * u0 + nr * (o + w0), white, y0, y1, y1, y0)


# ---------- signs ----------

## "Road humps" triangles on the nearside, ahead of the first hump met from either end of the street.
static func _signs(res: Dictionary, feats: Array, humps: Array) -> void:
	var posts := []   # [places it could stand, width of the street, building outlines near by]
	for k in humps.size():
		var h: Dictionary = humps[k]
		if h.ow >= 0 and (k == 0 or humps[k - 1].road != h.road):
			posts.append([h.sign0, h.w, []])
		if h.ow <= 0 and (k == humps.size() - 1 or humps[k + 1].road != h.road):
			posts.append([h.sign1, h.w, []])
	# buildings that could stand where a post goes
	var cells := {}
	for q in posts:
		var a: Vector2 = q[0][0][0]
		TileBuilder._grid_add(cells, a.x - 40.0, a.y - 40.0, a.x + 40.0, a.y + 40.0, q)
	for f in feats:
		var t: Dictionary = f["t"]
		if not t.has("building"):
			continue
		var p: Array = f["p"]
		if p.size() < 6:
			continue
		var list: Array = cells.get(Vector2i(floori(float(p[0]) / 400.0), floori(float(p[1]) / 400.0)), [])
		if list.is_empty():
			continue
		var ring := TileBuilder._pts(p)
		for q in list:
			q[2].append(ring)
	var mesh := TileBuilder.Solid.new()
	var placed := PackedVector2Array()
	var parked: PackedFloat32Array = res.get("parked", PackedFloat32Array())
	for q in posts:
		var first: Vector2 = q[0][0][0]
		# lamp columns and parked cars have the same line on the pavement: stand clear of them
		var lamps := PackedVector2Array()
		for hd in res.get("heads", []):
			var l := Vector2(hd[0].x, hd[0].z)
			if l.distance_to(first) < 14.0:
				lamps.append(l)
		var cars: Array[Transform2D] = []
		for k in range(0, parked.size() - 5, 6):
			var c := Vector2(parked[k], parked[k + 2])
			if c.distance_to(first) < 14.0:
				cars.append(Transform2D(-parked[k + 3], c).affine_inverse())   # y along the car
		for spot in q[0]:
			if _sign_fits(spot[0], q[1], res, q[2], lamps, cars):
				_sign(mesh, spot[0], spot[1], spot[2])
				placed.append(spot[0])
				break
	res["hump_signs"] = placed
	var det: Array = res.detail
	_join(det, 0, mesh.v)
	_join(det, 1, mesh.n)
	_join_c(det, 2, mesh.c)


static func _sign_fits(at: Vector2, w: float, res: Dictionary, rings: Array, lamps: PackedVector2Array, cars: Array[Transform2D]) -> bool:
	for l in lamps:
		if l.distance_to(at) < 1.9:
			return false
	for x in cars:
		var c := x * at
		if absf(c.x) < 1.15 and absf(c.y) < 2.4:
			return false
	for ring: PackedVector2Array in rings:
		if Geometry2D.is_point_in_polygon(at, ring):
			return false
	return TileBuilder._road_dist(res.grid, res.segs, at) >= w * 0.5 + 0.3

static func _sign(mesh: TileBuilder.Solid, at: Vector2, y: float, travel: Vector2) -> void:
	var grey := TileBuilder.lin("#787d80")
	mesh.block(at, travel, y, 0.07, 2.75, 0.07, grey)
	var face := Vector3(-travel.x, 0.0, -travel.y)      # towards the driver
	var x := Vector3(-travel.y, 0.0, travel.x)          # the driver's right
	var o := Vector3(at.x, y + 2.15, at.y) + face * 0.05
	var red := TileBuilder.lin("#b3161c")
	var white := TileBuilder.lin("#f0efe9")
	var black := TileBuilder.lin("#141414")
	mesh.tri(o - x * 0.34, o + x * 0.34, o + Vector3.UP * 0.6, face, red)
	mesh.tri(o - x * 0.34, o + x * 0.34, o + Vector3.UP * 0.6, -face, grey)
	var i := o + face * 0.006 + Vector3.UP * 0.055
	mesh.tri(i - x * 0.245, i + x * 0.245, i + Vector3.UP * 0.43, face, white)
	# the hump: a low black mound on a line
	var b := i + face * 0.006 + Vector3.UP * 0.05
	var last := b - x * 0.13
	for k in range(1, 7):
		var t := float(k) / 6.0
		var q := b + x * (0.26 * t - 0.13) + Vector3.UP * 0.09 * sin(PI * t)
		mesh.tri(b, last, q, face, black)
		last = q
	mesh.tri(b - x * 0.17, b + x * 0.17, b + x * 0.17 - Vector3.UP * 0.02, face, black)
	mesh.tri(b - x * 0.17, b + x * 0.17 - Vector3.UP * 0.02, b - x * 0.17 - Vector3.UP * 0.02, face, black)


# ---------- traffic ----------

## Highest speed (m/s) for a car at p heading f on this road, with the humps ahead of it. INF with none.
static func limit(road: Array, p: Vector2, f: Vector2) -> float:
	if road.size() <= HUMPS:
		return INF
	var best := INF
	var h: PackedFloat32Array = road[HUMPS]
	for k in range(0, h.size(), 4):
		var a := (Vector2(h[k], h[k + 1]) - p).dot(f)
		if a > -4.0 and a < 45.0 and absf((Vector2(h[k], h[k + 1]) - p).cross(f)) < 8.0:
			best = minf(best, sqrt(SLOW * SLOW + 2.0 * SLOW_ACC * maxf(0.0, a - 4.0)))
	return best


## How far a hump on this road lifts a wheel at p, metres (ignores the ramps at the kerbs, where no lane runs).
static func lift(road: Array, p: Vector2) -> float:
	if road.size() <= HUMPS:
		return 0.0
	var h: PackedFloat32Array = road[HUMPS]
	for k in range(0, h.size(), 4):
		var u := (p - Vector2(h[k], h[k + 1])).dot(Vector2(h[k + 2], h[k + 3]))
		if absf(u) < LENGTH * 0.5 and (p - Vector2(h[k], h[k + 1])).length_squared() < 36.0:
			return HEIGHT * pow(cos(PI * u / LENGTH), 2.0)
	return 0.0
