extends SceneTree
## Headless test of the speed humps (scripts/speed_humps.gd) on the real map tiles:
##   godot --headless --path . --fixed-fps 120 --script res://tools/speed_humps_test.gd
##   the rule on every tile of the map: how many humps, the same twice over, none doubled over a tile's edge, all on
##     residential streets clear of junctions, bridges, paths and bends (measured again here by brute force);
##   the three tiles with most humps built by TileBuilder: the hump's collision sits on the real road surface, rises
##     75 mm with no ledge, and the tile gains no arrays; cost of apply();
##   real Cars on those humps at 20 mph: a standard one clears it, a slammed one scrapes;
##   the traffic helpers. `--quick` stops the whole-map pass after 60 tiles;
## `--tile=1_0` builds and drives that tile only.
## Prints "TEST speed_humps PASS/FAIL (n failed of N checks)".

const Humps = preload("res://scripts/speed_humps.gd")
const Mods = preload("res://scripts/vehicle_mods.gd")
const MPH := 0.44704

var failed := 0
var checks := 0


func _initialize() -> void:
	_watchdog()
	_run.call_deferred()


func _watchdog() -> void:
	await create_timer(1200.0, true, true, true).timeout
	print("TEST speed_humps FAIL (timed out)")
	quit(2)


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _run() -> void:
	_test_tags()
	_test_traffic()
	var best := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tile="):
			best.append(a.substr(7))
	if best.is_empty():
		best = _test_map()
	for key: String in best:
		await _test_tile(key)
	_check(checks > 40, "the whole test ran")
	print("TEST speed_humps %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)


func _feats(key: String) -> Array:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	return d if d is Array else []


# ---------- tags and traffic ----------

func _test_tags() -> void:
	print("-- tags")
	var ok := {"highway": "residential", "name": "Any Street", "maxspeed": "20 mph"}
	_check(Humps.suits(ok), "a named 20 mph residential street suits")
	for bad: Dictionary in [{"bridge": "yes"}, {"tunnel": "yes"}, {"ref": "A2"}, {"bus": "yes"}, {"route": "bus"}, {"highway": "primary"},
			{"highway": "unclassified"}, {"surface": "sett"}, {"junction": "roundabout"}, {"traffic_calming": "no"}, {"access": "private"}]:
		var t := ok.duplicate()
		t.merge(bad, true)
		_check(not Humps.suits(t), "not with %s" % [bad])
	_check(Humps.suits({"highway": "residential", "traffic_calming": "hump"}), "a traffic_calming tag is enough")


func _test_traffic() -> void:
	print("-- traffic helpers")
	var plain := ["A", "", "residential", 6.5, 0, 2, false]
	_check(Humps.limit(plain, Vector2.ZERO, Vector2.RIGHT) == INF and Humps.lift(plain, Vector2.ZERO) == 0.0, "a road without humps: no limit, no lift")
	var r := plain.duplicate()
	r.append(PackedFloat32Array([100.0, 0.0, 1.0, 0.0]))
	for dir: float in [1.0, -1.0]:
		var x := 100.0 - 80.0 * dir
		var v := 10.5
		var at_hump := 0.0
		var hardest := 0.0
		while (x - 100.0) * dir < 30.0:
			var want := minf(10.5, Humps.limit(r, Vector2(x, -1.6 * dir), Vector2(dir, 0.0)))
			hardest = maxf(hardest, v - want)
			v = move_toward(v, want, 3.0 / 60.0)
			x += v * dir / 60.0
			if absf(x - 100.0) < 0.2:
				at_hump = v
		_check(at_hump < 7.0 and at_hump > 6.0 and v > 10.0 and hardest < 0.3, "heading %+.0f: %.1f mph over it, then back up to %.1f mph, gently (behind by at most %.2f m/s)" % [dir, at_hump / MPH, v / MPH, hardest])
	_check(is_equal_approx(Humps.lift(r, Vector2(100.0, 1.6)), Humps.HEIGHT) and Humps.lift(r, Vector2(102.0, 1.6)) == 0.0, "lift is 75 mm on top, 0 off it")


# ---------- the whole map ----------

## What plan() reads, straight from the tile's features (no surfaces built).
func _light(feats: Array) -> Dictionary:
	var segs := PackedFloat32Array()
	var roads := []
	var grid := {}
	for f in feats:
		var t: Dictionary = f["t"]
		var hw: String = t.get("highway", "")
		if not TileBuilder.ROAD.has(hw) or t.get("area", "") == "yes" or (f["p"] as Array).size() < 4:
			continue
		var p := TileBuilder._pts(f["p"])
		var e: Array = f.get("e", [])
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			TileBuilder._grid_add(grid, minf(a.x, b.x), minf(a.y, b.y), maxf(a.x, b.x), maxf(a.y, b.y), segs.size() / TileBuilder.SEG)
			segs.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, roads.size(), float(e[i]) * 0.1 if e.size() == p.size() else 0.0, float(e[i + 1]) * 0.1 if e.size() == p.size() else 0.0]))
		roads.append([t.get("name", ""), t.get("ref", ""), hw, TileBuilder.road_width(t, false), 1 if t.get("oneway", "") == "yes" else 0, int(t.get("lanes", "2")), false])
	return {"segs": segs, "roads": roads, "grid": grid}


