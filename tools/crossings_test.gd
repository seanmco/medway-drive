extends SceneTree
## Real crossings (2.3.2): their places, what is painted, and how people and traffic use them.
##   godot --headless --path . --script res://tools/crossings_test.gd                                       (places and paint)
##   godot --headless --fixed-fps 60 --path . --script res://tools/crossings_test.gd -- --live --mins=15    (Chatham and Rochester)
##   ... --place=0 one place; --none without any crossings, to compare; --seed=5; --load times one start of the game
const WG = preload("res://scripts/walk_graph.gd")
const SQUARES := ["-1_0", "-1_1", "-2_0", "-3_-1", "1_-4", "0_1"]
const PLACES := [["chatham", -380.0, 860.0], ["rochester", -1773.0, 24.0], ["zebra", -605.8, 698.2], ["hoo_zebra", 1241.5, -3369.4], ["junction", 21.9, 1074.8]]
var bad := 0
var mins := 2.0
var one := -1
var none := false
var sd := 5
var g: Node3D


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST crossings_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var live := false
	var load_only := false
	for a in OS.get_cmdline_user_args():
		if a == "--live": live = true
		if a == "--load": load_only = true
		if a == "--none": none = true
		if a.begins_with("--mins="): mins = float(a.substr(7))
		if a.begins_with("--place="): one = int(a.substr(8))
		if a.begins_with("--seed="): sd = int(a.substr(7))
	if none: WG.set_crossings([])
	if load_only: await _loading()
	elif live: await _live()
	else: _paint()
	print("TEST crossings done, %d failed" % bad)
	quit(1 if bad else 0)


# ---------- places and paint ----------

func _paint() -> void:
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/crossings.json"))
	var kinds := {}
	for c in list: kinds[c.kind] = int(kinds.get(c.kind, 0)) + 1
	check("counts", kinds.get("signals", 0) >= 240 and kinds.get("zebra", 0) >= 55 and kinds.get("plain", 0) >= 900, "%d: %s" % [list.size(), kinds])
	check("understood", WG.set_crossings(list) == list.size())
	Terrain.setup()
	load("res://scripts/house_kit.gd").warm()
	var n := 0
	var off := 0
	var askew := 0
	var worst := 0.0
	var low := 0.0
	var over := 0
	var pts := 0
	var want := 0
	var bare := 0
	var ms := 0.0
	for k: String in SQUARES:
		var ij := k.split("_")
		for c in list:
			if floori(c.p[0] / 1000.0) == int(ij[0]) and floori(c.p[1] / 1000.0) == int(ij[1]): want += 1
		var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % k))
		var res := TileBuilder.build(data, k)
		load("res://scripts/speed_humps.gd").apply(res, data, k)
		var gr = WG.new().build(res, load("res://scripts/lm_roch_a.gd").walk_feats(data, k), k)
		var road := TriangleMesh.new()
		var f := PackedVector3Array()
		for li in [TileBuilder.L_MINOR, TileBuilder.L_MAJOR]: f.append_array(res.layers[li][0])
		road.create_from_faces(f)
		for x in gr.crossings:
			n += 1
			var m := Vector2(x.pos.x, x.pos.z)
			if not gr.on_carriageway(m): off += 1
			var best := INF
			var along := 0.0
			for o in range(0, res.segs.size(), 7):
				if res.roads[int(res.segs[o + 4])][2] in WG.NO_CAR: continue
				var a := Vector2(res.segs[o], res.segs[o + 1])
				var b := Vector2(res.segs[o + 2], res.segs[o + 3])
				var d := Geometry2D.get_closest_point_to_segment(m, a, b).distance_to(m)
				best = minf(best, d)
				if d < (x.hw * 0.5 + 0.5 if x.dual else 1.0): along = maxf(along, absf((b - a).normalized().dot(x.dir)))      # (in a bend: to either piece)
			if along < 0.985:
				askew += 1
				print("  askew %.3f, %.2f m off, kind %d at %.1f,%.1f hw %.1f dual %s" % [along, best, x.kind, m.x, m.y, x.hw, x.dual])
		var t0 := Time.get_ticks_usec()
		if gr.shapes.is_empty(): bare += 1
		for c in gr.shapes:
			var s: Array = gr.shapes[c]
			for i in s[0].size():
				if s[3][i].x != 4.0: continue
				# corners, and for one in three the middle of the triangle
				var p: Vector3 = s[0][i] + Vector3(c.x * 250.0, 0.0, c.y * 250.0)
				if i % 3 == 1: p = (s[0][i - 1] + s[0][i] + s[0][i + 1]) / 3.0 + Vector3(c.x * 250.0, 0.0, c.y * 250.0)
				var hit := road.intersect_ray(p + Vector3.UP * 0.5, Vector3.DOWN)
				if hit.is_empty(): continue
				var h: float = p.y - hit.position.y
				pts += 1
				worst = maxf(worst, h)
				low = minf(low, h)
				if h > 0.03 or h < 0.0:
					over += 1
					if over % 6 == 1: print("  paint %.2f at %.1f,%.1f" % [h, p.x, p.z])
		ms += (Time.get_ticks_usec() - t0) / 1000.0
		Terrain.forget(int(ij[0]), int(ij[1]))
	check("all_stand", n >= want and want > 100, "%d in %d squares, %d in the list" % [n, SQUARES.size(), want])
	check("on_the_road", off == 0, "%d beside it" % off)
	check("square_to_it", askew == 0, "%d more than 10 degrees out" % askew)
	check("paint_height", pts > 1000 and over <= pts * 3 / 1000,      # (the steep edges of a speed hump under a zebra: 0.2 % of them)
		 "%d points, %.3f to %.3f m over the road, %d outside 0 to 0.03" % [pts, low, worst, over])
	check("drawn", bare == 0)


