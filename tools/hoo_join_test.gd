extends SceneTree
## Knights Road, Hoo: the houses (lm_sv_hoo_knights.gd) and their fronts (lm_sv_hoo_fronts.gd) together, on the ground
## as the tiles build it. Nothing twice, nothing in the air, drives, doors, walkers and parked cars clear.
##   godot --headless --path . --script res://tools/hoo_join_test.gd        (-- --list prints every place)
## Prints "TEST hoo_join PASS/FAIL (n failed)".

const GATES := ["gat", "blu", "whg", "gtw", "gtx"]
const LOW := ["wall", "wallc", "pier", "pierc", "hedge", "panel", "post", "picket", "rails", "railing", "gate", "bush", "ballbush", "trunk", "rock", "garage", "shed", "bin", "pole", "board", "cabinet", "gritbin", "busflag", "bollard", "hoop", "lamp_swan", "lamp_plain", "lamp_arm", "spiky", "carport", "step"]
const CAR := Vector2(0.95, 2.15)

var H = LmSvHooFronts
var K = LmSvHooKnights
var failed := 0
var list := false
var built := {}          # key -> TileBuilder's result
var feats := {}
var kits := []
var solids := []         # [centre, along, half width, half depth, name]: houses, additions, garages
var fences := []         # [a, b, kind], without gates
var fgrid := {}


func check(name: String, bad: Array, detail := "") -> void:
	if not bad.is_empty():
		failed += 1
	print("  %s %s: %d %s" % ["ok  " if bad.is_empty() else "FAIL", name, bad.size(), detail])
	for i in bad.size():
		if i < 12 or list:
			print("       ", bad[i])


func note(name: String, rows: Array) -> void:
	print("  note %s: %d" % [name, rows.size()])
	if list:
		for r in rows:
			print("       ", r)