func _test_map() -> Array:
	print("-- the rule on the whole map")
	var index: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/index.json"))
	var quick := "--quick" in OS.get_cmdline_user_args()
	var all := []
	var per := []
	var streets := {}
	var residential := 0.0
	var same := true
	var bad := {"type": 0, "road": 0, "path": 0, "bridge": 0}
	var slowest := 0
	for ki in (mini(60, index.size()) if quick else index.size()):
		var key: String = index[ki]
		var feats := _feats(key)
		var res := _light(feats)
		var t0 := Time.get_ticks_usec()
		var h := Humps.plan(res, feats, key)
		slowest = maxi(slowest, Time.get_ticks_usec() - t0)
		for f in feats:
			if f["t"].get("highway", "") == "residential":
				var p := TileBuilder._pts(f["p"])
				for i in p.size() - 1:
					residential += p[i].distance_to(p[i + 1])
		if h.is_empty():
			continue
		if ki % 10 == 0 and str(Humps.plan(res, feats, key)) != str(h):
			same = false
		per.append([h.size(), key])
		for q: Dictionary in h:
			all.append([q.p, key, q.name])
			streets[q.name] = true
			_audit(q, feats, res, bad)
	per.sort_custom(func(a, b): return a[0] > b[0])
	print("     %d humps on %d streets in %d tiles; %.0f km of residential street, one per %.1f km; slowest tile %.1f ms" % [
		all.size(), streets.size(), per.size(), residential / 1000.0, residential / 1000.0 / maxf(all.size(), 1.0), slowest / 1000.0])
	print("     most: %s" % [per.slice(0, 6)])
	_check(all.size() > (20 if quick else 150), "there are humps to find")
	_check(residential / maxf(all.size(), 1.0) > 500.0, "sparing: under two a kilometre of residential street")
	_check(same, "the same answer twice")
	_check(bad.type == 0, "all on residential streets with no A or B number")
	_check(bad.road == 0, "none within reach of a junction or drive (%d)" % bad.road)
	_check(bad.path == 0, "none where a path crosses (%d)" % bad.path)
	_check(bad.bridge == 0, "none by a bridge or railway (%d)" % bad.bridge)
	var close := 0
	var cells := {}
	for i in all.size():
		var p: Vector2 = all[i][0]
		var c := Vector2i(floori(p.x / 50.0), floori(p.y / 50.0))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for j in cells.get(c + Vector2i(dx, dz), []):
					if (all[j][0] as Vector2).distance_to(p) < 40.0 and all[j][2] == all[i][2]:
						close += 1
						print("     close: %s and %s %s" % [all[j], all[i], p.distance_to(all[j][0])])
		if not cells.has(c):
			cells[c] = []
		cells[c].append(i)
	_check(close == 0, "no two on one street within 40 m, over tile edges too (%d)" % close)
	var trials: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/time_trials.json"))
	var on := 0
	for tr: Dictionary in trials.trials:
		for g: Dictionary in tr.gates:
			for q in all:
				if (q[0] as Vector2).distance_to(Vector2(g.x, g.z)) < 15.0:
					on += 1
	_check(on == 0, "none at a time trial gate")
	var out := []
	for k in mini(3, per.size()):
		out.append(per[k][1])
	return out


