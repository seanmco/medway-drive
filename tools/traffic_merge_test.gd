extends SceneTree
## Headless test of cars coming together (Traffic.merge_order, TrafficCar.find_merges), without the game:
##   godot --headless --path . --script res://tools/traffic_merge_test.gd
## The road is the shape of the one by Rochester Bridge: three one-way lanes split into a slip road and two lanes,
## which meet again at an angle 25 m on, beside a give-way side street, and later narrow to one lane at signals. Two
## cars side by side at such a meeting used to wait for each other for ever. Checks: a pair put side by side in every
## position both get through; of two cars left anywhere, stuck or not, one can always go; a ring of three is opened; no
## queue stands for good; hardly any car is ever inside another; no red is run.
## Prints "TEST ... PASS/FAIL" lines and ends with the number failed.

class FakeGame extends Node3D:
	var tiles := {}
	var playing := true
	var waiting_spawn := false
	var car: RigidBody3D
	var cam: Camera3D
	var car_entry: Node = null
	var player: Node3D = null


# [name, class, width, one-way, lanes, points]
const BY_BRIDGE := [
	["Three", "primary", 11.2, 1, 3, [Vector2(-1600, -7), Vector2(-1790, -92), Vector2(-1854, -120.4), Vector2(-1885.3, -134.4)]],
	["Slip", "primary_link", 4.9, 1, 1, [Vector2(-1885.3, -134.4), Vector2(-1891.8, -134.0), Vector2(-1903.7, -138.8), MEET]],
	["Two", "primary", 7.8, 1, 2, [Vector2(-1885.3, -134.4), Vector2(-1889.6, -139.4), Vector2(-1901.8, -144.8), MEET]],
	["Side", "unclassified", 6.5, 1, 1, [Vector2(-1840, 0), Vector2(-1911.9, -124.6), Vector2(-1913.5, -132.5), MEET]],
	["On", "primary", 7.8, 1, 2, [MEET, Vector2(-1921.6, -153.6), Vector2(-1935.1, -160.5)]],
	["One", "primary", 11.0, 1, 1, [Vector2(-1935.1, -160.5), Vector2(-1949.0, -168.4), Vector2(-2180, -372)]],
	["Cross", "tertiary", 8.5, 0, 2, [Vector2(-2100, 0), Vector2(-1949.0, -168.4)]],
	["Out", "tertiary", 8.5, 1, 1, [Vector2(-1949.0, -168.4), Vector2(-1928.4, -172.7), Vector2(-1700, -400)]],
	["South", "tertiary", 8.5, 1, 1, [Vector2(-1990, -400), Vector2(-1945.2, -180.2), Vector2(-1949.0, -168.4)]],
]
## Gas House Road coming into the A2 at Corporation Street, and the slip road after it.
const GAS_HOUSE := [
	["A2", "primary", 11.2, 1, 3, [Vector2(-1740, -34), Vector2(-1758, -55), Vector2(-1772.5, -65), Vector2(-1775.5, -69.75), Vector2(-1779.75, -75), Vector2(-1789.75, -82.25), Vector2(-1860, -122)]],
	["Gas", "unclassified", 6.5, 0, 0, [Vector2(-1700, -140), Vector2(-1755, -86.2), Vector2(-1761.75, -82.25), Vector2(-1767, -77.25), Vector2(-1771.25, -73.5), Vector2(-1775.5, -69.75)]],
]
## A one-way triangle just big enough for three cars bumper to bumper.
const RING := [
	["Ring", "unclassified", 5.0, 1, 1, [Vector2(-1900, -140), Vector2(-1893.4, -140), Vector2(-1896.7, -134.3), Vector2(-1900, -140)]],
]
const DT := 1.0 / 60.0
const MEET := Vector2(-1908.5, -147.7)
var fails := 0
var g: FakeGame


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func make_tile(lines: Array) -> Dictionary:
	var segs := PackedFloat32Array()
	var roads := []
	var grid := {}
	# [name, class, width, one-way, lanes, points]
	for ln in lines:
		var ri := roads.size()
		roads.append([ln[0], "", ln[1], ln[2], ln[3], ln[4], false])
		var pts: Array = ln[5]
		for i in range(1, pts.size()):
			var n := maxi(1, int((pts[i] as Vector2).distance_to(pts[i - 1]) / 12.0))
			for j in n:
				var p := (pts[i - 1] as Vector2).lerp(pts[i], float(j) / n)
				var q := (pts[i - 1] as Vector2).lerp(pts[i], float(j + 1) / n)
				var si := segs.size() / TileBuilder.SEG
				segs.append_array(PackedFloat32Array([p.x, p.y, q.x, q.y, ri, 0.0, 0.0]))
				for cx in range(floori(minf(p.x, q.x) / 40.0), floori(maxf(p.x, q.x) / 40.0) + 1):
					for cz in range(floori(minf(p.y, q.y) / 40.0), floori(maxf(p.y, q.y) / 40.0) + 1):
						if not grid.has(Vector2i(cx, cz)):
							grid[Vector2i(cx, cz)] = []
						grid[Vector2i(cx, cz)].append(si)
	return {"state": "ready", "segs": segs, "roads": roads, "grid": grid, "heads": [], "i": 0, "j": 0}