# ---------- the game ----------

func _game() -> void:
	seed(sd)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.menu.visible = false
	g.playing = true
	g.wanted.enabled = false
	g.police.enabled = false
	g.traffic._rng.seed = sd
	g.pedestrians._rng.seed = sd


func _loading() -> void:
	var t0 := Time.get_ticks_msec()
	root.position = Vector2i(-4000, 100)
	AudioServer.set_bus_mute(0, true)
	await _game()
	root.position = Vector2i(-4000, 100)
	await g._spawn_at(Vector2(-380.0, 860.0))
	await g._await_models()
	var t1 := Time.get_ticks_msec()
	for i in 200: await process_frame
	var ft := PackedFloat32Array()
	for i in 1500:
		Engine.max_fps = 0          # (the game caps itself at 60: no difference would show)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		var t := Time.get_ticks_usec()
		await process_frame
		ft.append((Time.get_ticks_usec() - t) / 1000.0)
	ft.sort()
	print("XING load none %s: %d ms to Chatham, frame ms median %.2f p95 %.2f p99 %.2f; drawing them worst %.2f ms" % [none, t1 - t0, ft[750], ft[1425], ft[1485], g.crossings.worst_us / 1000.0])


func _live() -> void:
	await _game()
	for k in PLACES.size():
		if one == k or (one < 0 and k < 2): await _place(k)


