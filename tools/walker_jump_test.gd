extends SceneTree
## Do people walk like people? The whole game, headless: at five places every walker's position is taken down on every
## frame (the player parked for 90 s, then driving up and down the road for 90 s, by turns) and these are counted:
##   jump       a step no walker could take (more than walking, hurrying and jumping aside together)
##   popup      somebody appears (or vanishes) where the player can see: in the picture, within the drawing distance, no
##              wall between
##   entry      somebody steps on to a carriageway; "close" when a moving car would be there within 2 s
##   standing   somebody stands still for more than 2 s well inside a carriageway
## and the last part puts five made-up crossings of all kinds on a street grid (crossings_part()).
##   godot --headless --path . --fixed-fps 60 --script res://tools/walker_jump_test.gd [-- --place=0..4 --mins=10 --list --only-crossings]
## Without --place: two minutes at each of the five places, then the crossings.
const WalkGraph = preload("res://scripts/walk_graph.gd")
const Pedestrians = preload("res://scripts/pedestrians.gd")
const Layers = preload("res://scripts/layers.gd")

const PLACES := [["rochester_high_street", -1773.0, 124.0], ["chatham_centre", -380.0, 680.0], ["gillingham", 1300.0, 365.0],
	["hoo_street", 1997.0, -3353.0], ["main_road", 2046.0, 1941.0]]
const FAST := 3.6 + 3.8 + 0.7 + 0.6      # m/s: hurrying, jumping aside, drifting back, changing side: all at once
const NAMES := ["free", "walk", "wait", "cross", "idle", "down", "getup"]

var bad := 0
var g: Node3D
var peds: Node3D
var listing := false
var mins := 2.0


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST walker_jump_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var one := -1
	var only_x := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--place="): one = int(a.substr(8))
		if a.begins_with("--mins="): mins = float(a.substr(7))
		if a == "--list": listing = true
		if a == "--only-crossings": only_x = true
	if not only_x:
		seed(42)
		g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(g)
		for i in 5: await process_frame
		g.menu.visible = false
		g.playing = true
		peds = g.pedestrians
		peds._rng.seed = 42
		g.wanted.enabled = false
		g.police.enabled = false
		for k in PLACES.size():
			if one < 0 or one == k:
				peds.recrossed = 0
				await _place(k)
				print("RECROSSED %s %d straight back over the same road within 30 s" % [PLACES[k][0], peds.recrossed])
		g.queue_free()
		await process_frame
	if one < 0 or only_x:
		if ResourceLoader.exists("res://tools/walker_crossings_part.gd"):
			bad += await load("res://tools/walker_crossings_part.gd").new().run(self)
		else:
			check("crossings", false, "no crossings part")
	print("TEST walker_jump %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(1 if bad > 0 else 0)


## The road the player drives: from the nearest street on, straight on at every join, up to 500 m.
func _route(at: Vector2) -> PackedVector2Array:
	var ends := {}
	var best := INF
	var b0 := []
	for key in g.tiles:
		var t: Dictionary = g.tiles[key]
		if not t.has("segs") or t.get("state", "") != "ready" or not t.has("roads"): continue
		var s: PackedFloat32Array = t.segs
		for o in range(0, s.size() - 6, 7):
			if not WalkGraph.PAVE.has(str(t.roads[int(s[o + 4])][2])): continue
			var a := Vector2(s[o], s[o + 1])
			var b := Vector2(s[o + 2], s[o + 3])
			for e in [[a, b], [b, a]]:
				var c := Vector2i((e[0] as Vector2).round())
				if not ends.has(c): ends[c] = []
				ends[c].append(e)
			var d := Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at)
			if d < best:
				best = d
				b0 = [a, b]
	var out := PackedVector2Array(b0)
	var l := out[0].distance_to(out[1])
	while l < 500.0:
		var p := out[-1]
		var d := (p - out[-2]).normalized()
		var next := p
		var top := 0.3
		for e in ends.get(Vector2i(p.round()), []):
			var q: Vector2 = e[1]
			var k := d.dot((q - p).normalized())
			if k > top:
				top = k
				next = q
		if next == p: break
		out.append(next)
		l += p.distance_to(next)
	return out


func _hidden(cam: Camera3D, p: Vector3) -> bool:
	var head := p + Vector3.UP * 1.5
	if cam.global_position.distance_to(head) > Pedestrians.DRAW_R or not cam.is_position_in_frustum(head):
		return true
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, head, Layers.SIGHT_MASK)
	return not g.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Does a moving car reach p within `secs`? Returns the seconds, or INF.
