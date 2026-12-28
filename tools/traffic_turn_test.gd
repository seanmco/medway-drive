extends SceneTree
## How traffic turns and whom a driver meets, on the real roads (data/tiles), headless:
##   godot --headless --path . --script res://tools/traffic_turn_test.gd
## Everything is measured from where the cars stand (their transforms), not from what the code says it does:
##   turns - 20 junctions and 5 roundabouts, each gone through alone again and again: a car's heading changes only while
##           its rear wheels roll; its turning circle by type; wheels off the tarmac; across the middle of the road
##   round - at a dead end the car shunts to and fro, and gets away
##   meet  - cars met and passed a minute on an A road, a town street, a country lane and the M2 at 30, 50 and 70 mph;
##           cars that come or go in plain sight; the time a step takes
##   jams  - 20 minutes of traffic in five places: the longest stand, cars that spin, cars inside each other
## options after "--": --only=turns,round,meet,jams  --road=M2 (one road of meet)  --town=N (one place of jams)
##   --seed=N  --cars=N (max_cars, 45 = quality High)  --verbose
## Prints "TEST <name> PASS/FAIL ..." lines and ends with the number failed.

const DT := 1.0 / 60.0
const MPH := 0.44704


class FakeGame extends Node3D:
	var tiles := {}
	var playing := true
	var waiting_spawn := false
	var car: RigidBody3D
	var cam: Camera3D
	var car_entry: Node = null
	var player: Node3D = null


var fails := 0
var g: FakeGame
var sd := 1
var max_cars := 45
var verbose := false
var one_road := ""
var one_town := -1
var _started := false


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func _process(_d: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7)
		if a.begins_with("--road="): one_road = a.substr(7)
		if a.begins_with("--town="): one_town = int(a.substr(7))
		if a.begins_with("--seed="): sd = int(a.substr(7))
		if a.begins_with("--cars="): max_cars = int(a.substr(7))
		if a == "--verbose": verbose = true
	g = FakeGame.new()
	root.add_child(g)
	g.car = RigidBody3D.new()
	g.car.freeze = true
	g.add_child(g.car)
	g.cam = Camera3D.new()
	g.cam.fov = 70.0
	g.cam.far = 1500.0
	g.add_child(g.cam)
	g.cam.current = true
	if only == "" or "turns" in only: turns()
	if only == "" or "round" in only: turn_round()
	if only == "" or "meet" in only: meet()
	if only == "" or "jams" in only: jams()
	print("TEST traffic_turn: %d failed" % fails)
	quit(1 if fails > 0 else 0)


# ---------- the real roads ----------