func _place(k: int) -> void:
	await g._spawn_at(Vector2(PLACES[k][1], PLACES[k][2]))
	await g._await_models()
	g.daynight.set_hour(13.0)
	g.car.freeze = true
	g.pedestrians.focus_override = g.car.global_position
	g.car.global_position.y += 60.0
	g.traffic.clear()
	g.pedestrians.clear()
	for i in 600: await process_frame
	var P: Node3D = g.pedestrians
	var T: Node3D = g.traffic
	var hits := []
	var before := PackedByteArray()
	before.resize(P.MAX_WALKERS)
	var cb := func(i: int, by_car: bool, s: float) -> void:
		if not by_car: return
		hits.append("%.1f" % s)
		var o := ""
		for c in T.cars:
			var r := Vector2(P._pos[i].x - c.position.x, P._pos[i].z - c.position.z)
			if r.length() < 8.0: o += " (%s %.1f m/s target %.1f bend %d, person ahead %.1f side %.1f)" % [c.style, c.speed, c.target_speed, c.next_bend(12.0), r.dot(c.f2), r.cross(c.f2)]
		print("  knocked at %.1f,%.1f %.1f m/s, was in state %d, crossing %d%s" % [P._pos[i].x, P._pos[i].z, s, before[i], P._xi[i], o])
	P.knocked.connect(cb)
	var st := PackedByteArray()
	st.resize(P.MAX_WALKERS)
	var real := 0
	var free := 0             # ... over a busy road without one
	var quiet := 0            # ... over a side street without one
	var by_kind := [0, 0, 0, 0, 0]
	var at := {}
	var longest := 0.0
	var where := ""
	var stands := 0
	var mv := 0.0
	var tot := 0.0
	var ft := PackedFloat32Array()
	var men := 0.0            # seconds of green man
	var ran := {}             # cars that drove over under a green man
	var over_line := {}       # cars that stopped on a crossing for its people or its red
	var stops := {}
	var zeb := {}             # cars that went over a zebra close to somebody on it
	var trace := []
	var frames := int(mins * 3600)
	P.reset_stats()
	for f in frames:
		var t := Time.get_ticks_usec()
		await process_frame
		ft.append((Time.get_ticks_usec() - t) / 1000.0)
		for i in P.MAX_WALKERS:
			var s: int = P._state[i]
			if s == 3 and st[i] != 3:
				if P._xi[i] >= 0:
					real += 1
					by_kind[P._graphs[P._xi[i] >> 12].crossings[P._xi[i] & 4095].kind] += 1
				elif String(g.nearest_road(Vector2(P._pos[i].x, P._pos[i].z), 0, true).get("road", ["", "", "residential"])[2]) in ["residential", "living_street", "unclassified"]: quiet += 1
				else: free += 1
			st[i] = s
			if s != 5: before[i] = s
		for c in T.cars:
			var q := Vector2(c.position.x, c.position.z)
			tot += 1.0
			if c.speed > 0.5: mv += 1.0
			var e: Array = at.get(c, [q, 0.0])
			if q.distance_to(e[0]) < 1.0:
				e[1] += 1.0 / 60.0
				if absf(e[1] - 60.0) < 0.009: _why(c)
				if absf(e[1] - 90.0) < 0.009:
					stands += 1
					trace.append("%.0f,%.0f" % [q.x, q.y])
				if e[1] > longest:
					longest = e[1]
					where = "%.0f,%.0f" % [q.x, q.y]
			else: e = [q, 0.0]
			at[c] = e
		if f % 60 == 0:
			for c in at.keys():
				if not is_instance_valid(c) or not T.cars.has(c): at.erase(c)
		if f % 3 != 0: continue
		for tk in P._key_slot:
			var slot: int = P._key_slot[tk]
			var gr = P._graphs[slot]
			for idx in gr.crossings.size():
				var x: Dictionary = gr.crossings[idx]
				if x.kind > 1 or absf(x.pos.x - PLACES[k][1]) > 190.0 or absf(x.pos.z - PLACES[k][2]) > 190.0: continue
				var man: bool = x.kind == 1 and P.crossing_lights(slot, idx).people
				if man: men += 0.05
				var on := []
				if x.kind == 0:
					for i in P.MAX_WALKERS:
						if P._state[i] == 3 and P._xi[i] == slot * 4096 + idx: on.append(P._pos[i])
				for c in T.cars:
					var r := Vector2(x.pos.x - c.position.x, x.pos.z - c.position.z)
					if r.length_squared() > 400.0 or absf(c.position.y - x.pos.y) > 4.0 or absf(c.f2.dot(x.dir)) < 0.8 or absf(r.cross(x.dir)) > x.hw: continue
					var ahead: float = r.dot(c.f2) - c.half_len      # from its front to the middle
					var id := "%d/%d" % [c.get_instance_id(), slot * 4096 + idx]
					if man and c.speed > 0.5 and ahead < 1.2 and ahead > -c.half_len * 2.0 - 1.2:
						if not ran.has(id): print("  green man and %s %.1f m/s, front %.1f m before the middle, %.1f across, at %.1f,%.1f hw %.1f dual %s own %s jn %s, %.1f s into it" % [c.style, c.speed, ahead, r.cross(x.dir), x.pos.x, x.pos.z, x.hw, x.dual, x.own, x.jn, P._clock - float(P._xsig[P._sig_of(slot * 4096 + idx)][1])])
						ran[id] = true
					if ahead > 0.0 and ahead < 7.0 and c.speed < 0.05 and (man or not on.is_empty()): stops[id] = ahead
					if ahead < 1.3 and ahead > -0.5 and c.speed > 1.0:
						for w: Vector3 in on:
							var v := Vector2(w.x - c.position.x, w.z - c.position.z)
							if absf(v.cross(c.f2)) < c.half_w + 0.6 and v.dot(c.f2) > 0.0: zeb[id] = true
	P.knocked.disconnect(cb)
	var beyond := 0
	for id in stops:
		if stops[id] < 1.4: beyond += 1
	ft.sort()
	print("XING %s none %s seed %d %.0f min: walkers over roads at real crossings %d (zebra %d, signals %d, island %d, plain %d, marked %d), elsewhere over busy roads %d, over side streets %d; cars %.0f, moving %.0f %%; longest stand %.0f s at %s, of 90 s %d %s; green man %.0f s, cars moving over then %d; cars stopped for a crossing %d, with the front on it %d; drove at somebody on a zebra %d; knocked %s; stops in all %d; frame ms median %.2f p95 %.2f p99 %.2f; crowd %.3f ms, drawing worst %.2f ms" % [
		PLACES[k][0], none, sd, mins, real, by_kind[0], by_kind[1], by_kind[2], by_kind[3], by_kind[4], free, quiet, tot / frames, 100.0 * mv / maxf(tot, 1.0), longest, where, stands, trace,
		men, ran.size(), stops.size(), beyond, zeb.size(), hits, T.crossing_stops, ft[frames / 2], ft[int(frames * 0.95)], ft[int(frames * 0.99)], P.avg_us() / 1000.0, g.crossings.worst_us / 1000.0])
	if none: return
	check(PLACES[k][0] + "_used", real > free * 1.5, "%d against %d" % [real, free])
	check(PLACES[k][0] + "_no_lasting_jam", stands <= 1 and longest < 150.0, "%.0f s" % longest)
	check(PLACES[k][0] + "_green_man_clear", ran.is_empty(), "%d" % ran.size())
	check(PLACES[k][0] + "_behind_the_line", beyond == 0, "%d of %d" % [beyond, stops.size()])
	check(PLACES[k][0] + "_zebra_given_way", zeb.is_empty(), "%d" % zeb.size())


