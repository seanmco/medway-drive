extends SceneTree
## Roadblocks, spike strips and burst tyres (2.2) on real road data. Headless, seeded:
##   godot --headless --path . --script res://tools/police_roadblocks_test.gd
## Map tiles round Rochester Bridge, the Medway Tunnel, Blue Bell Hill and the A2 are built with TileBuilder (roads,
## and walls and road works as collision). The checks measure the block that was really built (the cars' own
## boxes and transforms) rather than trusting the module's own numbers:
##   - every named place takes a block at levels 3 and 5;
##   - drivers all over those roads: where a block comes, it is out of view as each piece appears, not on traffic,
##     far enough off in seconds, and a 2.03 m wide car fits through;
##   - traffic queues and never drives into a block; a car driven through the gap touches nothing;
##   - the strip is down in time, bursts the wheels that cross it and no others, and the gap is safe;
##   - clean-up when passed, when the level drops, on clear(), and no tick at level 0;
##   - a real Car on a flat plane with 0, 1, 2 and 4 flat tyres, then repaired.
## `traffic.gd` and `car.gd` do not have the 2.2 hooks yet, so HookTraffic and HookCar add exactly the lines of
## docs/INTEGRATE_2_2.md. Prints "TEST <name> PASS/FAIL ..." and "TEST police_roadblocks PASS/FAIL (n failed)".

const Blocks = preload("res://scripts/police_roadblocks.gd")
const TyreDamage = preload("res://scripts/tyre_damage.gd")
const Wanted = preload("res://scripts/wanted.gd")
const Police = preload("res://scripts/police.gd")
const Layers = preload("res://scripts/layers.gd")

const TILES := ["-3_-1", "-2_-1", "-3_0", "-1_-2", "0_-2", "-2_6", "-2_7", "-2_0", "-1_0", "0_1", "2_2", "7_3"]
const DT := 1.0 / 30.0
const CAR_HL := 2.4
const CAR_HW := 1.015       # the widest car the player can drive


class FakeGame extends Node3D:
	var tiles := {}
	var playing := true
	var waiting_spawn := false
	var car: Node3D
	var cam: Camera3D
	var traffic: Node
	var wanted: Node
	var police: Node
	var nav: Nav
	var daynight: Node = null
	var player: Node3D = null
	var car_entry: Node = null
	var hud: Node = null


class HookTraffic extends Traffic:
	var blocks: Node = null
	var hump := Vector2.INF        # a made-up crest for the test: 3 m of extra road height within 12 m

	func ground_at(p: Vector2, y_hint: float) -> float:
		return super(p, y_hint) + (3.0 if hump != Vector2.INF and p.distance_to(hump) < 12.0 else 0.0)

	func _target_speed(c: TrafficCar, ci: int, pp: Vector3) -> float:
		return minf(super(c, ci, pp), blocks.hold_speed(c) if blocks != null else INF)


class PlayerCar extends RigidBody3D:
	var top_speed := 50.0
	var wheels: Array[Node3D] = []
	var tyres := TyreDamage.new()

	func fwd() -> Vector3:
		return global_transform.basis.z


class HookCar extends Car:
	var tyres := TyreDamage.new()

	func _physics_process(delta: float) -> void:
		super(delta)
		if tyres.needs_apply() and not freeze:
			tyres.apply(self, delta)