static func read_tile(key: String) -> Dictionary:
	var path := "res://data/tiles/t_%s.json" % key
	var segs := PackedFloat32Array()
	var roads := []
	var grid := {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else []
	for f: Dictionary in data:
		var t: Dictionary = f.get("t", {})
		var hw: String = t.get("highway", "")
		if not TileBuilder.ROAD.has(hw) or t.get("area", "") == "yes":
			continue
		var br: bool = t.get("bridge", "no") != "no"
		var p := TileBuilder._pts(f["p"])
		var e: Array = f.get("e", [])
		var one: bool = t.get("oneway", "") == "yes" or t.get("junction", "") == "roundabout" or hw == "motorway"
		var ow := -1 if t.get("oneway", "") == "-1" else (1 if one else 0)
		var lanes := int(t.get("lanes", "0"))
		var ri := roads.size()
		roads.append([t.get("name", ""), t.get("ref", ""), hw, TileBuilder.road_width(t, br), ow,
			lanes if lanes > 0 else (2 if ow == 0 else 1), t.get("junction", "") in ["roundabout", "circular"]])
		for i in p.size() - 1:
			var h0 := float(e[i]) * 0.1 if e.size() == p.size() else 0.0
			var h1 := float(e[i + 1]) * 0.1 if e.size() == p.size() else 0.0
			if br:
				h0 += 6.0
				h1 += 6.0
			var si := segs.size() / TileBuilder.SEG
			segs.append_array(PackedFloat32Array([p[i].x, p[i].y, p[i + 1].x, p[i + 1].y, ri, h0, h1]))
			TileBuilder._grid_add(grid, minf(p[i].x, p[i + 1].x), minf(p[i].y, p[i + 1].y), maxf(p[i].x, p[i + 1].x), maxf(p[i].y, p[i + 1].y), si)
	var ij := key.split("_")
	return {"state": "ready", "segs": segs, "roads": roads, "grid": grid, "heads": [], "i": int(ij[0]), "j": int(ij[1])}


var _cache := {}

## Have the tiles within r of p loaded, as main.gd would.
func load_round(p: Vector2, r := 1350.0) -> void:
	for i in range(floori((p.x - r) / 1000.0), floori((p.x + r) / 1000.0) + 1):
		for j in range(floori((p.y - r) / 1000.0), floori((p.y + r) / 1000.0) + 1):
			var k := "%d_%d" % [i, j]
			if not g.tiles.has(k):
				if not _cache.has(k): _cache[k] = read_tile(k)
				g.tiles[k] = _cache[k]
	for k in g.tiles.keys():
		var t: Dictionary = g.tiles[k]
		if not Rect2(t.i * 1000.0, t.j * 1000.0, 1000.0, 1000.0).grow(r + 500.0).has_point(p):
			g.tiles.erase(k)


func new_traffic(s: int) -> Traffic:
	var tr := Traffic.new()
	tr.game = g
	tr.set_physics_process(false)
	g.add_child(tr)
	tr.max_cars = 0
	for f in 1500:
		tr._step(DT)      # finds the signals
		if tr._scanned.size() == g.tiles.size() and f > 30: break
	tr._rng.seed = s
	seed(s)
	return tr


func rear(c: TrafficCar) -> Vector2:
	var b := c.global_transform.basis.z
	return Vector2(c.position.x, c.position.z) - Vector2(b.x, b.z).normalized() * CarModel.rear_axle(CarModel.spec(c.style))


func yaw(c: TrafficCar) -> float:
	var b := c.global_transform.basis.z
	return atan2(b.x, b.z)


## How far q lies outside the tarmac (0 on it).
func off_road(q: Vector2, y: float) -> float:
	var best := 99.0
	var cell := Vector2i(floori(q.x / 40.0), floori(q.y / 40.0))
	for t in g.tiles.values():
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var k := cell + Vector2i(dx, dz)
				if not t.grid.has(k): continue
				for si in t.grid[k]:
					var o: int = int(si) * 7
					if absf(t.segs[o + 5] - y) > 5.0: continue
					var a := Vector2(t.segs[o], t.segs[o + 1])
					var b := Vector2(t.segs[o + 2], t.segs[o + 3])
					best = minf(best, Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) - float(t.roads[int(t.segs[o + 4])][3]) * 0.5)
					if best <= 0.0: return 0.0
	return best


func wheels_at(c: TrafficCar) -> Array:
	var st: Dictionary = CarModel.spec(c.style)
	var out := []
	for z: float in [float(st.wz), -CarModel.rear_axle(st)]:
		for x: float in [float(st.hw) - 0.1, 0.1 - float(st.hw)]:
			var q := c.global_transform * Vector3(x, 0.0, z)
			out.append(Vector2(q.x, q.z))
	return out