func at(c: TrafficCar) -> Vector2:
	return Vector2(c.position.x, c.position.z)


## Do the two cars' boxes, 0.15 m slimmer all round, overlap?
func inside(a: TrafficCar, b: TrafficCar) -> bool:
	var d := at(b) - at(a)
	if d.length() > a.half_len + b.half_len:
		return false
	for ax: Vector2 in [a.f2, a.f2.orthogonal(), b.f2, b.f2.orthogonal()]:
		var r := 0.0
		for c in [a, b]:
			r += (c.half_len - 0.15) * absf(ax.dot(c.f2)) + (c.half_w - 0.15) * absf(ax.dot(c.f2.orthogonal()))
		if absf(d.dot(ax)) > r:
			return false
	return true


func traffic(sd: int, n: int) -> Traffic:
	var tr := Traffic.new()
	tr.game = g
	tr.set_physics_process(false)
	g.add_child(tr)
	tr.max_cars = 0
	for f in 120:
		tr._step(DT)      # finds the signals
	tr._rng.seed = sd
	seed(sd)
	tr.max_cars = n
	return tr


## The piece of road `name` that ends at p, or {}.
func piece(tr: Traffic, name: String, frac_from_end: float) -> Array:
	var t: Dictionary = g.tiles["0_0"]
	var list := []
	for si in t.segs.size() / TileBuilder.SEG:
		var o: int = si * TileBuilder.SEG
		var road: Array = t.roads[int(t.segs[o + 4])]
		if road[0] == name:
			list.append({"a": Vector2(t.segs[o], t.segs[o + 1]), "b": Vector2(t.segs[o + 2], t.segs[o + 3]), "ha": 0.0, "hb": 0.0, "road": road})
	var left := frac_from_end
	for i in range(list.size() - 1, -1, -1):
		var L := TrafficCar._len(list[i])
		if left <= L:
			return [list[i], 1.0 - left / L]
		left -= L
	return []


## One car on the slip road and one on the main road, `da` and `db` metres short of the meeting, at a stand or moving.
func pair(da: float, db: float, lane: int, v: float) -> String:
	var tr := traffic(7, 0)
	var two: Array[TrafficCar] = []
	for w in [["Slip", da, 0], ["Two", db, lane]]:
		var c := tr._obtain("golf", Color.RED, w[2])
		var pc := piece(tr, w[0], w[1])
		c.start(pc[0], pc[1])
		c.speed = v
		c._place(0.0)
		tr.cars.append(c)
		two.append(c)
	var bad := ""
	var began := inside(two[0], two[1])
	for f in 25 * 60:
		tr._step(DT)
		if not began and bad == "" and inside(two[0], two[1]):
			bad = "one inside the other at %.1f s" % (f * DT)
		if two[0].position.x < MEET.x - 10.0 and two[1].position.x < MEET.x - 10.0:
			tr.free()
			return bad
	tr.free()
	return "stuck"


func put(tr: Traffic, style: String, lane: int, pc: Array, stuck: float) -> TrafficCar:
	var c := tr._obtain(style, Color.RED, lane)
	c.start(pc[0], pc[1])
	c.speed = 0.0
	c._place(0.0)
	c.stuck_t = stuck
	tr.cars.append(c)
	return c