func v2(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## Distance from q to a turned box, negative inside.
func box_dist(q: Vector2, b: Array) -> float:
	var d: Vector2 = q - b[0]
	var u: Vector2 = b[1]
	var x := absf(d.dot(u)) - float(b[2])
	var y := absf(d.dot(Vector2(-u.y, u.x))) - float(b[3])
	return Vector2(maxf(x, 0.0), maxf(y, 0.0)).length() + minf(maxf(x, y), 0.0)


func corners(b: Array, grow := 0.0) -> PackedVector2Array:
	var u: Vector2 = b[1] * (float(b[2]) + grow)
	var w: Vector2 = Vector2(-b[1].y, b[1].x) * (float(b[3]) + grow)
	return PackedVector2Array([b[0] + u + w, b[0] - u + w, b[0] - u - w, b[0] + u - w])


func overlap(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var s := 0.0
	for p in Geometry2D.intersect_polygons(a, b):
		s += TileBuilder.area(p)
	return absf(s)


func fence_near(q: Vector2, r: float) -> Array:
	for f: Array in fgrid.get(Vector2i(floori(q.x / 6.0), floori(q.y / 6.0)), []):
		if Geometry2D.get_closest_point_to_segment(q, f[0], f[1]).distance_to(q) < r:
			return f
	return []


func _init() -> void:
	list = "--list" in OS.get_cmdline_user_args()
	Terrain.setup()
	for key: String in H.KEYS:
		feats[key] = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
		var t0 := Time.get_ticks_msec()
		var res: Dictionary = TileBuilder.build(feats[key], key)
		var t1 := Time.get_ticks_msec()
		var before := (res.parked as PackedFloat32Array).size() / 6
		res["parked0"] = before
		H.tidy(key, res)
		built[key] = res
		print("  tile %s built in %d ms, tidy %d ms, parked cars %d to %d" % [key, t1 - t0, Time.get_ticks_msec() - t1, before, res.parked.size() / 6])
	_houses()
	_gather()
	_twice()
	_heights()
	_floating()
	_roads()
	_ways()
	_parked()
	print("TEST hoo_join %s (%d failed)" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(1 if failed > 0 else 0)


# ---------------------------------------------------------------- what there is

func _houses() -> void:
	var n := 0
	var outs := 0
	var rule := 0
	for key: String in K.Data.HOUSES:
		for r: Array in K.Data.HOUSES[key]:
			if r[12] != "":
				rule += 1
				if K.off(r):
					continue
			if (r[10] as String).ends_with(";y"):
				continue                # made by the fronts
			var f := Vector2(r[5], r[6])
			var u := Vector2(f.y, -f.x)
			var m := Vector2(r[3], r[4])
			var nm := "%s %d,%d" % [r[2], r[0], r[1]]
			if r[2] == "out":
				outs += 1
			else:
				n += 1
			solids.append([m - f * float(r[8]) * 0.5, u, float(r[7]) * 0.5, float(r[8]) * 0.5, nm, r])
	print("  %d houses, %d small garages and sheds, %d houses of the Hoo-wide rule %s" % [n, outs, rule, "ON" if K.HOO_WIDE else "off"])


func _gather() -> void:
	var cells := {}
	for key: String in H.KEYS:
		for c: Callable in H.factories(key):
			cells[c.get_bound_arguments()[0]] = true
	for cell: Vector2i in cells:
		var k = H.gather(cell)
		kits.append(k)
		for b: Array in k.boxes:
			var xf: Transform3D = b[0]
			solids.append([v2(xf.origin), v2(xf.basis.x), b[1].x * 0.5, b[1].z * 0.5, "garage", xf])
		for l: Array in k.lines:
			if l[0] in GATES:
				continue
			for i in l[1].size() - 1:
				fences.append([l[1][i], l[1][i + 1], l[0]])
	for f: Array in fences:
		var r := Rect2(f[0], Vector2.ZERO).expand(f[1]).grow(2.0)
		for x in range(floori(r.position.x / 6.0), floori(r.end.x / 6.0) + 1):
			for z in range(floori(r.position.y / 6.0), floori(r.end.y / 6.0) + 1):
				fgrid.get_or_add(Vector2i(x, z), []).append(f)
	print("  %d cells, %d wall, hedge and fence pieces" % [kits.size(), fences.size()])


# ---------------------------------------------------------------- nothing twice

func _twice() -> void:
	var bad := []
	for i in solids.size():
		for j in range(i + 1, solids.size()):
			var a: Array = solids[i]
			var b: Array = solids[j]
			if (a[0] as Vector2).distance_to(b[0]) > 40.0 or (a[4] as String).get_slice(" ", 1) == (b[4] as String).get_slice(" ", 1) and a[4] != "garage":
				continue
			var o := overlap(corners(a), corners(b))
			if o > 1.5:
				bad.append("%s and %s share %.1f m2 near %.0f,%.0f" % [a[4], b[4], o, a[0].x, a[0].y])
	check("models_not_twice", bad)
	bad = []
	var all := 0
	for key: String in feats:
		for f in feats[key]:
			var t: Dictionary = f.get("t", {})
			if not t.has("building"):
				continue
			var p := TileBuilder._pts(f.p)
			if p.size() < 3 or LandmarkSets.skipped(p[0]):
				continue
			all += 1
			var mid := Vector2.ZERO
			for q in p:
				mid += q / p.size()
			for s: Array in solids:
				if (s[0] as Vector2).distance_to(mid) < 40.0:
					var o := overlap(p, corners(s))
					if o > 2.5:
						bad.append("mapped building %.1f,%.1f under %s: %.1f m2" % [p[0].x, p[0].y, s[4], o])
	check("no_mapped_building_under_a_model", bad, "(%d mapped buildings left in the four tiles)" % all)
	bad = []
	for q: Vector2 in H.SKIP:
		var n := 0
		for s: Array in solids:
			if s[4] == "garage" and box_dist(q, s) < 3.0:
				n += 1
			elif s[4] != "garage" and (s[4] as String).begins_with("out") and box_dist(q, s) < 0.5:
				n += 1
		if n != 1:
			bad.append("garage at %.1f,%.1f made %d times" % [q.x, q.y, n])
	check("each_shared_garage_once", bad, "(%d of them)" % H.SKIP.size())


# ---------------------------------------------------------------- heights

## Top of the raised lawns and drives at p, or the ground.
func stands_on(k, p: Vector2) -> float:
	var y := H.gy(p)
	var s: PackedVector3Array = k.solid
	var q := Vector2(p.x - k.o.x, p.y - k.o.z)
	for i in range(0, s.size(), 3):
		var a := s[i]
		if absf(a.x - q.x) > 4.0 or absf(a.z - q.y) > 4.0:
			continue
		var b := s[i + 1]
		var c := s[i + 2]
		var d := (b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z)
		if absf(d) < 0.0001:
			continue
		var u := ((q.x - a.x) * (c.z - a.z) - (c.x - a.x) * (q.y - a.z)) / d
		var v := ((b.x - a.x) * (q.y - a.z) - (q.x - a.x) * (b.z - a.z)) / d
		if u >= -0.02 and v >= -0.02 and u + v <= 1.02:
			y = maxf(y, a.y + u * (b.y - a.y) + v * (c.y - a.y) + k.o.y)
	return y


## The drawn triangles of roads, pavements and paths near Knights Road, by 4 m squares.
func drawn() -> Dictionary:
	var g := {}
	for key: String in built:
		for i in [TileBuilder.L_MINOR, TileBuilder.L_MAJOR, TileBuilder.L_PAVE, TileBuilder.L_FOOT]:
			var v: PackedVector3Array = built[key].layers[i][0]
			for o in range(0, v.size() - 2, 3):
				if H.road_at(v2(v[o])).w > 14.0:
					continue
				var r := Rect2(v2(v[o]), Vector2.ZERO).expand(v2(v[o + 1])).expand(v2(v[o + 2]))
				for x in range(floori(r.position.x / 4.0), floori(r.end.x / 4.0) + 1):
					for z in range(floori(r.position.y / 4.0), floori(r.end.y / 4.0) + 1):
						g.get_or_add(Vector2i(x, z), []).append([v[o], v[o + 1], v[o + 2]])
	return g


func drawn_at(g: Dictionary, p: Vector2) -> float:
	var top := -INF
	for q: Array in g.get(Vector2i(floori(p.x / 4.0), floori(p.y / 4.0)), []):
		var a: Vector3 = q[0]
		var b: Vector3 = q[1] - a
		var c: Vector3 = q[2] - a
		var d := b.x * c.z - c.x * b.z
		if absf(d) < 1e-6:
			continue
		var s := ((p.x - a.x) * c.z - c.x * (p.y - a.z)) / d
		var w := (b.x * (p.y - a.z) - (p.x - a.x) * b.z) / d
		if s >= 0.0 and w >= 0.0 and s + w <= 1.0:
			top = maxf(top, a.y + s * b.y + w * c.y)
	return top


func _heights() -> void:
	var bad := []
	var n := 0
	var worst := 0.0
	var g := drawn()
	for i in range(0, H.ROAD.size() - 3, 2):
		var a := Vector2(H.ROAD[i], H.ROAD[i + 1])
		var b := Vector2(H.ROAD[i + 2], H.ROAD[i + 3])
		for off in [-4.4, -2.5, 0.0, 2.5, 4.4]:
			var p: Vector2 = a.lerp(b, 0.4) + (b - a).orthogonal().normalized() * off
			var top := drawn_at(g, p)
			if top == -INF:
				continue
			n += 1
			var d := absf(top - H.gy(p))
			worst = maxf(worst, d)
			if d > 0.12:
				bad.append("%.1f,%.1f: asked %.2f, drawn %.2f" % [p.x, p.y, H.gy(p), top])
	check("street_heights_as_drawn", bad, "of %d, worst %.2f m" % [n, worst])
	bad = []
	var deep := []
	for s: Array in solids:
		if s[4] == "garage" or not s[5] is Array:
			continue
		var r: Array = s[5]
		if r[2] == "out":
			continue
		var y: float = K.floor_y(r)
		var f := Vector2(r[5], r[6])
		var u := Vector2(f.y, -f.x)
		var hi := -INF
		var lo := INF
		for e in 9:
			var q := Vector2(r[3], r[4]) + u * float(r[7]) * (e / 8.0 - 0.5)
			hi = maxf(hi, Terrain.ground(q.x + f.x * 0.4, q.y + f.y * 0.4))
			for back in [0.0, 0.5, 1.0]:
				var z: Vector2 = q - f * float(r[8]) * float(back)
				lo = minf(lo, Terrain.ground(z.x, z.y))
		# the models reach 1.4 m down, a plinth goes on below that
		var at := Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(f.x, 0, f.y)), Vector3(r[3], y, r[4]))
		var foot := 0.0
		for e in 5:
			for back in 3:
				foot = minf(foot, K._low(at, float(r[7]) * (e * 0.25 - 0.5), -float(r[8]) * back * 0.5))
		if y - lo > (1.5 if foot > -1.4 else 0.2 - foot):
			bad.append("%s stands %.2f m over the lowest ground at its walls" % [s[4], y - lo])
		if hi - y > 0.35:
			deep.append("%s: ground %.2f m over the floor at its front" % [s[4], hi - y])
	check("house_walls_reach_the_ground", bad)
	check("no_house_front_buried", deep)


func _floating() -> void:
	var bad := []
	var sunk := []
	var n := 0
	for k in kits:
		var stems := []             # trunks (their bushes are crowns)
		for xf: Transform3D in (k.inst.trunk[0] if k.inst.has("trunk") else []):
			stems.append(v2(xf.origin))
		var ivy := []
		for l: Array in k.lines:
			if l[0] == "ivy":
				ivy.append(l[1])
		var under := []             # walls and gravel boards: [a, b, top, bottom], near k.o
		for part: String in ["wall", "wallc", "base"]:
			for xf: Transform3D in (k.inst[part][0] if k.inst.has(part) else []):
				var tall := xf.basis.y.length() * (H._parts[part] as Mesh).get_aabb().end.y
				under.append([v2(xf.origin), v2(xf.origin + xf.basis.x), xf.origin.y + tall, xf.origin.y + xf.basis.x.y + tall, xf.origin.y])
		for part: String in k.inst:
			if not part in LOW:
				continue
			for xf: Transform3D in k.inst[part][0]:
				var o2 := v2(xf.origin)
				if part == "bush" and (stems.any(func(s): return o2.distance_to(s) < 0.1) or ivy.any(func(l): return Geometry2D.get_closest_point_to_segment(o2 + v2(k.o), l[0], l[l.size() - 1]).distance_to(o2 + v2(k.o)) < 0.3)):
					continue
				n += 1
				var box := (H._parts[part] as Mesh).get_aabb()
				var foot := Vector3.UP * box.position.y * xf.basis.y.length()
				var ends := [xf.origin + k.o]
				if part in ["wall", "wallc", "hedge", "panel", "picket", "rails", "railing", "gate"]:
					ends = [xf * Vector3(0.1, 0, 0) + k.o, xf * Vector3(0.9, 0, 0) + k.o]
				for e: Vector3 in ends:
					e += foot
					var y := stands_on(k, v2(e))
					var y0 := y
					for w: Array in under:
						if absf(w[0].x + k.o.x - e.x) < 4.0 and absf(w[0].y + k.o.z - e.z) < 4.0 and not part in ["wall", "wallc"]:
							var c := Geometry2D.get_closest_point_to_segment(v2(e - k.o), w[0], w[1])
							var top: float = lerpf(w[2], w[3], (w[0] as Vector2).distance_to(c) / maxf((w[0] as Vector2).distance_to(w[1]), 0.01)) + k.o.y
							if c.distance_to(v2(e - k.o)) < 0.35 and top < e.y + 0.3:
								y = maxf(y, top)
					# panels, rails and pickets hang on posts a hand above the ground; a railing may stand on its wall
					var room := 0.75 if part == "railing" else (0.3 if part in ["panel", "rails", "picket", "gate"] else (0.2 if part == "rock" else 0.12))
					if e.y - y > room:
						bad.append("%s %.2f m up at %.1f,%.1f" % [part, e.y - y, e.x, e.z])
						break
					var tall := xf.basis.y.length() * box.size.y
					# a wall may hold back a lawn: the lower of its two sides counts
					y = y0
					var way := v2(xf.basis.x).orthogonal().normalized() * 0.6
					if part in ["wall", "wallc", "pier", "pierc", "step"]:
						for s in [-1.0, 1.0]:
							y = minf(y, minf(stands_on(k, v2(e) + way * s), stands_on(k, v2(e) + way.orthogonal() * s)))
					if y - e.y > maxf(tall * 0.75, 0.35) and part != "rock":
						sunk.append("%s %.1f m high, %.2f m down at %.1f,%.1f" % [part, tall, y - e.y, e.x, e.z])
						break
	check("nothing_floats", bad, "of %d" % n)
	check("nothing_sunk", sunk)


# ---------------------------------------------------------------- roads, walkers, doors, drives, cars

func _roads() -> void:
	var roads := []
	for key: String in feats:
		for f in feats[key]:
			var t: Dictionary = f.get("t", {})
			if not t.has("highway") or t.highway in ["footway", "path", "steps", "cycleway", "service"]:
				continue
			var p := TileBuilder._pts(f.p)
			for i in p.size() - 1:
				roads.append([p[i], p[i + 1], t.get("name", "")])
	streets = roads
	var bad := []
	for k in kits:
		for part: String in k.inst:
			if not part in LOW:
				continue
			for xf: Transform3D in k.inst[part][0]:
				var q := v2(xf.origin + k.o)
				for r in roads:
					if Geometry2D.get_closest_point_to_segment(q, r[0], r[1]).distance_to(q) < 3.45:
						bad.append("%s at %.1f,%.1f on %s" % [part, q.x, q.y, r[2]])
						break
	for f: Array in fences:
		for r in roads:
			if Geometry2D.segment_intersects_segment(f[0], f[1], r[0], r[1]) != null:
				bad.append("%s across %s at %.1f,%.1f" % [f[2], r[2], f[0].x, f[0].y])
	check("carriageways_clear", bad)
	# the ways of the walkers: no wall, hedge, pole, lamp or bush on them
	bad = []
	var links := 0
	var posts := []
	for k in kits:
		for part: String in ["pole", "lamp_swan", "lamp_plain", "lamp_arm", "trunk", "bin", "cabinet", "gritbin", "bush", "ballbush", "pier", "pierc"]:
			if k.inst.has(part):
				for xf: Transform3D in k.inst[part][0]:
					var r := 0.12 if part in ["pole", "lamp_swan", "lamp_plain", "lamp_arm", "trunk"] else (0.3 if part not in ["bush", "ballbush"] else xf.basis.x.length() * 0.35)
					posts.append([v2(xf.origin + k.o), r, part])
	var seen := {}
	for key: String in built:
		var g = load("res://scripts/walk_graph.gd").new().build(built[key], feats[key], key)
		for i in g.pos.size():
			if H.road_at(v2(g.pos[i])).w > 7.0:
				continue
			for e in range(g.adj_start[i], g.adj_start[i + 1]):
				var j: int = g.adj[e]
				if j <= i or H.road_at(v2(g.pos[j])).w > 7.0:
					continue
				links += 1
				var a := v2(g.pos[i])
				var b := v2(g.pos[j])
				for f: Array in fences:
					if (f[0] as Vector2).distance_to(a) < 30.0:
						var c := Geometry2D.get_closest_points_between_segments(a, b, f[0], f[1])
						if c[0].distance_to(c[1]) < 0.35:
							seen["%s across a walker's way at %.0f,%.0f" % [f[2], c[1].x, c[1].y]] = 1
				for o: Array in posts:
					var d := Geometry2D.get_closest_point_to_segment(o[0], a, b).distance_to(o[0])
					if d < 0.3 + float(o[1]):
						seen["%s on a walker's way at %.1f,%.1f (%.2f m)" % [o[2], o[0].x, o[0].y, d]] = 1
				for s: Array in solids:
					if (s[0] as Vector2).distance_to(a) < 40.0 and Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), corners(s, 0.3)).size() > 0:
						seen["%s on a walker's way near %.0f,%.0f" % [s[4], a.x, a.y]] = 1
	bad = seen.keys()
	check("walkers_clear", bad, "(%d links)" % links)