## Watches one car: how much it turned while its rear axle hardly moved, and its tightest circle.
class Watch:
	const RMIN := 2.6        # no road car's rear axle does better (a circle of about 8.5 m between kerbs)
	var y := INF
	var r := Vector2.ZERO
	var spun := 0.0          # radians turned beyond what the distance rolled allows
	var idle := 0.0          # radians turned at under 0.1 m/s
	var tight := INF         # smallest radius of the rear axle's path over a metre
	var hist := []

	func see(yw: float, rr: Vector2, dt: float) -> void:
		if y != INF:
			var dy := absf(wrapf(yw - y, -PI, PI))
			var d := rr.distance_to(r)
			if d < 0.1 * dt: idle += dy
			if dy > d / RMIN + 0.002: spun += dy - d / RMIN
			hist.append([dy, d])
			var sy := 0.0
			var sd := 0.0
			for h in hist:
				sy += h[0]
				sd += h[1]
			while hist.size() > 1 and sd - float(hist[0][1]) > 1.0:
				sy -= hist[0][0]
				sd -= hist[0][1]
				hist.pop_front()
			if sy > 0.1 and sd < 40.0: tight = minf(tight, sd / sy)
		y = yw
		r = rr


# ---------- 1. junctions and roundabouts ----------

const TOWNS := [Vector2(-139, 774), Vector2(-1500, -700), Vector2(1800, 600), Vector2(2300, -3250), Vector2(5600, 2300)]

## Junctions of at least three drivable roads round p: [[point, [directed pieces in]], ...].
func find_junctions(p: Vector2, r: float, rb: bool) -> Array:
	var ends := {}
	for t in g.tiles.values():
		for si in t.segs.size() / 7:
			var o: int = si * 7
			var road: Array = t.roads[int(t.segs[o + 4])]
			if road[2] in Traffic.NO_TRAFFIC: continue
			var a := Vector2(t.segs[o], t.segs[o + 1])
			var b := Vector2(t.segs[o + 2], t.segs[o + 3])
			if a.distance_to(p) > r or a.distance_to(b) < 0.3: continue
			for e in 2:
				var here := a if e == 0 else b
				var k := Traffic.jkey(here)
				if not ends.has(k): ends[k] = [here, [], 0, false]
				ends[k][2] += 1
				if Traffic.is_rb(road): ends[k][3] = true
				var ow: int = road[4]
				if ow == 0 or (ow > 0 and e == 1) or (ow < 0 and e == 0):
					ends[k][1].append({"a": b if e == 0 else a, "b": here, "ha": t.segs[o + (6 if e == 0 else 5)], "hb": t.segs[o + (5 if e == 0 else 6)], "road": road})
	var out := []
	for k in ends:
		var e: Array = ends[k]
		var ins: Array = e[1].filter(func(s): return not Traffic.is_rb(s.road))
		if e[2] >= 3 and e[3] == rb and not ins.is_empty():
			out.append([e[0], ins])
	return out


## Goes back along whatever leads to the piece, so that the car begins about `want` metres short of the junction.
func run_up(tr: Traffic, seg: Dictionary, want: float) -> Dictionary:
	var first := seg
	var L := TrafficCar._len(seg)
	for i in 25:
		if L >= want: break
		var best := {}
		var bd := 0.3
		for o in tr.links(first.a):
			if int(o.road[4]) != 0 or Traffic.is_rb(o.road): continue      # links() gives the pieces that leave
			var d := ((first.b - first.a) as Vector2).normalized().dot(((o.a - o.b) as Vector2).normalized())
			if (o.b as Vector2).distance_to(first.b) > 0.2 and d > bd:
				bd = d
				best = {"a": o.b, "b": o.a, "ha": o.hb, "hb": o.ha, "road": o.road}
		if best.is_empty(): break
		first = best
		L += TrafficCar._len(best)
	return first


