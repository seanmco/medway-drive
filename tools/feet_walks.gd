extends SceneTree
## The 110 footpath walks (55 places, both ways) at a run and at a sprint. args: dumps-dir list-file(x,z per line) from to
var g: Node3D
var dir := ""
func _initialize() -> void:
	_run.call_deferred()
func lines(key: String) -> PackedFloat32Array:
	var f := FileAccess.open("%s/%s.fp" % [dir, key], FileAccess.READ)
	if f == null: return PackedFloat32Array()
	for k in 4:
		var n := f.get_32()
		f.seek(f.get_position() + n)
	return f.get_buffer(f.get_32()).to_float32_array()
func bands(q: Vector2, grow := 0.0) -> bool:
	for t in g.tiles.values():
		if t.state != "ready" or not t.has("below"): continue
		var b: PackedFloat32Array = t.below
		for i in range(0, b.size(), 5):
			if Geometry2D.get_closest_point_to_segment(q, Vector2(b[i], b[i + 1]), Vector2(b[i + 2], b[i + 3])).distance_to(q) < b[i + 4] + grow: return true
	return false
## [points, heights] of the way nearest c, from 8 m outside the bands on one side of c to 8 m outside on the other (at most 60 m each way)
func way(c: Vector2) -> Array:
	var best := INF
	var bs := 0
	var v := PackedFloat32Array()
	for di in [0, -1, 1]:
		for dj in [0, -1, 1]:
			var w := lines("%d_%d" % [floori(c.x / 1000.0) + di, floori(c.y / 1000.0) + dj])
			for o in range(0, w.size(), 8):
				var d := Geometry2D.get_closest_point_to_segment(c, Vector2(w[o], w[o + 1]), Vector2(w[o + 2], w[o + 3])).distance_to(c)
				if d < best - 0.01:
					best = d
					bs = o
					v = w
	var s0 := bs
	var s1 := bs
	while s0 >= 8 and absf(v[s0 - 6] - v[s0]) + absf(v[s0 - 5] - v[s0 + 1]) < 0.01: s0 -= 8
	while s1 + 8 < v.size() and absf(v[s1 + 2] - v[s1 + 8]) + absf(v[s1 + 3] - v[s1 + 9]) < 0.01: s1 += 8
	var pts: Array[Vector3] = []
	var at := 0
	for o in range(s0, s1 + 8, 8):
		var a := Vector3(v[o], v[o + 4], v[o + 1])
		var b := Vector3(v[o + 2], v[o + 5], v[o + 3])
		var L := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
		var n := maxi(1, ceili(L))
		for k in n: pts.append(a.lerp(b, float(k) / n))
		if o == bs: at = pts.size() - n / 2 - 1
	pts.append(Vector3(v[s1 + 2], v[s1 + 5], v[s1 + 3]))
	var out: Array[Vector3] = []
	var lo := at
	var clear := 0
	while lo > 0 and at - lo < 60 and clear < 8:
		lo -= 1
		clear = clear + 1 if not bands(Vector2(pts[lo].x, pts[lo].z)) else 0
	var hi := at
	clear = 0
	while hi < pts.size() - 1 and hi - at < 60 and clear < 8:
		hi += 1
		clear = clear + 1 if not bands(Vector2(pts[hi].x, pts[hi].z)) else 0
	for k in range(lo, hi + 1): out.append(pts[k])
	return [out, best]
func missing(c: Vector2, r: float) -> String:
	var o := ""
	for k in g.index:
		var ij: PackedStringArray = str(k).split("_")
		if ij.size() != 2 or not ij[0].is_valid_int(): continue
		if g._rect_dist(int(ij[0]), int(ij[1]), Vector3(c.x, 0, c.y)) > r: continue
		if not g.tiles.has(k) or g.tiles[k].state != "ready": o += str(k) + " "
	return o
func walk(pts: Array, mag: float, sprint: bool) -> String:
	var p: CharacterBody3D = g.player
	g.car_entry.start_on_foot(pts[0] + Vector3(0, 0.15, 0), 0.0)
	for i in 40: await physics_frame
	p.auto_sprint = sprint
	var k := 0
	var falls := 0
	var stops := 0
	var above := 0
	var air := 0
	var ticks := 0
	var where := ""
	var still := 0
	for i in 120 * 120:
		var q := Vector2(p.global_position.x, p.global_position.z)
		while k < pts.size() - 1 and q.distance_to(Vector2(pts[k].x, pts[k].z)) < 0.7: k += 1
		if k >= pts.size() - 1 and q.distance_to(Vector2(pts[k].x, pts[k].z)) < 0.8: break
		var d := Vector2(pts[k].x, pts[k].z) - q
		p.auto_move = Vector3(d.x, 0, d.y).normalized() * mag
		await physics_frame
		ticks += 1
		if not p.grounded: air += 1
		var q2 := Vector2(p.global_position.x, p.global_position.z)
		still = still + 1 if q2.distance_to(q) < 0.004 else 0
		var h: float = pts[maxi(k - 1, 0)].y
		var dy: float = p.global_position.y - h
		if dy < -1.5 or dy > 2.0 or still > 60:
			var what := "FELL" if dy < -1.5 else ("ABOVE" if dy > 2.0 else "STOP")
			if what == "FELL": falls += 1
			elif what == "STOP": stops += 1
			else: above += 1
			where += " %s@%.1f,%.1f,%.2f" % [what, q2.x, q2.y, dy]
			if what == "STOP" and p.get_slide_collision_count() > 0:
				where += "[%s]" % (p.get_slide_collision(0).get_collider() as Node).name
			if k == pts.size() - 1 or falls + stops + above > 12: break
			k = mini(k + 4, pts.size() - 1)
			still = 0
			p.global_position = pts[k] + Vector3(0, 0.15, 0)
			p.velocity = Vector3.ZERO
			for w in 10: await physics_frame
	p.auto_move = Vector3.ZERO
	p.auto_sprint = false
	return "len %d falls %d stops %d above %d air %.1f |%s" % [pts.size(), falls, stops, above, 100.0 * air / maxi(ticks, 1), where]
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	dir = a[0]
	var rows := FileAccess.get_file_as_string(a[1]).strip_edges().split("\n")
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.menu.visible = false
	g.playing = true
	g.load_r = 200.0
	g.unload_r = 400.0
	g.pedestrians.max_count = 0
	g.wanted.enabled = false
	for r in range(int(a[2]), mini(int(a[3]), rows.size())):
		var c := Vector2(float(rows[r].split(",")[0]), float(rows[r].split(",")[1]))
		g._spawn_at(c)
		var t0 := Time.get_ticks_msec()
		for i in 30: await process_frame
		while missing(c, 90.0) != "" and Time.get_ticks_msec() - t0 < 150000: await process_frame
		for i in 30: await process_frame
		if missing(c, 90.0) != "":
			print("NOTLOADED %d" % r)
			continue
		g.waiting_spawn = false
		g.load_screen.visible = false
		var w: Array = way(c)
		g.car.collision_layer = 0
		g.traffic.clear()
		g.traffic.set_physics_process(false)
		var pts: Array = w[0]
		for way_n in 2:
			for m in [["run", 0.75, false], ["sprint", 1.0, true]]:
				print("W %d %d %s (%.1f,%.1f) %s" % [r, way_n, m[0], c.x, c.y, await walk(pts, m[1], m[2])])
			pts.reverse()
		g.car_entry.start_in_car()
	print("WALKS DONE")
	quit()