## From q over free ground to the footway: true when there is a way for someone 0.5 m wide.
func reaches(q: Vector2, r: float) -> bool:
	var todo := [Vector2i.ZERO]
	var seen := {Vector2i.ZERO: true}
	var near := streets.filter(func(s): return Geometry2D.get_closest_point_to_segment(q, s[0], s[1]).distance_to(q) < 50.0)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_front()
		var p := q + Vector2(c) * 0.25
		for s in near:
			if Geometry2D.get_closest_point_to_segment(p, s[0], s[1]).distance_to(p) < 5.0:
				return true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var e: Vector2i = c + d
			if seen.has(e):
				continue
			seen[e] = true
			var z := q + Vector2(e) * 0.25
			if z.distance_to(q) > 45.0 or not fence_near(z, r).is_empty():
				continue
			var free := true
			for s: Array in near_solids:
				if box_dist(z, s) < r * 0.8:
					free = false
					break
			if free:
				todo.append(e)
	return false

var near_solids := []
var streets := []


func _ways() -> void:
	var bad := []
	var doors := 0
	var far := []
	var buried := {}
	for s: Array in solids:
		if s[4] == "garage" or (s[5] is Array and s[5][2] == "out"):
			continue
		var r: Array = s[5]
		var type: String = K.SPECIAL.get(Vector2i(r[0], r[1]), (r[2] as String).trim_suffix("_m"))
		var mir := -1.0 if (r[2] as String).ends_with("_m") else 1.0
		var f := Vector2(r[5], r[6])
		var u := Vector2(f.y, -f.x)
		var m := Vector2(r[3], r[4])
		if H.road_at(m).w > 30.0:
			far.append(s[4])
			continue
		near_solids = solids.filter(func(o): return (o[0] as Vector2).distance_to(m) < 45.0)
		var sx: float = float(r[7]) / (K.MODEL[type][0] if K.MODEL.has(type) else float(r[7]))
		for d: Array in K.DOORS.get(type, []):
			var x: float = d[0] * mir * sx
			var covered := false
			for a: Array in r[11]:
				if (a[0] == "patch" or (a[0] as String).begins_with("annex")) and a[3] < 0.0 and x > a[1] and x < a[2]:
					covered = true
			if covered:
				continue
			doors += 1
			var sill := m + u * x + f * 0.25
			var q := m + u * x + f * 1.0
			if d.size() > 2:                 # a door in an end wall
				sill = m + u * float(d[2]) * (float(r[7]) * 0.5 + 0.25) - f * float(d[0])
				q = sill + u * float(d[2]) * 0.75
			for k in kits:
				if absf(k.o.x - q.x) < H.CELL and absf(k.o.z - q.y) < H.CELL:
					var over: float = stands_on(k, sill) - K.floor_y(r)
					if over > 0.25:
						buried["%s door at %.1f,%.1f: %.2f m under the garden" % [s[4], q.x, q.y, over]] = 1
			if not reaches(q, 0.27):
				bad.append("%s door at %.1f,%.1f" % [s[4], q.x, q.y])
	check("every_door_has_a_way_to_the_footway", bad, "of %d (%d houses are set back over 30 m)" % [doors, far.size()])
	check("doors_above_the_garden", buried.keys())
	# drives: from the kerb straight in as far as they go, and out of each garage
	bad = []
	var n := 0
	for e: Array in H._kerbs():
		n += 1
		var c := H.road_at(e[0])
		var into: Vector2 = ((e[0] as Vector2) - Vector2(c.x, c.y)).normalized()
		var hit := {}
		var wide := minf(float(e[1]), 1.5) - 0.45
		for off in [-wide, 0.0, wide]:
			for step in 14:
				var p: Vector2 = e[0] + into.orthogonal() * off + into * (step * 0.25 - 0.6)
				var w := fence_near(p, 0.1)
				if not w.is_empty():
					hit[w[2]] = p
		if hit.size() > 0:
			bad.append("drive of %s at %.1f,%.1f: %s" % [e[2], e[0].x, e[0].y, hit])
	check("drives_open", bad, "of %d" % n)
	bad = []
	n = 0
	for s: Array in solids:
		if s[4] != "garage":
			continue
		n += 1
		var xf: Transform3D = s[5]
		var out := v2(xf.basis.z).normalized()
		for step in range(1, 7 if float(s[2]) * float(s[3]) < 3.2 else 13):      # a shed needs less room than a garage
			var p: Vector2 = s[0] + out * (float(s[3]) + step * 0.25)
			var w := fence_near(p, 0.15)
			var inside := ""
			for o: Array in solids:
				if o != s and box_dist(p, o) < 0.0:
					inside = o[4]
			if not w.is_empty() or inside != "":
				bad.append("garage at %.1f,%.1f: %s %.1f m before its door" % [s[0].x, s[0].y, w[2] if not w.is_empty() else inside, step * 0.25])
				break
		var g := Terrain.ground(s[0].x + out.x * (float(s[3]) + 0.3), s[0].y + out.y * (float(s[3]) + 0.3))
		if absf(xf.origin.y - 1.2 - g) > 0.25:
			bad.append("garage at %.1f,%.1f: floor %.2f m off the ground at its door" % [s[0].x, s[0].y, xf.origin.y - 1.2 - g])
	check("garage_doors_open_and_level", bad, "of %d" % n)