func turns() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var places := []
	for k in TOWNS.size():
		g.tiles.clear()
		load_round(TOWNS[k], 600.0)
		var js := find_junctions(TOWNS[k], 560.0, false)
		for i in 4:
			if not js.is_empty(): places.append([k, js.pop_at(rng.randi() % js.size()), false])
	var nj := places.size()
	var rbs := []
	for turn in 5:
		for k in TOWNS.size():
			if rbs.size() >= 5: break
			g.tiles.clear()
			load_round(TOWNS[k], 600.0)
			var rs := find_junctions(TOWNS[k], 1300.0, true).filter(func(r): return rbs.all(func(o): return (o[1][0] as Vector2).distance_to(r[0]) > 80.0))
			if not rs.is_empty(): rbs.append([k, rs.pop_at(rng.randi() % rs.size()), true])
	places += rbs
	var spin_worst := 0.0
	var idle_worst := 0.0
	var spin_n := 0
	var runs := 0
	var through := 0
	var tight := {}
	var over := []
	var worst_off := 0.0
	var wrong := []
	var slow := []
	var cur := -1
	for pl in places:
		var rb: bool = pl[2]
		if cur != pl[0]:
			cur = pl[0]
			g.tiles.clear()
			load_round(TOWNS[cur], 600.0)
		var j: Vector2 = pl[1][0]
		load_round(j, 600.0)
		g.car.global_position = Vector3(j.x, 60.0, j.y + 30.0)
		var tr := new_traffic(1)
		for n in 12:
			var ins: Array = pl[1][1]
			var seg: Dictionary = ins[n % ins.size()]
			var up := run_up(tr, seg, 45.0)
			tr._rng.seed = 100 + n
			var style: String = ["golf", "hatch", "suv", "van", "estate", "bus"][n % 6]
			if style == "bus" and Traffic.rank_of(seg.road) < 2: style = "civic"
			var c := tr._obtain(style, Color.RED, 0)
			if not c.start(up, 0.0):
				tr._to_pool(c)
				continue
			tr.cars.append(c)
			runs += 1
			var w := Watch.new()
			var t := 0.0
			var near := false
			var bad_off := 0.0
			var bad_at := Vector2.ZERO
			var wrong_m := 0.0
			var last_p := Vector2(c.position.x, c.position.z)
			while t < 60.0:
				tr._step(DT)
				t += DT
				if not c.alive: break
				var p := Vector2(c.position.x, c.position.z)
				w.see(yaw(c), rear(c), DT)
				var d := p.distance_to(j)
				near = near or d < 12.0
				if near and d > (70.0 if rb else 25.0):
					through += 1
					break
				if last_p.distance_to(p) < 0.25: continue
				last_p = p
				if c.get("turning"): continue
				for q: Vector2 in wheels_at(c):
					var x := off_road(q, c.position.y)
					if x > bad_off:
						bad_off = x
						bad_at = q
				# over the middle of a two-way road, clear of the junction
				var here: Array = c._at(c.s)
				if int(here[3].road[4]) == 0 and d > 13.0 and d < 30.0 and not rb:
					var dir: Vector2 = ((here[3].b - here[3].a) as Vector2).normalized()
					if (p - (here[0] as Vector2)).dot(Vector2(dir.y, -dir.x)) - c.half_w < -0.6: wrong_m += 0.25
			spin_worst = maxf(spin_worst, w.spun)
			idle_worst = maxf(idle_worst, w.idle)
			if w.spun > 0.035: spin_n += 1
			tight[style] = minf(tight.get(style, INF), w.tight)
			worst_off = maxf(worst_off, bad_off)
			var what := "%s %.0f,%.0f run %d %s" % ["roundabout" if rb else "junction", j.x, j.y, n, style]
			if bad_off > (0.6 if style != "bus" else 1.5): over.append("%s %.1f m at %.0f,%.0f" % [what, bad_off, bad_at.x, bad_at.y])
			if wrong_m > 1.0: wrong.append("%s %.0f m" % [what, wrong_m])
			if t >= 60.0: slow.append(what)
			tr.release(c)
		tr.free()
	check("junctions found", nj == 20 and rbs.size() == 5, "%d junctions, %d roundabouts, %d runs" % [nj, rbs.size(), runs])
	check("a car turns only by rolling", spin_n == 0, "%d of %d runs turned more than 2 degrees beyond it, the worst by %.0f degrees; %.1f at a stand" % [spin_n, runs, rad_to_deg(spin_worst), rad_to_deg(idle_worst)])
	var circ := []
	var ok := true
	for st in tight:
		if tight[st] > 1000.0: continue
		var s: Dictionary = CarModel.spec(st)
		var kk := 2.0 * Vector2(float(tight[st]) + float(s.hw), float(s.wz) + CarModel.rear_axle(s)).length()
		circ.append("%s %.1f m" % [st, kk])
		if kk < 9.5: ok = false
	check("turning circles", ok, "tightest, kerb to kerb: %s" % ", ".join(circ))
	check("wheels stay on the tarmac", over.size() <= runs / 15, "%d of %d runs, the worst %.1f m %s" % [over.size(), runs, worst_off, over.slice(0, 40 if verbose else 4)])
	check("own side of the road after the junction", wrong.size() <= runs / 25, "%d of %d runs %s" % [wrong.size(), runs, wrong.slice(0, 40 if verbose else 4)])
	check("every car gets through", slow.is_empty() and through >= runs * 0.9, "%d of %d got away on the other side, %d over 60 s %s" % [through, runs, slow.size(), slow.slice(0, 3)])


