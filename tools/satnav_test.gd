extends SceneTree
# The sat nav's line: no route sets off to the next junction only to come back over itself, and the place on the line
# does not jump to a later part of the route that crosses over or under the road.
#   godot --headless --path . --script res://tools/satnav_test.gd
# Without Nav.follow (2.2.0 and before) the old rule is taken: the nearest of the next 400 pieces.
const CROSSING := Vector2(-7827, -1190)      # the slip road loops round and under its own motorway
const STARTS := [["s0620", Vector2(-2417.5, -4751.8), Vector2(-2515.9, -4711.8)],
	["s0639", Vector2(-2002.6, -992.9), Vector2(-2004.3, -862.3)],
	["s0672", Vector2(-432.6, 1371.3), Vector2(-490.4, 1453.8)]]
var nav: Nav
var ns: Script = load("res://scripts/nav.gd")
var fails := 0


func check(what: String, ok: bool, say := "") -> void:
	if not ok:
		fails += 1
	print("%s %s %s" % ["PASS" if ok else "FAIL", what, say])


## Metres of the line that run back over an earlier part of it.
func doubled(line: PackedVector2Array) -> float:
	var out := 0.0
	for i in line.size() - 1:
		var v := line[i + 1] - line[i]
		if v.length() < 0.3:
			continue
		var mid := (line[i] + line[i + 1]) * 0.5
		for j in i:
			var w := line[j + 1] - line[j]
			if w.length() > 0.3 and v.normalized().dot(w.normalized()) < -0.98 \
					and Geometry2D.get_closest_point_to_segment(mid, line[j], line[j + 1]).distance_to(mid) < 0.3:
				out += v.length()
				break
	return out


## A car 2 m left of the line, looked at every metre: the farthest the found place ran ahead of the true one.
func ran_ahead(line0: PackedVector2Array) -> float:
	var line := line0
	var at := 0.0
	var cut := 0
	var cum := PackedFloat32Array([0.0])
	for i in line0.size() - 1:
		cum.append(cum[-1] + line0[i].distance_to(line0[i + 1]))
	for i in line0.size() - 1:
		var L := cum[i + 1] - cum[i]
		if L < 0.01:
			continue
		var v := (line0[i + 1] - line0[i]) / L
		for j in ceili(L):
			var cp := line0[i] + v * j + Vector2(v.y, -v.x) * 2.0
			var bi := 0
			if ns.has_method("follow"):
				var h: Vector3 = ns.call("follow", line, at, cp)
				bi = int(h.x)
				at = h.z
			else:
				var best := INF
				for k in mini(line.size() - 1, 400):
					var d := Geometry2D.get_closest_point_to_segment(cp, line[k], line[k + 1]).distance_to(cp)
					if d < best:
						best = d
						bi = k
			cut += bi
			if bi > 0:
				line = line.slice(bi)
			var ahead := cum[cut] - cum[i] - j
			if ahead > 25.0:
				return ahead
	return 0.0