## An estate 4.7 m short of the A2, marked as stuck, and an SUV on the A2 2.1 m short of the same point, too near it to
## be marked: "" when both get away.
func gas_house(stuck_a: float, stuck_b: float, swap: bool) -> String:
	var tr := traffic(3, 0)
	var a: TrafficCar
	var b: TrafficCar
	for i in 2:
		if (i == 0) != swap: a = put(tr, "estate", 0, piece(tr, "Gas", 4.75), stuck_a)
		else: b = put(tr, "suv", 2, piece(tr, "A2", 101.93), stuck_b)
	for f in 40 * 60:
		tr._step(DT)
	var bad := ""
	for c in [a, b]:
		if c.alive and at(c).distance_to(Vector2(-1775.5, -69.75)) < 12.0:
			bad += "%s at %.1f,%.1f " % [c.style, c.position.x, c.position.z]
	tr.free()
	return bad


## Two cars at a stand put down anywhere near a meeting, each marked as stuck or not: does each wait for the other?
## Pairs where one of them would stand there alone (a red light) are left out. Returns [pairs tried, both wait, first few].
func deadly(sd: int, tries: int) -> Array:
	var tr := traffic(sd, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var t: Dictionary = g.tiles["0_0"]
	var spots := []
	for si in t.segs.size() / TileBuilder.SEG:
		var o: int = si * TileBuilder.SEG
		var road: Array = t.roads[int(t.segs[o + 4])]
		var s := {"a": Vector2(t.segs[o], t.segs[o + 1]), "b": Vector2(t.segs[o + 2], t.segs[o + 3]), "ha": 0.0, "hb": 0.0, "road": road}
		spots.append(s)
		if road[3] == 0:
			spots.append({"a": s.b, "b": s.a, "ha": 0.0, "hb": 0.0, "road": road})
	var n := 0
	var both := 0
	var some := []
	while n < tries:
		var s0: Dictionary = spots[rng.randi() % spots.size()]
		var s1: Dictionary = spots[rng.randi() % spots.size()]
		if (s0.b as Vector2).distance_to(s1.b) > 14.0:
			continue
		n += 1
		var cs: Array[TrafficCar] = []
		var marks := []
		for s: Dictionary in [s0, s1]:
			marks.append([0.0, 9.0][rng.randi() % 2])
			cs.append(put(tr, ["golf", "suv", "van", "estate"][rng.randi() % 4], rng.randi() % 3, [s, rng.randf()], marks.back()))
		var halts := [0, 0]
		for turn in 2:      # with both there, then each alone
			if turn == 1:
				cs[0].position.y += 500.0
				cs[0].on_seg = TrafficCar.NO_SEG
			tr._cache()
			for i in 2:
				cs[i].merges = []
			if turn == 0:
				for i in 2:
					cs[i].stuck_t = marks[i]
					cs[i].find_merges(25.0)
			for i in 2:
				cs[i].stuck_t = marks[i]
				if tr._target_speed(cs[i], i, Vector3(0, 900, 0)) < 0.3:
					halts[turn] += 1
				if turn == 1:
					cs[i].merges = []
		if halts[0] == 2 and halts[1] == 0:
			both += 1
			if some.size() < 3:
				some.append("%.1f,%.1f and %.1f,%.1f" % [cs[0].position.x, cs[0].position.z, cs[1].position.x, cs[1].position.z])
		for c in cs:
			tr.cars.erase(c)
			c.free()
	tr.free()
	return [n, both, some]


## Three cars at a stand put down near a meeting: how many of `tries` settings end with all three standing there after a
## minute though each could go alone? Returns [settings where all three waited at first, still there, first few].
func ring_of_three(sd: int, tries: int) -> Array:
	var tr := traffic(sd, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var t: Dictionary = g.tiles["0_0"]
	var spots := []
	for si in t.segs.size() / TileBuilder.SEG:
		var o: int = si * TileBuilder.SEG
		spots.append({"a": Vector2(t.segs[o], t.segs[o + 1]), "b": Vector2(t.segs[o + 2], t.segs[o + 3]), "ha": 0.0, "hb": 0.0, "road": t.roads[int(t.segs[o + 4])]})
	var n := 0
	var waited := 0
	var still := []
	while n < tries:
		var s0: Dictionary = spots[rng.randi() % spots.size()]
		var ss := [s0]
		while ss.size() < 3:
			var s: Dictionary = spots[rng.randi() % spots.size()]
			if (s.b as Vector2).distance_to(s0.b) < 14.0:
				ss.append(s)
		n += 1
		var cs: Array[TrafficCar] = []
		for s: Dictionary in ss:
			cs.append(put(tr, ["golf", "suv", "van", "bus"][rng.randi() % 4], rng.randi() % 3, [s, rng.randf()], [0.0, 9.0][rng.randi() % 2]))
		for c in cs:
			c.find_merges(25.0)
		tr._cache()
		var halt := 0
		for i in 3:
			var mark := cs[i].stuck_t
			if tr._target_speed(cs[i], i, Vector3(0, 900, 0)) < 0.3:
				halt += 1
			cs[i].stuck_t = mark
		if halt == 3:
			waited += 1
			var was: Array = cs.map(func(c: TrafficCar) -> Vector2: return at(c))
			for f in 60 * 60:
				tr._step(DT)
			var there := 0
			for i in 3:
				if is_instance_valid(cs[i]) and cs[i].alive and at(cs[i]).distance_to(was[i]) < 3.0:
					there += 1
			if there == 3:
				still.append("%.1f,%.1f %.1f,%.1f %.1f,%.1f" % [was[0].x, was[0].y, was[1].x, was[1].y, was[2].x, was[2].y])
		tr.clear()
	tr.free()
	return [waited, still.size(), still.slice(0, 2)]


var _started := false


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	g = FakeGame.new()
	root.add_child(g)
	g.tiles["0_0"] = make_tile(BY_BRIDGE)
	g.car = RigidBody3D.new()
	g.car.freeze = true
	g.add_child(g.car)
	g.car.global_position = Vector3(-1900, 60, -140)
	g.cam = Camera3D.new()
	g.add_child(g.cam)
	g.cam.global_position = Vector3(-1900, 90, -140)

	var stuck := []
	var through := []
	var tries := 0
	for da: float in [9.0, 12.0, 15.0, 18.0, 21.0]:
		for off: float in [-4.0, -2.0, -1.0, 0.0, 1.0, 2.0, 4.0]:
			for lane in 2:
				for v: float in ([0.0, 8.0] if minf(da, da + off) >= 20.0 else [0.0]):      # nearer than that, no brakes could keep them apart
					tries += 1
					var r := pair(da, maxf(da + off, 7.0), lane, v)
					var what := "%.0f/%.0f lane %d at %.0f m/s" % [da, da + off, lane, v]
					if r == "stuck": stuck.append(what)
					elif r != "": through.append("%s: %s" % [what, r])
	check("two cars side by side both get through", stuck.is_empty(), "%d of %d pairs stuck %s" % [stuck.size(), tries, stuck.slice(0, 3)])
	check("the pair keep off each other", through.is_empty(), "%d of %d %s" % [through.size(), tries, through.slice(0, 3)])

	# the player leaves a car on the slip road, 9 m short of the meeting. A car stands behind it, nearer to the meeting
	# than one on the main road: that one must not wait for it
	var tr0 := traffic(5, 0)
	var spot := piece(tr0, "Slip", 9.0)
	var p0: Vector2 = (spot[0].a as Vector2).lerp(spot[0].b, spot[1])
	g.car.global_position = Vector3(p0.x, 0.0, p0.y)
	var two: Array[TrafficCar] = []
	for w in [["Slip", 16.5], ["Two", 22.0]]:
		var c := tr0._obtain("golf", Color.RED, 1)
		var pc := piece(tr0, w[0], w[1])
		c.start(pc[0], pc[1])
		c.speed = 0.0
		tr0.cars.append(c)
		two.append(c)
	for f in 25 * 60:
		tr0._step(DT)
	var past: bool = not two[1].alive or two[1].position.x < MEET.x - 10.0
	var waits: bool = two[0].position.x > MEET.x + 5.0
	tr0.free()
	g.car.global_position = Vector3(-1900, 60, -140)
	check("a car left on one road does not stop the other", past and waits, "main road past %s, slip road waiting %s" % [past, waits])

	g.tiles["0_0"] = make_tile(GAS_HOUSE)
	var locked := []
	for st: Array in [[9.0, 0.0], [0.0, 9.0], [9.0, 9.0], [0.0, 0.0]]:
		for swap: bool in [false, true]:
			var r := gas_house(st[0], st[1], swap)
			if r != "": locked.append("marks %s: %s" % [st, r])
	check("side road and main road at the meeting, one marked stuck", locked.is_empty(), "%d of 8 locked %s" % [locked.size(), locked.slice(0, 2)])
	var dg := deadly(11, 6000)
	check("no two cars wait for each other, side road", dg[1] == 0, "%d of %d pairs %s" % [dg[1], dg[0], dg[2]])
	g.tiles["0_0"] = make_tile(BY_BRIDGE)
	var db := deadly(12, 6000)
	check("no two cars wait for each other, by the bridge", db[1] == 0, "%d of %d pairs %s" % [db[1], db[0], db[2]])

	for w: Array in [["by the bridge", BY_BRIDGE], ["side road", GAS_HOUSE]]:
		g.tiles["0_0"] = make_tile(w[1])
		var r3 := ring_of_three(21, 3000)
		check("no three cars wait for each other for ever, %s" % w[0], r3[1] == 0, "%d of 3000 settings began with all waiting, %d never ended %s" % r3)

	# three cars bumper to bumper round a triangle, each waiting for the next
	g.tiles["0_0"] = make_tile(RING)
	var tr3 := traffic(5, 0)
	var three: Array[TrafficCar] = []
	for i in 3:
		three.append(put(tr3, "golf", 0, piece(tr3, "Ring", 3.0 + 6.6 * i), 0.0))
	var far := 0.0
	for f in 30 * 60:
		var was: Array = three.map(func(c: TrafficCar) -> Vector2: return at(c))
		tr3._step(DT)
		for i in 3:
			far += at(three[i]).distance_to(was[i])
	check("a ring of three waiting cars is opened", far > 5.0, "%.1f m driven in 30 s, rings opened %s" % [far, tr3.get("rings")])
	tr3.free()
	g.tiles["0_0"] = make_tile(BY_BRIDGE)

	var longest := 0.0
	var where := Vector2.ZERO
	var pairs := {}
	var passed := {}
	var red := 0
	for sd in [1, 2, 3, 4]:
		var tr := traffic(sd, 45)
		var stood := {}
		var lines := {}
		for f in 240 * 60:
			tr._step(DT)
			if f % 6 != 0:
				continue
			for c in tr.cars:
				var id := c.get_instance_id()
				var e: Array = stood.get(id, [at(c), 0.0])
				if at(c).distance_to(e[0]) < 0.3: e[1] += 0.1
				else: e = [at(c), 0.0]
				stood[id] = e
				if e[1] > longest:
					longest = e[1]
					where = at(c)
				if c.position.x < -1960.0:
					passed["%d %d" % [sd, id]] = true
				var jn := c.junction_ahead(12.0)
				var sd2 := 99.0
				if not jn.is_empty() and int(jn[1].jk) == 2:
					sd2 = float(jn[0]) - float(jn[1].jb) - c.half_len
					if float(lines.get(id, 99.0)) < 90.0 and float(lines[id]) > 0.05 and sd2 <= 0.05 and tr.signal_state(jn[1].jp, jn[1].ja) == 2 and c.jgo != jn[1].jp:
						red += 1
				lines[id] = sd2
			for i in tr.cars.size():
				var a := tr.cars[i]
				if at(a).distance_to(MEET) > 38.0:
					continue
				for j in range(i + 1, tr.cars.size()):
					if inside(a, tr.cars[j]):
						var k := "%d %d %d" % [sd, a.get_instance_id(), tr.cars[j].get_instance_id()]
						pairs[k] = int(pairs.get(k, 0)) + 1
		tr.free()
	var ticks := 0
	for k in pairs:
		ticks += int(pairs[k])
	check("no queue stands for good", longest < 90.0, "longest stand %.0f s at %.0f,%.0f in 4 runs of 240 s" % [longest, where.x, where.y])
	check("traffic gets away", passed.size() >= 60, "%d cars past the signals" % passed.size())
	check("cars keep out of each other at the meeting", ticks < 300, "%d pairs, %.0f s in all" % [pairs.size(), ticks / 10.0])
	check("nobody runs a red", red == 0, "%d" % red)
	print("TEST traffic_merge: %d failed" % fails)
	quit(1 if fails > 0 else 0)