# ---------- 2. a dead end ----------

func turn_round() -> void:
	var bad := []
	var spun := 0.0
	var took := {}
	var off := 0.0
	for w: float in [5.0, 6.5, 8.5]:
		var segs := PackedFloat32Array()
		var grid := {}
		for i in 10:
			segs.append_array(PackedFloat32Array([i * 20.0, 100.0, i * 20.0 + 20.0, 100.0, 0, 0.0, 0.0]))
			TileBuilder._grid_add(grid, i * 20.0, 100.0, i * 20.0 + 20.0, 100.0, i)
		g.tiles = {"0_0": {"state": "ready", "segs": segs, "roads": [["Close", "", "residential", w, 0, 2, false]], "grid": grid, "heads": [], "i": 0, "j": 0}}
		g.car.global_position = Vector3(100, 400, 100)
		for st: String in ["golf", "suv", "van"]:
			var tr := new_traffic(1)
			var c := tr._obtain(st, Color.RED, 0)
			c.start({"a": Vector2(140, 100), "b": Vector2(160, 100), "ha": 0.0, "hb": 0.0, "road": g.tiles["0_0"].roads[0]}, 0.0)
			tr.cars.append(c)
			var wt := Watch.new()
			var t := 0.0
			while t < 60.0 and c.alive and not (c.position.x < 165.0 and c.f2.x < -0.9):
				tr._step(DT)
				t += DT
				wt.see(yaw(c), rear(c), DT)
				for q: Vector2 in wheels_at(c): off = maxf(off, off_road(q, 0.0))
			spun = maxf(spun, wt.spun)
			took["%s %.1f" % [st, w]] = snappedf(t, 0.1)
			if t >= 60.0 or not c.alive: bad.append("%s on %.1f m" % [st, w])
			tr.free()
	g.tiles = {}
	check("turning round at a dead end", bad.is_empty() and spun < 0.035, "spun %.0f degrees, wheels off the tarmac by up to %.1f m, seconds by car and road width %s, stuck %s" % [rad_to_deg(spun), off, took, bad])


# ---------- 3. who is met on the road ----------

const ROADS := [      # name, a place, heading, road number, least met a minute coming towards one, at 30 mph and above
	["A228", Vector2(-900, -3300), Vector2(0.6, -0.8), "A228", 6.0],
	["Watling Street", Vector2(1500, 1600), Vector2(1, 0.2), "A2", 6.0],
	["lane", Vector2(1500, -5300), Vector2(1, 0), "", 0.7],
	["M2", Vector2(-3000, 3000), Vector2(1, 0.3), "M2", 20.0],
]