var fails := 0
var frame := 0
var g: FakeGame
var tr: HookTraffic
var rb: Node
var w: Node
var car: PlayerCar
var rng := RandomNumberGenerator.new()
var pvel := Vector2.ZERO
var bench: HookCar
var bench_i := -1
var bench_f := 0
var bench_top: Array[float] = []
var bench_drift: Array[float] = []
var bench_turn: Array[float] = []
var bench_from := Vector3.ZERO
var bench_yaw := 0.0
var bench_sparks := 0
var slip0: Array[float] = []
const BENCH := [0, 1, 3, 15]


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame == 1:
		setup_world()
	elif frame == 4:
		layouts()
		named_places()
		spread()
		drive_through()
		strips()
		cleanup()
		strays()
		chased()
		live()
		start_bench()
	elif frame > 4 and step_bench():
		print("TEST police_roadblocks %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
		quit(1 if fails > 0 else 0)
	return false


func setup_world() -> void:
	rng.seed = 20261223
	seed(20261223)
	g = FakeGame.new()
	root.add_child(g)
	var t0 := Time.get_ticks_msec()
	for key in TILES:
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
		var res := TileBuilder.build(data if data is Array else [], key)
		g.tiles[key] = {"state": "ready", "segs": res.segs, "roads": res.roads, "grid": res.grid}
		for faces in [res.walls[0], res.col, res.parkcol]:
			var fv: PackedVector3Array = faces
			if fv.size() < 3:
				continue
			var body := StaticBody3D.new()
			body.collision_layer = Layers.WORLD
			body.collision_mask = 0
			var cs := CollisionShape3D.new()
			var sh := ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(fv)
			cs.shape = sh
			body.add_child(cs)
			g.add_child(body)
	print("TEST info: %d tiles built in %.1f s" % [g.tiles.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	g.nav = Nav.new()
	g.nav.load_all()
	car = PlayerCar.new()
	car.freeze = true
	car.collision_layer = Layers.CARS
	for p in [Vector3(-0.76, 0.3, 1.3), Vector3(0.76, 0.3, 1.3), Vector3(-0.76, 0.3, -1.3), Vector3(0.76, 0.3, -1.3)]:
		var n := Node3D.new()
		n.position = p
		car.add_child(n)
		car.wheels.append(n)
	g.add_child(car)
	g.car = car
	g.cam = Camera3D.new()
	g.cam.fov = 70.0
	g.cam.far = 3000.0
	g.add_child(g.cam)
	g.cam.make_current()
	tr = HookTraffic.new()
	tr.game = g
	tr.max_cars = 0
	g.add_child(tr)
	tr.set_physics_process(false)
	tr._rng.seed = 5
	g.traffic = tr
	w = Wanted.new()
	g.add_child(w)
	w.set_process(false)
	w.setup(g)
	g.wanted = w
	var pol := Police.new()
	g.add_child(pol)
	pol.set_physics_process(false)
	pol.setup(g)
	g.police = pol
	rb = Blocks.new()
	g.add_child(rb)
	rb.setup(g)
	check("no_tick_at_level_0", not rb.is_physics_processing())
	rb.set_physics_process(false)
	rb._rng.seed = 11
	tr.blocks = rb


# ---------- helpers ----------

func put_player(p: Vector2, dir: Vector2, v: float) -> void:
	var y := tr.ground_at(p, car.global_position.y)
	var f3 := Vector3(dir.x, 0.0, dir.y).normalized()
	car.global_transform = Transform3D(Basis.looking_at(-f3, Vector3.UP), Vector3(p.x, y, p.y))
	g.cam.global_transform = Transform3D(Basis.looking_at(f3 + Vector3(0.0, -0.12, 0.0), Vector3.UP), car.global_position - f3 * 6.0 + Vector3.UP * 2.4)
	pvel = dir.normalized() * v
	rb._pp = car.global_position
	rb._pv = pvel


func fresh(level: int) -> void:
	rb.clear()
	tr.clear()
	w.clear()
	if level > 0:
		w.set_level(level)
	rb.set_physics_process(false)


## The road he is on at p, height found from nothing (ground_at needs a hint).
func start_on(p: Vector2, dir: Vector2, v: float) -> bool:
	var seg := tr.seg_near(p, dir, 20.0)
	if seg.is_empty():
		return false
	car.global_position.y = lerpf(seg.ha, seg.hb, seg.frac)
	put_player((seg.a as Vector2).lerp(seg.b, seg.frac), ((seg.b as Vector2) - (seg.a as Vector2)).normalized(), v)
	return true


## Independent of the module: is a point in the picture, near enough to make out, with nothing in front?
func seen(p: Vector3) -> bool:
	if g.cam.global_position.distance_to(p) > 450.0 or not g.cam.is_position_in_frustum(p):
		return false
	var q := PhysicsRayQueryParameters3D.create(g.cam.global_position, p, Layers.SIGHT_MASK)
	return g.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Does the player's box at (centre, heading) overlap any vehicle's real box?
func touches(c: Vector2, f: Vector2, list: Array) -> bool:
	for k in list:
		var b := (k as Node3D).global_transform.basis.z
		var q := (k as Node3D).global_position
		if Police._obb_overlap(c, f, CAR_HL, CAR_HW, Vector2(q.x, q.z), Vector2(b.x, b.z).normalized(), k.half_len + 0.05, k.half_w):
			return true
	return false


## Place the rest of a site's pieces, looking at each as it appears. Returns how many could be seen.
func build_out() -> int:
	var bad := 0
	while not rb._todo.is_empty():
		var n: int = rb.cars.size()
		rb._place_next()
		if rb.cars.size() > n:
			var c: TrafficCar = rb.cars[n]
			for u in [Vector3(0.0, 1.5, 0.0), Vector3(0.0, 0.9, 2.2), Vector3(0.0, 0.9, -2.2)]:
				if seen(c.global_transform * u):
					bad += 1
					break
	return bad


## Independent of the module: from a driver's eyes at each 15 m of the stretch he needs to stop in, can he see the roof of one
## of the block's cars? Rays against the built roads and walls.
func seen_from_road(s: Dictionary) -> bool:
	var space := g.get_world_3d().direct_space_state
	var h: float = s.y
	var back := 15.0
	while back <= Blocks.see_need(s.v):
		var q: Vector2 = rb._walk_at(float(s.dist) - back)
		h = tr.ground_at(q, h)
		var side: Vector2 = s.s
		var ok := false
		for c in rb.cars:
			for lat in [0.0, float(s.w) * 0.25]:
				var from := Vector3(q.x + side.x * lat, h + 1.25, q.y + side.y * lat)
				var ray := PhysicsRayQueryParameters3D.create(from, c.global_position + Vector3.UP * 1.45, Layers.SIGHT_MASK)
				ok = ok or space.intersect_ray(ray).is_empty()
		if not ok:
			return false
		back += 15.0
	return true


## The widest clear lane through the built block in 10 cm steps, as the middle offsets a 2.03 m car can take.
func ways_through(s: Dictionary) -> int:
	var n := 0
	var lat: float = -float(s.w) * 0.5 + CAR_HW
	while lat <= float(s.w) * 0.5 - CAR_HW:
		var ok := true
		var x := -12.0
		while x < float(s.last) + 12.0 and ok:
			var p: Vector3 = Blocks.world(s, x, lat)
			ok = not touches(Vector2(p.x, p.z), s.d, rb.cars)
			x += 0.5
		if ok:
			n += 1
		lat += 0.1
	return n


# ---------- the checks ----------

func layouts() -> void:
	var bad := 0
	var n := 0
	for gap in [Blocks.GAP_3, Blocks.GAP_5]:
		for ow in [0, 1]:
			for lanes in [2, 3, 4]:
				for k in 40:
					var width := 7.4 + k * 0.19
					var l: Dictionary = Blocks.layout(width, ow, lanes, gap)
					if l.is_empty():
						continue
					n += 1
					if l.gr < -width * 0.5 or l.gl - l.gr < gap - 0.001 or (l.cars as Array).is_empty():
						bad += 1
	check("layouts", bad == 0 and n > 200, "%d road shapes, %d wrong" % [n, bad])
	check("one_lane_one_way_refused", Blocks.layout(8.0, 1, 1, 3.4).is_empty())


## Each named place takes a block when somebody drives at it, at level 3 and level 5.
func named_places() -> void:
	for pn in rb.pinches:
		var got := []
		for level in [3, 5]:
			var dirs := [pn.dir] if pn.dir != Vector2.ZERO else [Vector2(1.0, 0.3), Vector2(-1.0, -0.3)]
			for dir in dirs:
				fresh(level)
				# stand him on the road there and look along it from the place itself, whatever is in view
				if not start_on(pn.pos, dir, 15.0):
					continue
				var p := Vector2(car.global_position.x, car.global_position.z)
				var f := Vector2(car.fwd().x, car.fwd().z)
				var back := p - f * 40.0
				if not start_on(back, f, 15.0) or not rb.walk(Vector2(car.global_position.x, car.global_position.z), f, 400.0):
					continue
				var d := 22.0
				while d < 250.0:
					var at: Vector2 = rb._walk_at(d)
					if rb._pinch_at(at, f) == pn.name:
						var s: Dictionary = rb._shape_at(d, level, "block")
						if not s.is_empty() and rb._gap_open(s):
							got.append("L%d w%.1f" % [level, s.w])
							break
					d += 5.0
		check("place %s" % pn.name, got.size() >= 2, str(got))


## Drivers dropped on roads all over the tiles.
func spread() -> void:
	var asked := 0
	var found := {3: 0, 4: 0, 5: 0}
	var in_view := 0
	var on_traffic := 0
	var no_way := 0
	var narrow := 99
	var least_t := INF
	var least_m := INF
	var least_see := INF
	var over_crest := 0
	var worst_us := 0
	var total_us := 0
	var begin_us := 0
	var frames := 0
	var slow := 0
	var named := {}
	var names := ["-3_-1", "-1_-2", "0_-2", "-2_6", "-2_7", "0_1", "2_2", "7_3", "-2_0"]
	for k in 90:
		var key: String = names[k % names.size()]
		var t: Dictionary = g.tiles[key]
		var level: int = [3, 4, 5][k / names.size() % 3]
		var road: Array = []
		var a := Vector2.ZERO
		var b := Vector2.ZERO
		for tries in 200:
			var o: int = rng.randi() % (t.segs.size() / TileBuilder.SEG) * TileBuilder.SEG
			road = t.roads[int(t.segs[o + 4])]
			a = Vector2(t.segs[o], t.segs[o + 1])
			b = Vector2(t.segs[o + 2], t.segs[o + 3])
			if road[2] in ["primary", "secondary", "trunk", "tertiary"] and not Traffic.is_rb(road) and a.distance_to(b) > 1.0:
				break
		var dir := (b - a).normalized() * (-1.0 if road[4] < 0 or (road[4] == 0 and rng.randf() < 0.5) else 1.0)
		fresh(level)
		var v: float = float(Traffic.SPEED.get(road[2], 13.0)) * rng.randf_range(0.8, 1.3)
		if not start_on(a.lerp(b, 0.5), dir, v):
			continue
		tr.max_cars = 25
		for i in 60:
			tr._step(DT)
		tr.max_cars = 0
		asked += 1
		var s: Dictionary = {}
		for tries in 3:
			var t0 := Time.get_ticks_usec()
			rb.search_begin(car.global_position, pvel.normalized(), v, level, "block" if k % 4 != 3 else "strip")
			begin_us = maxi(begin_us, Time.get_ticks_usec() - t0)
			s = {}
			while rb.searching() and s.is_empty():
				t0 = Time.get_ticks_usec()
				s = rb.search_step()
				var us := Time.get_ticks_usec() - t0
				worst_us = maxi(worst_us, us)
				total_us += us
				frames += 1
				slow += 1 if us > 1000 else 0
			if not s.is_empty():
				break
			for i in 15:
				tr._step(DT)
		if s.is_empty():
			continue
		found[level] += 1
		if s.name != "":
			named[s.name] = true
		var others := tr.cars.duplicate()
		rb.place(s)
		in_view += build_out()
		for c in others:
			for q in rb.cars:
				var f := (c as TrafficCar).f2
				var qb := (q as Node3D).global_transform.basis.z
				if Police._obb_overlap(Vector2(c.position.x, c.position.z), f, c.half_len + 1.0, c.half_w + 0.3,
						Vector2(q.position.x, q.position.z), Vector2(qb.x, qb.z).normalized(), q.half_len, q.half_w) and absf(c.position.y - q.position.y) < 3.0:
					on_traffic += 1
		var n := ways_through(s)
		narrow = mini(narrow, n)
		if n == 0:
			no_way += 1
		least_m = minf(least_m, s.dist)
		least_t = minf(least_t, float(s.dist) / v)
		least_see = minf(least_see, float(s.sight) / float(s.v))
		if not seen_from_road(s):
			over_crest += 1
			print("TEST info: hidden from the road before it: %s at %s, level %d" % [s.hw, str(s.o), level])
	var got: int = found[3] + found[4] + found[5]
	check("finds_places", found[3] > 0 and found[4] > 0 and found[5] > 0, "%d of %d drivers (level 3: %d, 4: %d, 5: %d), named %s" % [got, asked, found[3], found[4], found[5], str(named.keys())])
	check("never_in_view_at_spawn", in_view == 0, "%d of %d sites had a car in view as it appeared" % [in_view, got])
	check("never_on_traffic", on_traffic == 0, "%d" % on_traffic)
	check("seen_from_the_road", over_crest == 0, "%d of %d hidden by a crest or a wall somewhere on the way up to them" % [over_crest, got])
	check("always_a_way_through", no_way == 0 and narrow > 0, "tightest leaves %.1f m of play for a 2.03 m wide car" % [(narrow - 1) * 0.1])
	check("reaction_time", least_t >= 7.99 and least_m >= 170.0 and least_see >= 2.5, "nearest %.0f m, %.1f s ahead; in sight %.1f s before it at least" % [least_m, least_t, least_see])
	print("TEST info: search, one place a frame: avg %.2f ms, worst %.2f ms, %d of %d over 1 ms; making the list: worst %.2f ms" % [total_us / 1000.0 / maxi(frames, 1), worst_us / 1000.0, slow, frames, begin_us / 1000.0])
	fresh(0)


## A block put d metres ahead on a known straight, whatever can be seen (the view rule has its own check).
func block_ahead(pos: Vector2, dir: Vector2, level: int, kind: String, v: float) -> Dictionary:
	fresh(level)
	if not start_on(pos, dir, v):
		return {}
	var p := Vector2(car.global_position.x, car.global_position.z)
	if not rb.walk(p, pvel.normalized(), 600.0):
		return {}
	var d := 170.0
	while d < 420.0:
		var s: Dictionary = rb._shape_at(d, level, kind)
		if not s.is_empty() and rb._sight_before(d, s.w) > 60.0 and rb._gap_open(s):
			s.v = v
			rb.place(s)
			build_out()
			return s
		d += 10.0
	return {}


## Traffic comes from both sides while the player drives up in his lane, moves over and goes through the gap.
func drive_through() -> void:
	for run in [[Vector2(-575, -1227) - Vector2(420, 42), Vector2(1.0, 0.1), 3, "tunnel road, one way, level 3"],
			[Vector2(-575, -1227) - Vector2(420, 42), Vector2(1.0, 0.1), 5, "tunnel road, one way, level 5"],
			[Vector2(7950, 3722), Vector2(-1.0, -0.3), 3, "A2 London Road, two way, level 3"],
			[Vector2(7950, 3722), Vector2(-1.0, -0.3), 5, "A2 London Road, two way, level 5"]]:
		var s := block_ahead(run[0], run[1], run[2], "block", 15.0)
		if s.is_empty():
			check("drive_through %s" % run[3], false, "no block")
			continue
		# queueing traffic: three behind the block's line, three oncoming
		var mine: Array = []
		for k in 3:
			for way in ([1.0, -1.0] if s.ow == 0 else [1.0]):
				var x: float = -70.0 - k * 16.0 if way > 0.0 else float(s.last) + 110.0 + k * 16.0
				var p3: Vector3 = Blocks.world(s, x, 0.0)
				var c := tr.spawn_special("civic", p3, (s.d as Vector2) * way)
				if c.mode != "road":
					tr.release(c)
					continue
				c.lane_pick = k % 2
				mine.append(c)
		var hit_block := 0
		var hit_player := 0
		var warned := [0.0]
		var cones := [0]
		var fw := func(_k: String, m: float, _p: Vector3) -> void: warned[0] = m
		var fc := func(_p: Vector3, _s: float) -> void: cones[0] += 1
		rb.block_warning.connect(fw)
		rb.cone_hit.connect(fc)
		var x := -165.0
		var lane: float = float(s.w) * 0.25
		var lat := lane
		var stopped := 0
		var steps := 0
		while x < float(s.last) + 60.0 and steps < 1500:
			steps += 1
			var goal: float = s.gc if x > -75.0 and x < float(s.last) + 5.0 else lane
			lat = move_toward(lat, goal, 2.4 * DT)            # a lane change of about 2 s
			x += (15.0 if x < -60.0 else 9.0) * DT
			var p3: Vector3 = Blocks.world(s, x, lat)
			car.global_position = p3
			rb._physics_process(DT)
			tr._step(DT)
			for c in mine:
				var qb: Vector3 = c.global_transform.basis.z
				if touches_box(c, qb):
					hit_block += 1
			if x > -70.0 and touches(Vector2(p3.x, p3.z), s.d, tr.cars):
				hit_player += 1
			if x > -1.0 and x < 0.0:
				stopped = 0
				for c in mine:
					if c.speed < 0.5:
						stopped += 1
		rb.block_warning.disconnect(fw)
		rb.cone_hit.disconnect(fc)
		check("drive_through %s" % run[3], hit_player == 0 and hit_block == 0 and warned[0] > 60.0,
			"road %.1f m, gap %.1f m; touches: player %d, traffic %d; %d of %d queued; warned %.0f m before; cones knocked %d" % [s.w, float(s.gl) - float(s.gr), hit_player, hit_block, stopped, mine.size(), warned[0], cones[0]])
		if s.ow == 0:
			check("traffic_queues %s" % run[3], stopped >= 3)
	fresh(0)


func touches_box(c: TrafficCar, qb: Vector3) -> bool:
	for k in rb.cars:
		var b := (k as Node3D).global_transform.basis.z
		var q := (k as Node3D).global_position
		if absf(q.y - c.position.y) < 3.0 and Police._obb_overlap(Vector2(c.position.x, c.position.z), Vector2(qb.x, qb.z).normalized(), c.half_len, c.half_w,
				Vector2(q.x, q.z), Vector2(b.x, b.z).normalized(), k.half_len, k.half_w):
			return true
	return false


## Drive at a strip at lateral offset `lat` and speed v. Returns [thrown s before, down s before, tyres burst mask].
func run_strip(v: float, use_gap: bool, shift := 0.0) -> Array:
	var s := block_ahead(Vector2(7950, 3722), Vector2(-1.0, -0.3), 3, "strip", v)
	if s.is_empty():
		return []
	car.tyres = TyreDamage.new()
	var thrown := [NAN]
	var xx := [-165.0]
	var f := func(_p: Vector3) -> void: thrown[0] = -xx[0] / v
	rb.strip_thrown.connect(f)
	var lat: float = s.gc if use_gap else float(s.w) * 0.25 + shift
	var down := NAN
	while xx[0] < 40.0:
		xx[0] += v * DT
		car.global_position = Blocks.world(s, xx[0], lat)
		rb._physics_process(DT)
		if is_nan(down) and rb.strip_down():
			down = -(xx[0] + CAR_HL) / v
	rb.strip_thrown.disconnect(f)
	return [thrown[0], down, car.tyres.to_mask(), s]


func strips() -> void:
	var least := INF
	var all := true
	for v in [8.0, 15.0, 22.0, 30.0]:
		var r := run_strip(v, false)
		if r.is_empty() or is_nan(r[1]) or r[2] != 15:
			all = false
			print("TEST info: strip at %.0f m/s: %s" % [v, str(r.slice(0, 3))])
			continue
		least = minf(least, r[1])
	check("strip_in_time", all and least >= Blocks.STRIP_REACT - 0.05, "8 to 30 m/s: lying flat %.1f s before the bumper at least" % least)
	var safe := run_strip(15.0, true)
	check("strip_gap_is_safe", not safe.is_empty() and safe[2] == 0, "burst mask %s" % str(safe[2] if not safe.is_empty() else "-"))
	# right wheels in the gap, left wheels over the spikes: only the left ones go
	var gl: float = safe[3].gl
	var part := run_strip(15.0, false, gl - float(safe[3].w) * 0.25)
	check("strip_per_wheel", not part.is_empty() and part[2] == 10, "half over it bursts mask %s (front left and rear left = 10)" % str(part[2]))
	fresh(0)


func cleanup() -> void:
	var s := block_ahead(Vector2(7950, 3722), Vector2(-1.0, -0.3), 5, "block", 15.0)
	var n: int = rb.cars.size()
	var gone := [0]
	rb.block_gone.connect(func() -> void: gone[0] += 1)
	# past it, and on until the camera has left it behind
	var x := -20.0
	while x < 200.0 and rb.active():
		x += 15.0 * DT
		put_player(Vector2(Blocks.world(s, x, s.gc).x, Blocks.world(s, x, s.gc).z), s.d, 15.0)
		rb._physics_process(DT)
	check("goes_when_passed", not rb.active() and n >= 2 and tr.cars.is_empty() and gone[0] == 1, "%d cars back in the pool by %.0f m past" % [n, x])
	# the level drops while he stands and watches: the cars drive off, nothing vanishes in view
	s = block_ahead(Vector2(7950, 3722), Vector2(-1.0, -0.3), 3, "block", 15.0)
	var at: Vector3 = Blocks.world(s, -45.0, float(s.w) * 0.25)
	put_player(Vector2(at.x, at.z), s.d, 0.0)
	rb._physics_process(DT)
	w.set_level(0)
	var popped := 0
	var t := 0.0
	while not rb.cars.is_empty() and t < 90.0:
		t += DT
		var had: Array = rb.cars.duplicate()
		tr._step(DT)
		rb._physics_process(DT)
		for c in had:
			if not rb.cars.has(c) and seen(c.global_position + Vector3.UP * 1.5) and c.global_position.distance_to(at) < 200.0:
				popped += 1
	check("cars_drive_off_when_level_drops", popped == 0 and rb.cars.is_empty(), "%d vanished in view; road clear of cars after %.0f s" % [popped, t])
	at = Blocks.world(s, -110.0, 0.0)
	put_player(Vector2(at.x, at.z), -s.d, 0.0)
	for i in 30:
		rb._physics_process(DT)
	check("cones_go_once_unseen", not rb.active())
	rb.set_physics_process(true)
	rb._physics_process(DT)
	check("no_tick_after_level_0", not rb.is_physics_processing())
	s = block_ahead(Vector2(7950, 3722), Vector2(-1.0, -0.3), 5, "block", 15.0)
	tr.clear()
	check("traffic_clear_is_safe", rb.cars.is_empty())
	rb.clear()
	check("clear", not rb.active() and tr.cars.is_empty())
	fresh(0)


## What the world may do to a standing block: a car that traffic puts down inside it, police switched off by a mission,
## a level that comes and goes, and cars that are used again.
func strays() -> void:
	var pol: Node = g.police
	var from := Vector2(7950, 3722)
	var way := Vector2(-1.0, -0.3)
	for run in [[3, -165.0], [5, -165.0], [5, -70.0], [5, -400.0]]:      # the last: far enough for it to drive out
		var level: int = run[0]
		var s := block_ahead(from, way, level, "block", 15.0)
		# an oncoming car made just past the block, in the lane the gap leads into
		var p3: Vector3 = Blocks.world(s, float(s.last) + 20.0, 0.0)
		var c := tr.spawn_special("civic", p3, -(s.d as Vector2))
		c.special = false
		tr._n_special -= 1
		var x: float = run[1]
		var lat: float = float(s.w) * 0.25
		var hits := 0
		while x < float(s.last) + 60.0:
			var goal: float = s.gc if x > -75.0 and x < float(s.last) + 5.0 else float(s.w) * 0.25
			lat = move_toward(lat, goal, 2.4 * DT)
			x += (15.0 if x < -60.0 else 9.0) * DT
			var at: Vector3 = Blocks.world(s, x, lat)
			put_player(Vector2(at.x, at.z), s.d, 15.0)
			rb._physics_process(DT)
			tr._step(DT)
			if touches(Vector2(at.x, at.z), s.d, tr.cars):
				hits += 1
		check("stray_in_the_way_out level %d, he is %.0f m off" % [level, -run[1]], hits == 0, "touched for %d frames" % hits)
	# a crest between him and the block
	var s3 := block_ahead(from, way, 3, "block", 15.0)
	var flat: bool = rb._no_crest(s3)
	tr.hump = rb._walk_at(float(s3.dist) - 30.0)
	check("crest_refused", flat and not rb._no_crest(s3))
	tr.hump = Vector2.INF
	# a search left over from before does not place a block when the level comes back
	fresh(3)
	start_on(from, way, 15.0)
	rb.search_begin(car.global_position, pvel.normalized(), 15.0, 3, "block")
	var had: bool = rb.searching()
	w.set_level(0)
	w.set_level(3)
	check("old_search_forgotten", had and not rb.searching())
	# a mission switches the police off
	var s2 := block_ahead(from, way, 3, "block", 15.0)
	pol.enabled = false
	for i in 20:
		rb._physics_process(DT)
	check("ends_when_police_are_off", not s2.is_empty() and (not rb.active() or rb.site.state != "up"))
	pol.enabled = true
	# cars taken away while they drive off are clean when they are used again
	s2 = block_ahead(from, way, 3, "block", 15.0)
	var at2: Vector3 = Blocks.world(s2, -45.0, float(s2.w) * 0.25)
	put_player(Vector2(at2.x, at2.z), s2.d, 0.0)
	w.set_level(0)
	var used: Array = rb.cars.duplicate()
	for i in int(9.0 / DT):
		rb._physics_process(DT)
	var off := 0
	for c in used:
		off += 1 if c.has_meta("block_off") else 0
	tr.clear()
	rb.clear()
	var left := 0
	for c in used:
		left += 1 if c.has_meta("block_off") else 0
	check("used_cars_are_clean", off > 0 and left == 0, "%d driving off, %d still marked in the pool" % [off, left])
	fresh(0)


## Three units behind him at level 5 as he goes through a double block: nobody rams him, no spin-out at the block.
func chased() -> void:
	var pol: Node = g.police
	for level in [3, 5]:
		var s := block_ahead(Vector2(7950, 3722), Vector2(-1.0, -0.3), level, "block", 15.0)
		var x := -165.0
		var lat: float = float(s.w) * 0.25
		pol.clear()
		var tries := 0
		while pol.units.size() < 3 and tries < 40:
			tries += 1
			pol._spawn_unit(car.global_position, level)
		for k in pol.units.size():
			var u: Dictionary = pol.units[k]
			u.car.start_free(Blocks.world(s, x - 22.0 - k * 14.0, lat), s.d)
			u.car.speed = 14.0
			u.pit_cd = 0.0
			pol._go_chase(u, car)
		var rams: int = pol.rams
		var pits_near := 0
		var held := true               # police.gd's pause between spin-outs is kept running at the block
		var through := 0
		var clip := 0
		var steps := 0
		while x < float(s.last) + 120.0:
			steps += 1
			var goal: float = s.gc if x > -75.0 and x < float(s.last) + 5.0 else float(s.w) * 0.25
			lat = move_toward(lat, goal, 2.4 * DT)
			x += (15.0 if x < -60.0 or x > float(s.last) + 10.0 else 10.0) * DT
			var at: Vector3 = Blocks.world(s, x, lat)
			put_player(Vector2(at.x, at.z), s.d, 15.0)
			var pits: int = pol.pits + pol.pit_warns
			pol._spawn_t = 9.0
			pol._physics_process(DT)
			rb._physics_process(DT)
			tr._step(DT)
			if x > -60.0 and x < float(s.last) + 10.0:
				pits_near += pol.pits + pol.pit_warns - pits
				held = held and pol._pit_gap_t > 0.0
			for u in pol.units:
				if rb.site.has("o") and touches_box(u.car, u.car.global_transform.basis.z):
					clip += 1
		for u in pol.units:
			var r: float = (Vector2(u.car.position.x, u.car.position.z) - (s.o as Vector2)).dot(s.d)
			through += 1 if r > float(s.last) else 0
		check("chased_through level %d" % level, pol.units.size() >= 2 and pol.rams == rams and pits_near == 0 and held,
			"%d units: %d rams, %d spin-outs at the block, %d units got through too, %d frames of a unit touching a block car" % [pol.units.size(), pol.rams - rams, pits_near, through, clip])
	pol.clear()
	fresh(0)


## Nothing called by hand: level 3 is set, he drives along, and the module's own tick finds, builds and removes.
func live() -> void:
	fresh(0)
	start_on(Vector2(-950, -1266), Vector2(1.0, 0.1), 15.0)
	var seen_n := 0
	var first := -1.0
	var ahead := 0.0
	var count := [0]
	rb.block_placed.connect(func(_k: String, _p: Vector3) -> void: count[0] += 1)
	w.set_level(3)
	var on: bool = rb.is_physics_processing()
	rb.set_physics_process(false)
	rb.walk(Vector2(car.global_position.x, car.global_position.z), pvel.normalized(), 3000.0)
	var way: PackedVector2Array = rb._w_p.duplicate()
	var i := 0
	var t := 0.0
	var gone_t := -1.0
	while t < 150.0 and i < way.size() - 1:
		t += DT
		var p := Vector2(car.global_position.x, car.global_position.z)
		while i < way.size() - 1 and p.distance_to(way[i]) < 6.0:
			i += 1
		var to := (way[i] - p).normalized()
		var np := p + to * 15.0 * DT
		var y := tr.ground_at(np, car.global_position.y)
		car.global_transform = Transform3D(Basis.looking_at(-Vector3(to.x, 0.0, to.y), Vector3.UP), Vector3(np.x, y, np.y))
		g.cam.global_transform = Transform3D(Basis.looking_at(Vector3(to.x, -0.12, to.y), Vector3.UP), car.global_position + Vector3(-to.x * 6.0, 2.4, -to.y * 6.0))
		var n: int = rb.cars.size()
		rb._physics_process(DT)
		if rb.cars.size() > n and seen(rb.cars[n].global_position + Vector3.UP * 1.5):
			seen_n += 1
		if first < 0.0 and rb.active():
			first = t
			ahead = rb.site.dist
		if first >= 0.0 and gone_t < 0.0 and not rb.active():
			gone_t = t
	check("live_run", on and count[0] >= 1 and first >= Blocks.FIRST_T and seen_n == 0 and gone_t > first + 5.0 and ahead <= Blocks.LOOK_MAX and count[0] <= 4,
		"first block %.0f s after level 3, %.0f m ahead; gone at %.0f s; %d placed in %.0f s; %d seen appearing" % [first, ahead, gone_t, count[0], t, seen_n])
	fresh(0)


# ---------- burst tyres on a real Car ----------

func start_bench() -> void:
	g.queue_free()
	var floor_b := StaticBody3D.new()
	floor_b.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	floor_b.add_child(cs)
	root.add_child(floor_b)
	bench = HookCar.new()
	bench.auto_input = true
	bench.collision_mask = Layers.CAR_MASK
	root.add_child(bench)
	bench.tyres.rim_sparks.connect(func(_p: Vector3, _s: float) -> void: bench_sparks += 1)
	for wh in bench.wheels:
		slip0.append(wh.wheel_friction_slip)


## Each case: 24 s flat out in a straight line (speed, drift), then 5 s of full lock at 15 m/s or so (turn rate).
func step_bench() -> bool:
	bench_f += 1
	if bench_i < 0 or bench_f > 60 * 29:
		if bench_i >= 0:
			bench_turn.append(absf(wrapf(atan2(bench.fwd().x, bench.fwd().z) - bench_yaw, -PI, PI)) / 2.0)
		bench_i += 1
		bench_f = 0
		if bench_i >= BENCH.size():
			end_bench()
			return true
		bench.place(Vector3(0.0, 0.6, 0.0), Vector3(0.0, 0.0, 1.0))
		bench.tyres.repair()
		bench.tyres.from_mask(BENCH[bench_i])
		bench.steer_in = 0.0
		return false
	bench.throttle_in = 1.0
	if bench_f == 60 * 24:
		bench_top.append(bench.linear_velocity.length())
		bench_drift.append(rad_to_deg(atan2(bench.fwd().x, bench.fwd().z)))
	elif bench_f > 60 * 24:
		bench.steer_in = 1.0
		bench.throttle_in = 0.4 if bench.linear_velocity.length() < 15.0 else 0.0
		bench.brake_in = 0.4 if bench.linear_velocity.length() > 17.0 else 0.0
		if bench_f == 60 * 27:
			bench_yaw = atan2(bench.fwd().x, bench.fwd().z)
	return false


func end_bench() -> void:
	for i in BENCH.size():
		print("TEST info: flat tyres %d: %.1f m/s (%.0f mph) after 24 s, pulls %.1f degrees, turns %.2f rad/s" % [[0, 1, 2, 4][i], bench_top[i], bench_top[i] * 2.237, bench_drift[i], bench_turn[i]])
	check("flats_slow_the_car", bench_top[0] > bench_top[1] and bench_top[1] > bench_top[2] and bench_top[2] > bench_top[3])
	check("four_flats_still_drive", bench_top[3] > 12.0, "%.0f mph" % (bench_top[3] * 2.237))
	check("one_flat_pulls", absf(bench_drift[1]) > absf(bench_drift[0]) + 0.5 and absf(bench_drift[1]) < 90.0, "%.1f degrees" % bench_drift[1])
	check("flats_turn_worse", bench_turn[3] < bench_turn[0] * 0.9, "%.2f against %.2f rad/s" % [bench_turn[3], bench_turn[0]])
	check("rim_sparks", bench_sparks > 20, "%d" % bench_sparks)
	bench.tyres.repair()
	bench.throttle_in = 0.0
	bench._physics_process(DT)      # one tick, as the car runs it
	var same := true
	for i in 4:
		same = same and is_equal_approx(bench.wheels[i].wheel_friction_slip, slip0[i]) and is_equal_approx(bench.wheels[i].wheel_radius, bench.spec.wheel_radius)
	check("repair_restores_wheels", same and not bench.tyres.needs_apply())
	# a lowered car's wheel parts hang under a camber node: the tyre shrinks, not the whole wheel
	CarModel.set_camber(bench.wheels[0].get_child(0), -0.05, -1.0)
	bench.tyres.from_mask(1)
	bench._physics_process(DT)
	var hub := bench.wheels[0].get_child(0).get_child(0) as Node3D
	var tyre := hub.get_child(0) as Node3D
	check("flat_on_a_lowered_car", is_equal_approx(hub.scale.x, 1.0) and tyre.scale.x < 0.9, "%s hub %.2f, tyre %.2f" % [hub.name, hub.scale.x, tyre.scale.x])
	bench.tyres.repair()
	bench.tyres.burst(2)
	var near := bench.tyres.burst_near(bench, bench.wheels[1].global_position + Vector3(0.1, 0.0, 0.1))
	check("burst_near_and_mask", near == 1 and bench.tyres.to_mask() == 6 and not bench.tyres.burst(1))