func _init() -> void:
	nav = Nav.new()
	nav.load_all()
	var graph := [nav.nodes.size(), nav.e_a.size(), nav.pts.size(), hash(nav.adj)]
	for s in STARTS:
		var h := nav.snap(s[1])
		var d := (nav.pts[h.k + 1] - nav.pts[h.k]).normalized()
		for side in [1, -1]:
			var r := nav.route(s[1], d * side, s[2])
			check("%s heading %+d" % [s[0], side], not r.is_empty() and doubled(r.pts) < 3.0 and ran_ahead(r.pts) == 0.0,
				"%.0f m, %.0f m of it back over itself, place ran ahead %.0f m" % [r.length, doubled(r.pts), ran_ahead(r.pts)])
	var over := nav.route(Vector2(-7771.35, -1175.6), Vector2(-1, 0), Vector2(-7374.5, -1222.3))
	var near := INF
	for p in over.pts:
		near = minf(near, p.distance_to(CROSSING))
	check("crossing at the M2 slip road", near < 60.0 and ran_ahead(over.pts) == 0.0, "%.0f m, place ran ahead %.0f m" % [over.length, ran_ahead(over.pts)])
	# on the bridge or under it, the road the car heads along is its road
	var wrong := 0
	var asked := 0
	for i in over.pts.size() - 1:
		var a: Vector2 = over.pts[i]
		var b: Vector2 = over.pts[i + 1]
		if a.distance_to(b) < 1.0 or a.distance_to(CROSSING) > 150.0:
			continue
		var v := (b - a).normalized()
		for j in int(a.distance_to(b)):
			var hit := nav.snap(a + v * j + Vector2(v.y, -v.x) * 3.5, v)
			asked += 1
			if absf((nav.pts[hit.k + 1] - nav.pts[hit.k]).normalized().dot(v)) < 0.7:
				wrong += 1
	check("the car's own road at the crossing", asked > 50 and wrong == 0, "%d of %d places took the other road" % [wrong, asked])
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var pool := []
	for e in nav.e_a.size():
		if nav.e_len[e] > 40.0 and nav.e_cls[e] < 4:
			pool.append(e)
	var n := 0
	var back := 0
	var jump := 0
	var off := 0.0
	while n < 80:
		var e: int = pool[rng.randi() % pool.size()]
		var o: int = pool[rng.randi() % pool.size()]
		var k: int = nav.e_p0[e] + rng.randi() % (nav.e_pn[e] - 1)
		var d := (nav.pts[k + 1] - nav.pts[k]).normalized() * (nav.e_dir[e] if nav.e_dir[e] != 0 else (1 if rng.randf() < 0.5 else -1))
		var r := nav.route(nav.pts[k].lerp(nav.pts[k + 1], 0.4), d, nav.pts[nav.e_p0[o]])
		if r.is_empty():
			continue
		n += 1
		if doubled(r.pts) > 3.0: back += 1
		if ran_ahead(r.pts) > 0.0: jump += 1
		for i in range(0, r.pts.size() - 1, 7):
			var mid: Vector2 = (r.pts[i] + r.pts[i + 1]) * 0.5
			off = maxf(off, mid.distance_to(nav.snap(mid).point))
	check("80 routes over the map: none back over itself", back == 0, "%d do" % back)
	check("80 routes over the map: the place never jumps", jump == 0, "%d do" % jump)
	check("80 routes over the map: along the road, no bend cut", off < 0.05, "at most %.3f m off" % off)
	check("the graph is as it was", graph == [nav.nodes.size(), nav.e_a.size(), nav.pts.size(), hash(nav.adj)])
	if ns.has_method("rejoin"):
		# round three sides of a block: driving along the last one, 100 m from the first
		var block := PackedVector2Array([Vector2.ZERO, Vector2(200, 0), Vector2(200, 100), Vector2(0, 100)])
		var late: Vector3 = ns.call("rejoin", block, Vector2(120, 97), Vector2.LEFT)
		check("a short cut is taken up again", int(late.x) == 2 and late.y < 4.0)
		check("but not a road driven the other way", (ns.call("rejoin", block, Vector2(120, 97), Vector2.RIGHT) as Vector3).y == INF)
	else:
		check("a short cut is taken up again", false, "no Nav.rejoin")
	# the lane rule the traffic and the test driver share
	var tc: Script = load("res://scripts/traffic_car.gd")
	var both := ["", "", "residential", 6.5, 0, 2, false]
	var one := ["", "", "motorway", 15.0, 1, 3, false]
	check("left lane", tc.has_method("lane_offset") and is_equal_approx(tc.call("lane_offset", both), 1.625) and is_equal_approx(tc.call("lane_offset", one), 5.0)
		and is_equal_approx(tc.call("lane_offset", one, 1), 0.0))
	print("satnav_test: %s" % ("ALL PASS" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)