## Follow the road from near p, straight on, for `want` metres: [[point, height, road], ...].
func follow(tr: Traffic, p: Vector2, dir: Vector2, want: float, ref: String) -> Array:
	var seg := {}
	if ref == "": seg = tr.seg_near(p, dir, 200.0)
	else:
		var bd := 3000.0
		for t in g.tiles.values():
			for si in t.segs.size() / 7:
				var o: int = si * 7
				var road: Array = t.roads[int(t.segs[o + 4])]
				if road[1] != ref or Traffic.is_rb(road) or road[2] in Traffic.NO_TRAFFIC or String(road[2]).ends_with("_link"): continue
				var a := Vector2(t.segs[o], t.segs[o + 1])
				var b := Vector2(t.segs[o + 2], t.segs[o + 3])
				var flip: bool = int(road[4]) < 0 or (int(road[4]) == 0 and (b - a).dot(dir) < 0.0)
				var s := {"a": b if flip else a, "b": a if flip else b, "ha": t.segs[o + (6 if flip else 5)], "hb": t.segs[o + (5 if flip else 6)], "road": road}
				if (s.b - s.a).dot(dir) > 0.0 and a.distance_to(p) < bd:
					bd = a.distance_to(p)
					seg = s
	var pts := [[seg.a, seg.ha, seg.road]]
	var L := 0.0
	var seen := {}
	while L < want:
		pts.append([seg.b, seg.hb, seg.road])
		L += TrafficCar._len(seg)
		load_round(seg.b)
		var k := Traffic.jkey(seg.b)
		if seen.has(k): break
		seen[k] = true
		var best := {}
		var bw := -0.2
		var d0 := ((seg.b - seg.a) as Vector2).normalized()
		for o in tr.links(seg.b):
			if (o.b as Vector2).distance_to(seg.a) < 0.2: continue
			var w := d0.dot(((o.b - o.a) as Vector2).normalized())
			if ref != "" and o.road[1] == ref: w += 1.0
			elif o.road[1] == seg.road[1] and o.road[0] == seg.road[0]: w += 0.6
			if Traffic.is_rb(seg.road): w += 0.6 if (Traffic.is_rb(o.road) or o.road[1] == ref) else 0.0
			if String(o.road[2]).ends_with("_link"): w -= 0.7
			if w > bw:
				bw = w
				best = o
		if best.is_empty(): break
		seg = best
	return pts


func meet() -> void:
	for w: Array in ROADS:
		if one_road != "" and one_road != w[0]: continue
		for mph: int in [30, 50, 70]:
			drive_road(w, mph)