func _car_time(p: Vector3, secs: float) -> float:
	var best := INF
	for c in g.traffic.cars:
		if not is_instance_valid(c) or c.speed < 1.5: continue
		var r := Vector2(p.x - c.position.x, p.z - c.position.z)
		var a: float = r.dot(c.f2)
		if a < 0.0 or absf(r.cross(c.f2)) > c.half_w + 1.2 or absf(p.y - c.position.y) > 3.0: continue
		best = minf(best, maxf(a - c.half_len, 0.0) / c.speed)
	return best if best < secs else INF


func _place(k: int) -> void:
	var nm: String = PLACES[k][0]
	await g._spawn_at(Vector2(PLACES[k][1], PLACES[k][2]))
	await g._await_models()
	g.daynight.set_hour(13.0)
	for i in 300: await process_frame
	g.traffic.clear()
	peds.clear()
	for i in 300: await process_frame
	var n: int = Pedestrians.MAX_WALKERS
	var was := PackedVector3Array(); was.resize(n)
	var st := PackedByteArray(); st.resize(n)
	var link := []; link.resize(n)
	var road := PackedByteArray(); road.resize(n)
	var still := PackedFloat32Array(); still.resize(n)
	var how := {}
	var jumps := 0
	var worst := 0.0
	var vjumps := 0
	var pops := 0
	var gone := 0
	var pop_d := [0, 0, 0]
	var entries := 0
	var close := 0
	var at := {"marked": 0, "mouth": 0, "midblock": 0, "off a crossing": 0}
	var stood := 0
	var knocks := [0]
	var hit := func(_i: int, by_car: bool, _s: float) -> void: knocks[0] += 1 if by_car else 0
	peds.knocked.connect(hit)
	var people := 0
	var close_by := 0
	peds.reset_stats()
	var route := _route(Vector2(PLACES[k][1], PLACES[k][2]))
	var ri := 0
	var ru := 0.0
	var way := 1
	var spawned := {}
	var walked := 0.0
	for i in n:
		st[i] = peds._state[i]
		was[i] = peds._pos[i]
		link[i] = Vector4i(peds._ga[i], peds._a[i], peds._g[i], peds._b[i])
	var frames := int(mins * 3600.0)
	var tw := Time.get_ticks_msec()
	for f in frames:
		if (f / 5400) % 2 == 1 and route.size() > 1:      # 90 s parked, 90 s driving at 10 m/s
			g.car.freeze = true
			ru += 10.0 / 60.0
			var a := route[ri]
			var b := route[ri + way]
			while ru > a.distance_to(b):
				ru -= a.distance_to(b)
				ri += way
				if ri + way < 0 or ri + way >= route.size(): way = -way
				a = route[ri]
				b = route[ri + way]
			var q := a.lerp(b, ru / maxf(a.distance_to(b), 0.01))
			var d := (b - a).normalized()
			q += Vector2(d.y, -d.x) * 1.7
			g.car.global_transform = Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y)), Vector3(q.x, Terrain.ground(q.x, q.y) + 0.6, q.y))
		await process_frame
		var cam: Camera3D = g.cam
		for i in n:
			var s: int = peds._state[i]
			var p: Vector3 = peds._pos[i]
			var o: int = st[i]
			var lk := Vector4i(peds._ga[i], peds._a[i], peds._g[i], peds._b[i])
			if s == 0:
				if o != 0:
					if not _hidden(cam, was[i]):
						gone += 1
						_note(how, "vanished from " + NAMES[o], "%s f%d walker %d %s, %.0f m from the camera" % [nm, f, i, was[i], cam.global_position.distance_to(was[i])])
				st[i] = 0
				road[i] = 0
				still[i] = 0.0
				continue
			people += 1
			close_by += 1 if g.car.global_position.distance_squared_to(p) < 10000.0 else 0
			if o == 0:
				if not _hidden(cam, p):
					pops += 1
					var d := cam.global_position.distance_to(p)
					pop_d[0 if d < 60.0 else (1 if d < 110.0 else 2)] += 1
					_note(how, "appeared", "%s f%d walker %d %s, %.0f m from the camera" % [nm, f, i, p, d])
			elif s != 5 and o != 5:
				var step := Vector2(p.x - was[i].x, p.z - was[i].z).length()
				walked += step
				if step > FAST / 60.0 + 0.004:
					jumps += 1
					worst = maxf(worst, step)
					var why := "same link"
					if lk != link[i]:
						why = "other link"
						if lk.x == link[i].z and lk.y == link[i].w and lk.z == link[i].x and lk.w == link[i].y: why = "turned round"
						elif lk.x != lk.z: why = "to another square"
						elif lk.y == lk.w: why = "stopped at a node"
					elif lk.y == lk.w: why = "after getting up"
					_note(how, "jump, %s, %s to %s%s" % [why, NAMES[o], NAMES[s], ", on a road link" if peds._flag[i] & 1 else ""], "%s f%d walker %d %.2f m to %s" % [nm, f, i, step, p])
				if absf(p.y - was[i].y) > 0.15 + step:
					vjumps += 1
					_note(how, "height jump", "%s f%d walker %d %.2f m, %s" % [nm, f, i, p.y - was[i].y, "turned" if lk != link[i] else "same link"])
			if (f + i) % 3 == 0:
				var gr = peds.graph_at(p.x, p.z)
				var on: bool = gr != null and s != 5 and gr.on_carriageway(Vector2(p.x, p.z), -0.3)
				if on and road[i] == 0 and o != 0 and o != 5 and s != 6:
					entries += 1
					var fl: int = peds._flag[i]
					var kind := "off a crossing"
					if fl & 1:
						kind = "marked" if fl & 2 else ("midblock" if fl & 16 else "mouth")
					at[kind] += 1
					var ct := _car_time(p, 2.0)
					if ct < 2.0:
						close += 1
						_note(how, "car close, %s, %s%s" % [kind, NAMES[s], ", hurrying" if peds._flee[i] > 0.0 else ""], "%s f%d walker %d %s car %.1f s away" % [nm, f, i, p, ct])
					if kind == "off a crossing":
						_note(how, "into the road, no crossing, %s, %s%s%s" % [NAMES[s], "to another square" if lk.x != lk.z else "a link", ", side %.1f" % peds._latc[i] if absf(peds._latc[i]) > 0.6 else "", ", jumping aside" if peds._off[i].length() > 0.4 else ""], "%s f%d walker %d %s" % [nm, f, i, p])
				road[i] = 1 if on else 0
				if on and s != 6 and Vector2(p.x - was[i].x, p.z - was[i].z).length() < 0.002 and gr.on_carriageway(Vector2(p.x, p.z), -1.0):
					still[i] += 3.0 / 60.0
					if still[i] > 2.0:
						stood += 1
						still[i] = -1000.0
						_note(how, "standing in the road, " + NAMES[s], "%s f%d walker %d %s" % [nm, f, i, p])
				else:
					still[i] = 0.0
			st[i] = s
			was[i] = p
			link[i] = lk
	peds.knocked.disconnect(hit)
	print("PLACE %s: %.0f min, %.0f people on average (%.0f within 100 m), %.1f km walked; jumps %d (longest %.2f m), height jumps %d; appeared in sight %d (<60 m %d, <110 m %d, further %d), vanished in sight %d; stepped into the road %d times %s, car within 2 s %d; stood in the road %d; hit by cars %d; crowd avg %.3f ms; traffic %d; wall %.0f s" % [
		nm, mins, people / float(frames), close_by / float(frames), walked / 1000.0, jumps, worst, vjumps, pops, pop_d[0], pop_d[1], pop_d[2], gone, entries, at, close, stood, knocks[0], peds.avg_us() / 1000.0, g.traffic.cars.size(), (Time.get_ticks_msec() - tw) / 1000.0])
	var keys := how.keys()
	keys.sort_custom(func(a, b): return how[a][0] > how[b][0])
	for w in keys:
		print("  %5d  %s   e.g. %s" % [how[w][0], w, how[w][1]])
	check(nm + "_no_jumps", jumps == 0 and vjumps == 0, "%d, longest %.2f m; %d in height" % [jumps, worst, vjumps])
	check(nm + "_nobody_pops_up", pops == 0 and gone == 0, "%d appeared, %d vanished" % [pops, gone])
	check(nm + "_looks_first", close * 50 <= entries, "%d of %d stepped out with a car within 2 s" % [close, entries])
	check(nm + "_uses_crossings", int(at["off a crossing"]) + int(at["midblock"]) <= entries / 5 and entries > 0, "%s" % at)
	check(nm + "_nobody_stands_in_road", stood == 0, "%d" % stood)


func _note(how: Dictionary, what: String, eg: String) -> void:
	if not how.has(what): how[what] = [0, eg]
	how[what][0] += 1
	if listing: print("EVENT %s: %s" % [what, eg])