## The placing rules again, by looking at every feature of the tile.
func _audit(q: Dictionary, feats: Array, res: Dictionary, bad: Dictionary) -> void:
	var road: Array = res.roads[q.road]
	if road[2] not in ["residential", "living_street"] or road[1] != "":
		bad.type += 1
	var c: Vector2 = q.p
	var S := TileBuilder.SEG
	var segs: PackedFloat32Array = res.segs
	for o in range(0, segs.size(), S):
		if int(segs[o + 4]) == q.road:
			continue
		var d := Geometry2D.get_closest_point_to_segment(c, Vector2(segs[o], segs[o + 1]), Vector2(segs[o + 2], segs[o + 3])).distance_to(c)
		if d < (6.9 if res.roads[int(segs[o + 4])][2] == "service" else 14.9):
			bad.road += 1
			break
	for f in feats:
		var t: Dictionary = f["t"]
		var foot: bool = TileBuilder.FOOT.has(t.get("highway", ""))
		var other: bool = t.get("bridge", "no") != "no" or (t.has("railway") and t.get("tunnel", "no") == "no")
		if not foot and not other:
			continue
		var p: Array = f["p"]
		if Vector2(p[0], p[1]).distance_to(c * 10.0) > 20000.0:
			continue
		for i in range(0, p.size() - 3, 2):
			var a := Vector2(p[i], p[i + 1]) * 0.1
			var b := Vector2(p[i + 2], p[i + 3]) * 0.1
			if other and Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) < 14.9:
				bad.bridge += 1
				return
			if foot and Geometry2D.segment_intersects_segment(a, b, c - (q.dir as Vector2) * 6.5, c + (q.dir as Vector2) * 6.5) != null:
				bad.path += 1
				return


# ---------- a built tile ----------

func _body(faces: PackedVector3Array, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	return body


func _ray(p: Vector2, y: float, mask: int) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 2.0, p.y), Vector3(p.x, y - 2.0, p.y), mask)
	var hit := root.world_3d.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		# a ray exactly along the edge two triangles share can slip between them: a real hole is wider than 4 mm
		q.from += Vector3(0.004, 0.0, 0.003)
		q.to += Vector3(0.004, 0.0, 0.003)
		hit = root.world_3d.direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else NAN