func _parked() -> void:
	var bad := []
	var n := 0
	var kerbs: Array = H._kerbs()
	var posts := []
	for k in kits:
		for part: String in ["pole", "lamp_swan", "lamp_plain", "lamp_arm", "trunk", "bollard", "hoop", "busflag", "cabinet"]:
			if k.inst.has(part):
				for xf: Transform3D in k.inst[part][0]:
					posts.append([v2(xf.origin + k.o), part])
	for key: String in built:
		var pk: PackedFloat32Array = built[key].parked
		for o in range(0, pk.size(), 6):
			var p := Vector2(pk[o], pk[o + 2])
			if H.road_at(p).w > 8.0:
				continue
			n += 1
			var along := Vector2(sin(pk[o + 3]), cos(pk[o + 3]))
			var b := [p, along, CAR.y, CAR.x, "car"]
			for f: Array in fences:
				if (f[0] as Vector2).distance_to(p) < 12.0 and Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([f[0], f[1]]), corners(b, 0.05)).size() > 0:
					bad.append("car %.1f,%.1f in a %s" % [p.x, p.y, f[2]])
			for q: Array in posts:
				if box_dist(q[0], b) < 0.1:
					bad.append("car %.1f,%.1f at a %s" % [p.x, p.y, q[1]])
			for s: Array in solids:
				if box_dist(p, s) < 2.4 and overlap(corners(b), corners(s)) > 0.02:
					bad.append("car %.1f,%.1f in %s" % [p.x, p.y, s[4]])
			for e: Array in kerbs:
				var d: Vector2 = e[0] - p
				if absf(d.dot(along)) < CAR.y + float(e[1]) - 0.35 and absf(d.cross(along)) < 6.0:
					bad.append("car %.1f,%.1f across a drive at %.1f,%.1f" % [p.x, p.y, e[0].x, e[0].y])
	check("parked_cars_fit", bad, "of %d on Knights Road" % n)