extends SceneTree
## Headless test of the traffic module (1.8.0) on a small made-up road network, without the game:
##   godot --headless --path . --script res://tools/traffic_test.gd
## Checks: every vehicle type builds; signals are found by rule; cars stop at red and never cross a
## red stop line uncommitted; cars give way at a T-junction; nobody drives into a person standing in
## the road; the pool reuses vehicles; a special vehicle chases a target; the step stays inside its budget,
## also in the first 5 s after a spawn; the far mesh equals CarModel.parked_mesh(); brake lamps, route lengths and
## the signals of unloaded tiles are kept right. Seeded, so every run drives the same traffic.

## Stand-in for main.gd: only what Traffic reads.
class FakeGame extends Node3D:
	var tiles := {}
	var playing := true
	var waiting_spawn := false
	var car: RigidBody3D
	var cam: Camera3D
	var car_entry: Node = null
	var player: Node3D = null


## Stand-in for car_entry.gd: only camera_on_foot().
class FakeEntry extends Node:
	var foot := false

	func camera_on_foot() -> bool:
		return foot


var fails := 0


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


## A 1 km tile: a secondary road east-west crossed by a tertiary (signals by rule), two residential
## T-junctions on the secondary, and a residential loop south of it.
func make_tile() -> Dictionary:
	var segs := PackedFloat32Array()
	var roads := []
	var grid := {}
	var lines := [
		[["A Street", "", "secondary", 7.0, 0, 2, false], [Vector2(100, 500), Vector2(900, 500)]],
		[["B Road", "", "tertiary", 7.0, 0, 2, false], [Vector2(500, 100), Vector2(500, 900)]],
		[["C Close", "", "residential", 6.0, 0, 2, false], [Vector2(300, 500), Vector2(300, 900)]],
		[["D Close", "", "residential", 6.0, 0, 2, false], [Vector2(700, 500), Vector2(700, 900)]],
		[["E Lane", "", "residential", 6.0, 0, 2, false], [Vector2(300, 900), Vector2(700, 900)]],
	]
	for ln in lines:
		var ri := roads.size()
		roads.append(ln[0])
		var a: Vector2 = ln[1][0]
		var b: Vector2 = ln[1][1]
		var n := int(a.distance_to(b) / 20.0)
		for i in n:
			var p := a.lerp(b, float(i) / n)
			var q := a.lerp(b, float(i + 1) / n)
			var si := segs.size() / TileBuilder.SEG
			segs.append_array(PackedFloat32Array([p.x, p.y, q.x, q.y, ri, 0.0, 0.0]))
			for cx in range(floori(minf(p.x, q.x) / 40.0), floori(maxf(p.x, q.x) / 40.0) + 1):
				for cz in range(floori(minf(p.y, q.y) / 40.0), floori(maxf(p.y, q.y) / 40.0) + 1):
					var k := Vector2i(cx, cz)
					if not grid.has(k):
						grid[k] = []
					grid[k].append(si)
	return {"state": "ready", "segs": segs, "roads": roads, "grid": grid, "heads": [], "i": 0, "j": 0}


var person := Vector3(600, 0, 500)
var people_on := false