func drive_road(w: Array, mph: int) -> void:
	g.tiles.clear()
	load_round(w[1])
	var v := mph * MPH
	var secs := 120.0
	g.car.global_position = Vector3(w[1].x, 400.0, w[1].y)
	var tr := new_traffic(sd)
	var line := follow(tr, w[1], w[2], v * secs + 100.0, w[3])
	g.tiles.clear()
	load_round(line[0][0])
	var cum := [0.0]
	for i in range(1, line.size()):
		cum.append(float(cum[-1]) + (line[i][0] as Vector2).distance_to(line[i - 1][0]))
	secs = minf(secs, (float(cum[-1]) - 20.0) / v)
	tr.max_cars = max_cars
	var at := 0
	var s := 0.0
	var side := {}          # car -> was ahead
	var met := 0
	var same := 0
	var cross := 0
	var ppl := 0
	var popped := []
	var gone := []
	var known := {}
	var count := 0
	var us := 0
	var t := -25.0          # the traffic round the start settles while the player stands
	var on_road := 0
	var last_where := {}
	var tick := 0
	while t < secs:
		t += DT
		tick += 1
		if t > 0.0: s += v * DT
		while at < line.size() - 2 and float(cum[at + 1]) < s: at += 1
		var a: Vector2 = line[at][0]
		var b: Vector2 = line[at + 1][0]
		var dir := (b - a).normalized()
		var fr := clampf((s - float(cum[at])) / maxf(a.distance_to(b), 0.01), 0.0, 1.0)
		var road: Array = line[at + 1][2]
		var p := a.lerp(b, fr) + Vector2(dir.y, -dir.x) * TrafficCar.lane_offset(road)
		var y := lerpf(line[at][1], line[at + 1][1], fr)
		var f3 := Vector3(dir.x, 0.0, dir.y)
		g.car.global_transform = Transform3D(Basis.looking_at(-f3, Vector3.UP), Vector3(p.x, y, p.y))
		g.car.linear_velocity = f3 * (v if t > 0.0 else 0.0)
		g.cam.global_transform = Transform3D(Basis.looking_at(f3, Vector3.UP), Vector3(p.x, y + 2.2, p.y) - f3 * 6.0)
		if tick % 60 == 0: load_round(p)
		var t0 := Time.get_ticks_usec()
		tr._step(DT)
		if t > 0.0:
			us += Time.get_ticks_usec() - t0
			count += 1
		var now := {}
		for c in tr.cars:
			if not c.visible: continue
			now[c] = true
			var r := Vector2(c.position.x, c.position.z) - p
			var ahead := r.dot(dir)
			if t > 0.0 and not known.has(c) and in_sight(c.position): popped.append(roundi(r.length()))
			last_where[c] = c.position
			known[c] = true
			var lat := r.dot(Vector2(dir.y, -dir.x))
			if side.has(c) and side[c] != (ahead > 0.0) and r.length() < 65.0 and t > 0.0 and absf(c.position.y - y) < 14.0:
				var way := c.f2.dot(dir)
				if way < -0.7 and lat < 0.0: met += 1
				elif way > 0.7 and absf(lat) < 14.0: same += 1
				else: cross += 1
			side[c] = ahead > 0.0
		if tick % 30 == 0 and t > 0.0:
			for c in tr.cars:
				if c.mode == "road" and not c.route.is_empty():
					var rd: Array = c._at(c.s)[3].road
					if rd[0] == road[0] and rd[1] == road[1]: on_road += 1
			ppl += tr.cars.size()
		for c in known.keys():
			if not now.has(c):
				if t > 0.0 and in_sight(last_where[c]): gone.append(roundi((last_where[c] as Vector3).distance_to(g.car.global_position)))
				known.erase(c)
				side.erase(c)
	var mins := secs / 60.0
	popped.sort()
	gone.sort()
	var least: float = w[4]
	var half := maxf(1.0, secs * 2.0)
	check("oncoming, %s at %d mph" % [w[0], mph], met / mins >= least and same <= met * 3 + 20,
		"%.1f a minute coming, %.1f going the same way, %.1f others; %.0f cars about, %.1f on this road; %.1f min on %s '%s'" % [met / mins, same / mins,
		cross / mins, ppl / half, on_road / half, mins, line[1][2][2], line[1][2][0]])
	check("none come or go in sight, %s at %d mph" % [w[0], mph], (popped.is_empty() or popped[0] >= 350) and (gone.is_empty() or gone[0] >= 350),
		"%d came in view at %s m, %d went at %s m; step %.0f us" % [popped.size(), popped.slice(0, 5), gone.size(), gone.slice(0, 5), float(us) / maxi(1, count)])
	tr.free()


func in_sight(q: Vector3) -> bool:
	return g.cam.is_position_in_frustum(q + Vector3(0, 0.8, 0))


# ---------- 4. twenty minutes of traffic ----------