func _test_tile(key: String) -> void:
	print("-- tile %s" % key)
	var feats := _feats(key)
	var tb := Time.get_ticks_msec()
	var res := TileBuilder.build(feats, key)
	tb = Time.get_ticks_msec() - tb
	var keys := res.size()
	var sizes := [res.col.size(), res.layers[TileBuilder.L_MINOR][0].size(), res.layers[TileBuilder.L_MARK][0].size(), res.detail[0].size()]
	var t0 := Time.get_ticks_usec()
	var n: int = Humps.apply(res, feats, key)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var hv: PackedVector3Array = res.col.slice(sizes[0])
	var added := [hv.size() / 3, (res.layers[TileBuilder.L_MINOR][0].size() - sizes[1]) / 3, (res.layers[TileBuilder.L_MARK][0].size() - sizes[2]) / 3, (res.detail[0].size() - sizes[3]) / 3]
	print("     %d humps, %d signs, apply() %.1f ms after a build of %d ms; triangles added: collision %d, road %d, markings %d, signs %d" % [n, res.hump_signs.size(), ms, tb, added[0], added[1], added[2], added[3]])
	_check(n > 0 and res.humps.size() == n and res.size() - keys <= 2, "humps built")
	_check(added[0] == n * Humps.SLICES * 6 and added[1] == added[0] and added[2] > 0, "every array grew by what was asked")
	_check(res.hump_signs.size() >= 1, "signs stand")
	var in_car := 0
	for at: Vector2 in res.hump_signs:
		for k in range(0, res.parked.size(), 6):
			var ax := Vector2(sin(res.parked[k + 3]), cos(res.parked[k + 3]))
			var to := at - Vector2(res.parked[k], res.parked[k + 2])
			if absf(to.dot(ax)) < 2.3 and absf(to.cross(ax)) < 1.1:
				in_car += 1
	_check(in_car == 0, "no sign stands in a parked car (%d, of %d parked in the tile)" % [in_car, res.parked.size() / 6])
	var same := Humps.plan(_light(feats), feats, key)
	_check(same.size() == n, "the built tile has the humps the whole-map pass counts (%d and %d)" % [n, same.size()])
	for li in [TileBuilder.L_MINOR, TileBuilder.L_MARK]:
		_check(res.layers[li][0].size() == res.layers[li][1].size(), "layer %d: a colour for every corner" % li)
	_check(res.detail[0].size() == res.detail[1].size() and res.detail[0].size() == res.detail[2].size(), "signs: a normal and a colour for every corner")
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(_body(res.col.slice(0, sizes[0]), 1))
	world.add_child(_body(hv, 2))
	await physics_frame
	await physics_frame
	var off := 0.0
	var top_lo := INF
	var top_hi := 0.0
	var ledge := 0.0
	var holes := 0
	var slit := 0.0
	var open := 0
	for h: Dictionary in res.humps:
		var nr := Vector2(-h.dir.y, h.dir.x)
		for lane: float in [-0.25, 0.0, 0.25]:
			var prev := NAN
			for k in range(-60, 61):
				var u := k * 0.05
				var q: Vector2 = h.p + h.dir * u + nr * lane * h.w
				var base := _ray(q, h.y, 1)
				if is_nan(base):
					holes += 1
					var gap := 0.0
					for side: float in [-1.0, 1.0]:
						for mm in range(1, 200):
							if not is_nan(_ray(q + h.dir * side * mm * 0.001, h.y, 1)):
								gap += mm
								break
					# road_collision() leaves such slits where a road bends by under 2 degrees; the hump must close its own
					slit = maxf(slit, gap)
					if absf(u) < Humps.LENGTH * 0.5 - 0.01 and is_nan(_ray(q, h.y, 3)):
						open += 1
					continue
				var both := _ray(q, h.y, 3)
				# the finished road under the hump is where the hump thinks it is
				if absf(u) < Humps.LENGTH * 0.5:
					off = maxf(off, absf(base - (Humps.base(h, u) + 0.04)))
				if not is_nan(prev):
					ledge = maxf(ledge, absf(both - prev - h.grade * 0.05))
				prev = both
				if k == 0:
					top_lo = minf(top_lo, both - base)
					top_hi = maxf(top_hi, both - base)
	print("     road surface within %.0f mm of the hump's base; tops %.0f to %.0f mm; steepest 5 cm step %.1f mm" % [off * 1000.0, top_lo * 1000.0, top_hi * 1000.0, ledge * 1000.0])
	_check(open == 0 and slit < 60.0, "road under and round every hump (%d of %d rays fell in the road's own bend slits, at most %.0f mm wide; %d open on a hump)" % [holes, n * 363, slit, open])
	_check(off < 0.01, "sits on the finished road")
	_check(top_lo > 0.06 and top_hi < 0.09, "75 mm high")
	_check(ledge < 0.012, "no ledge")
	# two humps with a straight run at them
	var driven := 0
	for h: Dictionary in res.humps:
		if driven >= 2 or not _straight(h):
			continue
		driven += 1
		var a := await _drive(world, h, {})
		var b := await _drive(world, h, {"ride": -0.18})
		print("     %s, grade %.1f%%: standard at %.1f mph clears by %.0f mm, %d scrapes; slammed at %.1f mph lowest %.0f mm, %d scrapes, damage %.2f" % [
			h.name, h.grade * 100.0, a.mph, a.low * 1000.0, a.scrapes, b.mph, b.low * 1000.0, b.scrapes, b.damage])
		_check(a.past and a.scrapes == 0 and a.low > 0.01 and a.damage == 0.0 and absf(a.mph - 20.0) < 2.0, "a standard car clears it at 20 mph")
		_check(b.past and b.scrapes > 0 and b.damage > 0.0 and b.damage < 5.0, "a slammed car scrapes, and no worse")
	_check(driven > 0, "a hump with a straight run at it")
	world.queue_free()
	await physics_frame