func people(_centre: Vector3, _radius: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	if people_on:
		out.append(person)
		# others on the pavements, clear of the carriageway
		for i in 60:
			out.append(Vector3(150.0 + i * 12.0, 0.0, 506.0 if i % 2 == 0 else 494.0))
	return out


## Every vertex, normal, colour, index count and vertex format of the far mesh against CarModel.parked_mesh().
func check_far_mesh() -> void:
	var bad := []
	var styles: Array = CarModel.STYLES.keys() + CarModel.TRAFFIC_ONLY.keys()
	for st in styles:
		var a := TrafficCar.far_mesh(st)
		var b := CarModel.parked_mesh(st)
		if a.get_surface_count() != b.get_surface_count():
			bad.append("%s surfaces" % st)
			continue
		for s in b.get_surface_count():
			if a.surface_get_format(s) != b.surface_get_format(s) or a.surface_get_material(s) != b.surface_get_material(s):
				bad.append("%s %d format or material" % [st, s])
			var x := a.surface_get_arrays(s)
			var y := b.surface_get_arrays(s)
			var off := difference(x, y)
			if off > 0.002:
				bad.append("%s %d vertices differ by %.4f" % [st, s, off])
	check("far mesh is the parked mesh", bad.is_empty(), "%d styles %s" % [styles.size(), str(bad)])


## The largest difference between two surfaces' triangle corners taken in drawing order (metres, or units of
## normal / colour); INF when the triangle counts differ.
func difference(a: Array, b: Array) -> float:
	var oa := order(a)
	var ob := order(b)
	if oa.size() != ob.size():
		return INF
	var worst := 0.0
	for i in oa.size():
		var p := oa[i]
		var q := ob[i]
		worst = maxf(worst, (a[Mesh.ARRAY_VERTEX][p] as Vector3).distance_to(b[Mesh.ARRAY_VERTEX][q]))
		# normals are stored in 16 bits an axis, so they may differ by a hair
		worst = maxf(worst, (a[Mesh.ARRAY_NORMAL][p] as Vector3).distance_to(b[Mesh.ARRAY_NORMAL][q]) - 0.001)
		if b[Mesh.ARRAY_COLOR] != null:
			var c: Color = a[Mesh.ARRAY_COLOR][p]
			if not c.is_equal_approx(b[Mesh.ARRAY_COLOR][q]):
				worst = maxf(worst, 1.0)
	return worst


func order(arr: Array) -> PackedInt32Array:
	if arr[Mesh.ARRAY_INDEX] != null:
		return arr[Mesh.ARRAY_INDEX]
	return PackedInt32Array(range((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))


## TrafficCar skips CarModel.set_brake() when nothing changed: whatever else changes the lamps (lights, damage,
## the pool), the glow must be what set_brake() would give.
func check_brake_lamps(tr: Traffic) -> void:
	var c := TrafficCar.new(tr, Color.RED, 0, "hatch")
	tr.add_child(c)
	var bad := []
	var n := 0
	for what in ["", "", "lights on", "damage 80", "lights off", "lights on", "wreck", "repair", "pool", "lights off"]:
		match what:
			"lights on": CarModel.set_lights(c.parts, true)
			"lights off": CarModel.set_lights(c.parts, false)
			"damage 80": CarModel.set_damage(c.parts, 80.0, false)
			"wreck": CarModel.set_damage(c.parts, 100.0, true)
			"repair": CarModel.set_damage(c.parts, 0.0, false)
			"pool":
				c.park_in_pool()
				c.reuse(Color.BLUE, 1)
		for on in [true, true, false, false, true]:
			c._brake(on)
			var got: float = c.tail.emission_energy_multiplier
			CarModel.set_brake(c.parts, on, 3.5)
			n += 1
			if not is_equal_approx(got, c.tail.emission_energy_multiplier):
				bad.append("%s %s" % [what, on])
	c.free()
	check("brake lamps follow lights and damage", bad.is_empty(), "%d states %s" % [n, str(bad)])


## Unloaded tiles lose their signals, one tile per step, and get them back when the tile is loaded again.
func check_unload(g: FakeGame) -> void:
	var tr := Traffic.new()
	tr.game = g
	tr.set_physics_process(false)
	g.add_child(tr)
	tr.max_cars = 0
	for i in 5:
		g.tiles["far_%d" % i] = make_tile()
	for f in 400:
		tr._step(1.0 / 60.0)
	var had := tr._scanned.size()
	var most := 0
	var mine: Dictionary = g.tiles["0_0"]
	g.tiles.clear()
	for f in 60:
		var was := tr._scanned.size()
		tr._step(1.0 / 60.0)
		most = maxi(most, was - tr._scanned.size())
	var gone := tr._scanned.is_empty() and tr.signal_count() == 0 and tr._sig_tile.is_empty()
	g.tiles["0_0"] = mine
	for f in 60:
		tr._step(1.0 / 60.0)
	check("signals of unloaded tiles", had == 6 and most == 1 and gone and tr.signal_count() == 1,
		"%d tiles scanned, at most %d let go in a step, all gone %s, %d back after loading" % [had, most, gone, tr.signal_count()])
	tr.free()


## A car that finds no way on goes straight back to the pool; the step must not go on and build another.
func check_one_build(g: FakeGame) -> void:
	var keep: Dictionary = g.tiles
	var segs := PackedFloat32Array()
	var grid := {}
	for i in 60:           # 10 m one-way stubs all round, each a dead end
		var a := Vector2(520, 450) + Vector2.from_angle(i * TAU / 60.0) * 100.0
		segs.append_array(PackedFloat32Array([a.x, a.y, a.x + 10.0, a.y, 0, 0.0, 0.0]))
		var k := Vector2i(floori(a.x / 40.0), floori(a.y / 40.0))
		if not grid.has(k):
			grid[k] = []
		grid[k].append(i)
	g.tiles = {"0_0": {"state": "ready", "segs": segs, "roads": [["Stub", "", "residential", 6.0, 1, 1, false]], "grid": grid}}
	var tr := Traffic.new()
	tr.game = g
	tr.set_physics_process(false)
	g.add_child(tr)
	tr._rng.seed = 5
	var got := [0]
	tr.car_pooled.connect(func(_c): got[0] += 1)
	var most := 0
	for f in 600:
		var was: int = got[0]
		tr._step(1.0 / 60.0)
		most = maxi(most, int(got[0]) - was)
	check("one car built or placed per step", most == 1 and tr.cars.is_empty(), "%d dead ends tried, at most %d in a step" % [got[0], most])
	tr.free()
	g.tiles = keep

## 2.0.1: the first 5 s after a spawn or teleport, when every car, far mesh and signal is new. No physics step
## may take more than 4 ms. The machine may be busy, so the same start (same seed) is run five times and each step
## counts with its quickest time: a real stall is in the same step every time, a busy machine is not. Without a
## graphics card this cannot see a wait for one, so it also checks that nothing goes through
## CarModel.parked_mesh(), whose SurfaceTool.append_from() reads meshes back from the card (30 ms each).
func check_first_seconds(g: FakeGame) -> void:
	# the car bodies' shared meshes are made behind the loading screen (warmup.gd), not by traffic
	for st in CarModel.STYLES.keys() + CarModel.TRAFFIC_ONLY.keys():
		CarModel.body(Color(0.5, 0.5, 0.5), 1.0, false, st).root.free()
	var parked := CarModel._parked.size()
	var best := PackedInt32Array()
	best.resize(5 * 60)
	best.fill(1 << 30)
	var raw := []
	var count := []
	var signals := 0
	for run in 5:
		TrafficCar._far_meshes.clear()
		var tr := Traffic.new()
		tr.game = g
		tr.set_physics_process(false)
		g.add_child(tr)
		tr._rng.seed = 2001
		tr.max_cars = 60
		tr.set_people_provider(people)
		var w := 0
		for f in 5 * 60:
			var t0 := Time.get_ticks_usec()
			tr._step(1.0 / 60.0)
			var us := Time.get_ticks_usec() - t0
			best[f] = mini(best[f], us)
			w = maxi(w, us)
		raw.append(w)
		count.append(tr.cars.size())
		signals += tr.signal_count()
		tr.free()
	var worst := 0
	for f in best.size():
		if best[f] > best[worst]:
			worst = f
	check("no long step in the first 5 s", best[worst] < 4000 and count.min() == count.max() and int(count[0]) > 25,
		"worst step %d us (step %d), raw worst of each run %s us, cars after 5 s %s, signals %d in 5 runs" % [best[worst], worst, raw, count, signals])
	check("no mesh read back in a step", CarModel._parked.size() == parked and not TrafficCar._far_meshes.is_empty(),
		"%d far meshes made, %d parked meshes made" % [TrafficCar._far_meshes.size(), CarModel._parked.size() - parked])
	# the two ways of making the far mesh of a lofted style
	CarModel.force_loft = true
	CarModel._parked.clear()
	TrafficCar._far_meshes.clear()
	check_far_mesh()
	CarModel.force_loft = false
	CarModel._parked.clear()
	TrafficCar._far_meshes.clear()
	check_far_change()


## A modelled car far off: one mesh in its own paint and lamps, the beacons of the patrol car still flashing, nothing
## left on show underneath, and back again.
func check_far_change() -> void:
	var tr := Traffic.new()
	root.add_child(tr)
	tr.set_physics_process(false)
	var bad := []
	for st in ["civic", "police", "bus"]:
		var c := TrafficCar.new(tr, Color(0.7, 0.1, 0.1), 0, st)
		tr.add_child(c)
		c.set_far(true)
		if (c.parts.root as Node3D).visible or c.wheels[0].visible or not c._lod.visible:
			bad.append("%s far" % st)
		if c._lod.get_active_material(0) != c.parts.paint or c._lod.get_active_material(3) != c.parts.tail or c._lod.mesh.get_surface_count() != 4:
			bad.append("%s materials" % st)
		if st == "police" and (c.parts.beacons[0] as Array).size() != 4:
			bad.append("beacons")
		c.reuse(Color(0.1, 0.1, 0.7), 1)
		if not (c.parts.root as Node3D).visible or not c.wheels[0].visible or c._lod.visible:
			bad.append("%s near" % st)
	tr.free()
	check("far mesh of a modelled car", bad.is_empty(), str(bad))


var _started := false


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	# 1. vehicle types
	var built := 0
	for st in ["hatch", "van", "suv", "estate", "bus"]:
		var m := CarModel.body(Color(0.5, 0.5, 0.5), 1.0, false, st)
		var pm := CarModel.parked_mesh(st)
		var parts_n: int = (m.root as Node).find_children("*", "MeshInstance3D", true, false).size()
		if parts_n >= 7 and pm.get_surface_count() == (4 if m.get("glb", false) else 8):
			built += 1
		m.root.free()
	check("vehicle types build", built == 5, "%d of 5" % built)
	check("van and bus sizes", CarModel.roof_top("van") > 2.0 and CarModel.roof_top("bus") > 2.9 and float(CarModel.spec("bus").len) > 10.0 and not CarModel.STYLES.has("bus"),
		"van roof %.2f m, bus roof %.2f m, bus length %.1f m" % [CarModel.roof_top("van"), CarModel.roof_top("bus"), float(CarModel.spec("bus").len)])

	var g := FakeGame.new()
	root.add_child(g)
	g.tiles["0_0"] = make_tile()
	g.car = RigidBody3D.new()
	g.car.freeze = true
	g.add_child(g.car)
	g.car.global_position = Vector3(520, 0, 450)
	g.cam = Camera3D.new()
	g.add_child(g.cam)
	g.cam.global_position = Vector3(520, 40, 450)
	check_first_seconds(g)
	check_unload(g)
	check_one_build(g)
	var tr := Traffic.new()
	tr.game = g
	tr.set_physics_process(false)
	g.add_child(tr)
	tr.max_cars = 60
	tr.set_people_provider(people)
	tr._rng.seed = 2012
	check_brake_lamps(tr)
	var dt := 1.0 / 60.0

	# 2. run 90 s of traffic, watching the signal stop lines
	var red_runs := 0
	var crossings := 0
	var prev := {}
	var block := PackedInt64Array()      # time in each second after the first 10 s
	block.resize(80)
	var worst_us := 0
	var steps := 0
	var len_off := 0.0
	var max_cars := 0
	for f in 90 * 60:
		var t0 := Time.get_ticks_usec()
		tr._step(dt)
		var us := Time.get_ticks_usec() - t0
		if f > 600:
			block[mini((f - 600) / 60, 79)] += us
			worst_us = maxi(worst_us, us)
			steps += 1
		max_cars = maxi(max_cars, tr.cars.size())
		for c in tr.cars:
			if f % 60 == 0 and c.mode == "road":
				var sum := 0.0
				for sg in c.route:
					sum += TrafficCar._len(sg)
				len_off = maxf(len_off, absf(sum - c._rlen))
			var jn: Array = c.junction_ahead(70.0)
			if jn.is_empty() or int(jn[1].jk) != 2:
				prev.erase(c)
				continue
			var seg: Dictionary = jn[1]
			var sd: float = float(jn[0]) - float(seg.jb) - c.half_len
			var was: Array = prev.get(c, [])
			if not was.is_empty() and was[0] == seg.jp and was[1] > 0.05 and sd <= 0.05:
				crossings += 1
				if tr.signal_state(seg.jp, seg.ja) == 2 and c.jgo != seg.jp:
					red_runs += 1
			prev[c] = [seg.jp, sd]
	# a busy machine only adds time, so the quietest second counts (the traffic is as thick in all of them)
	block.sort()
	var avg := block[0] / 60.0
	var extra := 0
	while avg >= 2000.0 and extra < 120:     # never a quiet second yet: give the machine two more minutes of traffic
		extra += 1
		var t0 := Time.get_ticks_usec()
		for f in 60:
			tr._step(dt)
		avg = minf(avg, (Time.get_ticks_usec() - t0) / 60.0)
	check("route lengths kept", len_off < 0.01, "off by at most %.5f m" % len_off)
	check("signals found by rule", tr.signal_count() == 1, "%d signal junction(s)" % tr.signal_count())
	check("cars stop at signals", tr.signal_stops > 0, "%d stops, %d stop-line crossings" % [tr.signal_stops, crossings])
	check("nobody runs a red", red_runs == 0 and crossings > 0, "%d red runs" % red_runs)
	check("give way at T-junctions", tr.gave_way > 0, "%d give-way stops" % tr.gave_way)
	var close := 0
	for c in tr.cars:
		for o in tr.cars:
			if o != c and o.position.distance_to(c.position) < 2.5:
				close += 1
	check("no cars on top of each other", close / 2 <= 1, "%d overlapping pairs, %d cars (max %d)" % [close / 2, tr.cars.size(), max_cars])
	var kinds := {}
	for c in tr.cars:
		kinds[c.style] = int(kinds.get(c.style, 0)) + 1
	print("TEST info styles on the road: ", kinds)
	check("traffic step under 2 ms", avg < 2000.0, "average %.0f us in the quietest second, %.0f us in the middle one, worst %d us over %d steps with about %d cars, %d extra seconds" % [avg, block[40] / 60.0, worst_us, steps, tr.cars.size(), extra])

	# 3. someone standing in the road
	people_on = true
	var hits := 0
	var t_people := 0
	var n_people := 0
	for f in 40 * 60:
		var t0 := Time.get_ticks_usec()
		tr._step(dt)
		t_people += Time.get_ticks_usec() - t0
		n_people += 1
		for c in tr.cars:
			if c.mode != "road":
				continue
			var r := Vector2(person.x - c.position.x, person.z - c.position.z)
			var a := r.dot(c.f2)
			var l := absf(r.dot(Vector2(c.f2.y, -c.f2.x)))
			if absf(a) < c.half_len + 0.3 and l < c.half_w + 0.3:
				hits += 1
	check("cars stop for a person in the road", hits == 0 and tr.people_brakes > 0, "%d hits, %d brake events, step average %.0f us with 61 people" % [hits, tr.people_brakes, float(t_people) / n_people])
	people_on = false

	# 4. pool
	var made0 := TrafficCar.made
	var n0 := tr.cars.size()
	tr.clear()
	var pooled := tr.pooled()
	for f in 20 * 60:
		tr._step(dt)
	check("pool reuses vehicles", pooled >= n0 and TrafficCar.made - made0 < 10, "%d pooled after clear, %d new bodies for %d cars" % [pooled, TrafficCar.made - made0, tr.cars.size()])

	# 5. special vehicle chasing a target (no nav graph here, so it steers straight along the road)
	var target := Node3D.new()
	g.add_child(target)
	target.global_position = Vector3(860, 0, 500)
	var sp := tr.spawn_special("van", Vector3(160, 0, 503), Vector3(1, 0, 0))
	check("special vehicle on the road", sp != null and sp.mode == "road" and sp.special, "mode %s" % sp.mode)
	sp.set_chase(target)
	var d0 := sp.global_position.distance_to(target.global_position)
	for f in 45 * 60:
		tr._step(dt)
	var d1 := sp.global_position.distance_to(target.global_position)
	check("chase reaches the target", d1 < 15.0, "distance %.0f m -> %.1f m, mode %s" % [d0, d1, sp.mode])
	sp.set_road()
	var bus := tr.spawn_special("bus", Vector3(500, 0, 300), 0.0)
	check("special bus spawns", bus != null and bus.style == "bus", "")
	var before := tr.pooled()
	tr.release(sp)
	tr.release(bus)
	check("release returns to the pool", tr.pooled() == before + 2 and not tr.cars.has(sp), "")

	# 6. a special vehicle the player takes over (car_entry sets alive = false) leaves the world, and the
	#    car_pooled signal tells whoever owned it (police)
	var got := []
	tr.car_pooled.connect(func(c): got.append(c))
	var sp2 := tr.spawn_special("estate", Vector3(160, 0, 503), Vector3(1, 0, 0))
	var nsp: int = tr._n_special
	sp2.alive = false
	tr._step(dt)
	check("dead special vehicle removed", not tr.cars.has(sp2) and got.has(sp2) and tr._n_special == nsp - 1,
		"in cars %s, signalled %s, specials %d -> %d" % [tr.cars.has(sp2), got.has(sp2), nsp, tr._n_special])

	# 7. the player on foot standing in the road: traffic centres on them and brakes for them
	var ent := FakeEntry.new()
	g.add_child(ent)
	var walker := Node3D.new()
	g.add_child(walker)
	walker.global_position = Vector3(400, 0, 500.0)     # on the centre line of A Street, in the way of both lanes
	g.player = walker
	g.car_entry = ent
	ent.foot = true
	g.car.global_position = Vector3(520, 0, 820)       # the empty car parked elsewhere
	var foot_hits := 0
	var pb0 := tr.people_brakes
	for f in 30 * 60:
		tr._step(dt)
		for c in tr.cars:
			if c.mode != "road":
				continue
			var r := Vector2(walker.global_position.x - c.position.x, walker.global_position.z - c.position.z)
			if absf(r.dot(c.f2)) < c.half_len + 0.3 and absf(r.dot(Vector2(c.f2.y, -c.f2.x))) < c.half_w + 0.3:
				foot_hits += 1
	check("cars stop for the player on foot", foot_hits == 0 and tr.people_brakes > pb0, "%d hits, %d brake events" % [foot_hits, tr.people_brakes - pb0])
	ent.foot = false

	print("TEST traffic module: %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