## What a car that has stood for a minute stands for.
func _why(c) -> void:
	var P = g.pedestrians
	var T = g.traffic
	var q := Vector2(c.position.x, c.position.z)
	var s := "  stands: %s %d at %.1f,%.1f heading %.2f,%.2f waits for %d, give way %.1f, crossing turn %.1f, bend %d" % [c.style, c.get_instance_id() % 100000, q.x, q.y, c.f2.x, c.f2.y, c.waits_for % 100000,
		P.must_give_way(c.position, c.f2, 12.0, 0.0), T._crossing(c, T.cars.find(c)), c.next_bend(16.0)]
	var jn: Array = c.junction_ahead(70.0) if c.mode == "road" else []
	if not jn.is_empty(): s += ", junction %.1f m kind %d light %d" % [jn[0], jn[1].jk, T.signal_state(jn[1].jp, jn[1].get("ja", false)) if int(jn[1].jk) == 2 else -1]
	for i in P.MAX_WALKERS:
		var r := Vector2(P._pos[i].x, P._pos[i].z) - q
		if P._state[i] != 0 and r.length() < 9.0: s += " [person state %d ahead %.1f side %.1f, waiting %.0f s, crossing %d]" % [P._state[i], r.dot(c.f2), r.cross(c.f2), P._timer[i], P._xi[i]]
	for o in T.cars:
		if o != c and o.position.distance_to(c.position) < 9.0: s += " (%s %d %.1f ahead %.1f side)" % [o.style, o.get_instance_id() % 100000, (Vector2(o.position.x, o.position.z) - q).dot(c.f2), (Vector2(o.position.x, o.position.z) - q).cross(c.f2)]
	for x in P.crossings_near(c.position, 18.0): s += " {kind %d at %.1f,%.1f dir %.2f,%.2f hw %.1f lights %s waits %.1f on %.1f}" % [x.kind, x.pos.x, x.pos.z, x.dir.x, x.dir.y, x.hw, P.crossing_lights(x.slot, x.idx), P._clock - P._xwait.get(x.slot * 4096 + x.idx, -99.0), P._clock - P._xon.get(x.slot * 4096 + x.idx, -99.0)]
	print(s)