## The surface runs straight and even from 16 m before the hump to 10 m past it.
func _straight(h: Dictionary) -> bool:
	for u: float in [-16.0, -12.0, -8.0, 8.0, 10.0]:
		for v: float in [-2.4, -0.8]:
			var y := _ray(h.p + h.dir * u + Vector2(-h.dir.y, h.dir.x) * v, h.y, 1)
			if is_nan(y) or absf(y - (h.y + h.grade * u + 0.04)) > 0.12:
				return false
	return true


func _drive(world: Node3D, h: Dictionary, mods: Dictionary) -> Dictionary:
	var car := Car.new()
	car.style = "civic"
	car.auto_input = true
	world.add_child(car)
	if not mods.is_empty():
		car.set_mods(Mods.from_dict(mods))
	car.collision_mask = 3
	var r := {"scrapes": 0, "low": INF, "mph": 0.0, "damage": 0.0, "past": false}
	var dir: Vector2 = h.dir
	var f3 := Vector3(dir.x, h.grade, dir.y).normalized()
	var left := Vector2(dir.y, -dir.x)
	var lane: Vector2 = h.p + left * h.w * 0.25
	var from := lane - dir * 14.0
	car.place(Vector3(from.x, h.y - h.grade * 14.0 + 0.4, from.y), Vector3(dir.x, 0.0, dir.y))
	car.brake_in = 1.0
	for i in 180:
		await physics_frame
	car.brake_in = 0.0
	car.scraped.connect(func(_p: Vector3, _s: float, _d: float) -> void: r.scrapes += 1)
	var dmg: float = car.damage
	car.linear_velocity = f3 * 20.0 * MPH
	var sp: Resource = car.spec
	for i in 600:
		await physics_frame
		car.throttle_in = clampf((20.0 * MPH - car.linear_velocity.length()) * 0.5, 0.0, 1.0)
		var p := Vector2(car.global_position.x, car.global_position.z)
		var u: float = (p - h.p).dot(dir)
		if absf(u) < 5.0:
			r.mph = maxf(r.mph, car.linear_velocity.length() / MPH)
			for x: float in [-sp.wheel_x - 0.09, 0.0, sp.wheel_x + 0.09]:
				var w: Vector3 = car.global_transform * Vector3(x, sp.underside_y, 0.0)
				var wu: float = (Vector2(w.x, w.z) - h.p).dot(dir)
				var wv: float = (Vector2(w.x, w.z) - h.p).dot(left)
				r.low = minf(r.low, w.y - (h.y + h.grade * wu + 0.04 + Humps.shape(wu, wv, h.w)))
		if u > 7.0:
			r.past = true
			break
	r.damage = car.damage - dmg
	car.queue_free()
	await physics_frame
	return r