func jams() -> void:
	var longest := 0.0
	var where := ""
	var spin_cars := {}
	var spun := 0.0
	var stands := 0
	var moved := 0.0
	var ticks := 0
	var over := 0
	var pairs := {}
	for k in TOWNS.size():
		if one_town >= 0 and one_town != k: continue
		g.tiles.clear()
		load_round(TOWNS[k], 900.0)
		var p: Vector2 = TOWNS[k]
		g.cam.global_position = Vector3(p.x, 900.0, p.y)
		g.car.global_position = Vector3(p.x, 60.0, p.y)
		var tr := new_traffic(sd * 10 + k)
		tr.max_cars = max_cars
		var stood := {}
		var watch := {}
		for f in 240 * 60:
			tr._step(DT)
			for c in tr.cars:
				if not watch.has(c): watch[c] = Watch.new()
				var w: Watch = watch[c]
				var before := w.spun
				w.see(yaw(c), rear(c), DT)
				spun += w.spun - before
				if w.spun > 0.035: spin_cars[w] = true
			for c in watch.keys():
				if not tr.cars.has(c): watch.erase(c)
			if f % 30 != 0: continue
			for c in tr.cars:
				var q := Vector2(c.position.x, c.position.z)
				var e: Array = stood.get(c, [q, 0.0])
				if q.distance_to(e[0]) < 1.0: e[1] += 0.5
				else: e = [q, 0.0]
				stood[c] = e
				ticks += 1
				if c.speed > 0.5: moved += 1.0
				if e[1] == 90.0:
					stands += 1
					if verbose: print("  stands 90 s: %s at %.1f,%.1f town %d t %.0f turning %s" % [c.style, q.x, q.y, k, f / 60.0, c.get("turning")])
				if e[1] > longest:
					longest = e[1]
					where = "%.0f,%.0f" % [q.x, q.y]
			for c in stood.keys():
				if not tr.cars.has(c): stood.erase(c)
			for i in tr.cars.size():
				for j in range(i + 1, tr.cars.size()):
					if inside(tr.cars[i], tr.cars[j]):
						over += 1
						var key := "%d %d %d" % [k, tr.cars[i].get_instance_id(), tr.cars[j].get_instance_id()]
						if verbose and not pairs.has(key): print("  inside: %.1f,%.1f town %d t %.0f %s %s" % [tr.cars[i].position.x, tr.cars[i].position.z, k, f / 60.0, tr.cars[i].f2, tr.cars[j].f2])
						pairs[key] = float(pairs.get(key, 0.0)) + 0.5
						if verbose and is_equal_approx(pairs[key], 4.0): print("  inside for 4 s: %s %s" % [about(tr.cars[i]), about(tr.cars[j])])
		tr.free()
	check("nobody spins in 20 minutes of traffic", spin_cars.is_empty(), "%d cars, %.0f degrees in all" % [spin_cars.size(), rad_to_deg(spun)])
	check("no lasting jam in 20 minutes", longest < 120.0 and stands <= 2, "longest stand %.0f s at %s, %d stands of 90 s; %.0f %% of the cars moving" % [longest, where, stands, 100.0 * moved / maxf(1.0, ticks)])
	check("cars keep out of each other", over < 500, "%d pairs, %.0f s in all" % [pairs.size(), over * 0.5])


func about(c: TrafficCar) -> String:
	return "%s at %.1f,%.1f speed %.1f gear %d turning %s, stands for %d, stuck %.0f" % [c.style, c.position.x, c.position.z, c.speed, c.gear, c.turning, c.waits_for, c.stuck_t]


func inside(a: TrafficCar, b: TrafficCar) -> bool:
	var d := Vector2(b.position.x - a.position.x, b.position.z - a.position.z)
	if d.length() > a.half_len + b.half_len or absf(a.position.y - b.position.y) > 2.0:
		return false
	for ax: Vector2 in [a.f2, a.f2.orthogonal(), b.f2, b.f2.orthogonal()]:
		var r := 0.0
		for c: TrafficCar in [a, b]:
			r += (c.half_len - 0.15) * absf(ax.dot(c.f2)) + (c.half_w - 0.15) * absf(ax.dot(c.f2.orthogonal()))
		if absf(d.dot(ax)) > r:
			return false
	return true
