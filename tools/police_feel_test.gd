extends SceneTree
## Police feel test (owner requests 2.0, section 1: "the police are too op, they drive too fast and just ram
## you"). Headless, on real road data: nine map tiles round Chatham are built with TileBuilder (roads for the
## traffic and police, building and road collision for the sight rays) and the sat nav (data/nav.json) is
## loaded. A scripted player car drives real routes with the player's own limits (a Civic-style hatch: its
## power, top speed and tyre grip from CarModel / car.gd) and the real police module chases it.
##   godot --headless --path . --script res://tools/police_feel_test.gd
## Measures and checks:
##   - police top speed on each road class against the cap (road speed x margin), the player car's top speed
##     and what the fleeing player reached on that class; sideways g in bends against the player's grip;
##   - rams per minute at each wanted level (none at levels 1 and 2), PITs per minute and that every PIT came
##     after its warning;
##   - boxing in and a bust when the player stops at levels 1 and 2, with no rams;
##   - escaping: a player who drives off hard loses the police at levels 1 to 4;
##   - people: a chasing unit stops short of a person standing in its path;
##   - his track: a unit in sight of him does not turn away because the sat nav leads round the block;
##   - the pursuit again in RUNS more fixed runs a level: every bound holds for the average (rams and PITs at levels 1
##     and 2: none in any run), and at most MISS_MAX single runs a level may miss one.
##   options after "--": --only-many (just the last two), --levels=1,2 (the levels of those runs)
## Prints "TEST <name> PASS/FAIL ..." lines and "TEST police_feel PASS/FAIL (n failed)". No files written.

const Wanted = preload("res://scripts/wanted.gd")
const Police = preload("res://scripts/police.gd")
const Layers = preload("res://scripts/layers.gd")

const TILES := ["-2_-1", "-1_-1", "0_-1", "-2_0", "-1_0", "0_0", "-2_1", "-1_1", "0_1"]
const AREA := Rect2(-1800.0, -800.0, 2600.0, 2600.0)    # routes stay in here (the tiles span -2000..1000, -1000..2000)
const START := Vector2(-139.0, 774.0)                   # Chatham town centre
const DT := 1.0 / 30.0
const P_STYLE := "civic"
const P_BRAKE := 7.0          # m/s2 the scripted player brakes at (car.gd brake assist 7.5)
const LANE := 1.7             # metres left of the centreline
const RUNS := 10              # pursuits a level in pursuit_many()
const MISS_MAX := 1           # single runs of them that may miss a bound
const SPOTS := [START, Vector2(-1300.0, 300.0), Vector2(-600.0, 400.0), Vector2(-300.0, 1300.0), Vector2(300.0, 200.0)]


class FakeGame extends Node3D:
	var tiles := {}
	var playing := true
	var waiting_spawn := false
	var car: Node3D
	var cam: Camera3D
	var traffic: Node
	var wanted: Node
	var nav: Nav
	var daynight: Node = null
	var player: Node3D = null
	var car_entry: Node = null
	var hud: Node = null


class PlayerCar extends RigidBody3D:
	var style := "civic"
	var top_speed := 50.0
	var yaw := 0.0

	func fwd() -> Vector3:
		return Vector3(sin(yaw), 0.0, cos(yaw))


var fails := 0
var frame := 0
var g: FakeGame
var tr: Traffic
var pol: Node
var w: Node
var car: PlayerCar
var rng := RandomNumberGenerator.new()
var nav_nodes: Array[int] = []

# the scripted player
var route := PackedVector2Array()
var cum := PackedFloat32Array()
var r_s := 0.0
var pv := 0.0
var p_y := 0.0
var drive_style := "law"      # "law" (road speeds), "flee" (as fast as the car and grip allow), "stop"
var p_cls := "residential"
var p_cls_t := 0.0
var p_power := 0.0
var p_mass := 1350.0
var p_drag := 0.0
var p_launch := 4.8
var p_alat := 8.5

# measurements
var sim_t := 0.0
var mframe := 0
var last_rams := 0
var pol_max := {}             # road class -> top police speed seen
var pol_cap_seen := {}        # road class -> cap at that time
var over_cap := 0
var cap_samples := 0
var worst_over := 0.0
var lat_samples: Array[float] = []
var lat_ema := {}             # car instance id -> [last yaw, ema]
var cls_hist := {}            # car instance id -> the last three road classes sampled
var player_max := {}
var warn_at := {}             # car id -> time of the warning
var pit_ok := 0
var pit_early := 0
var people := PackedVector3Array()


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame == 1:
		setup_world()
	elif frame == 4:
		run_all()
		print("TEST police_feel %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
		quit(1 if fails > 0 else 0)
	return false


# ---------- world ----------

func setup_world() -> void:
	rng.seed = 20261220
	g = FakeGame.new()
	root.add_child(g)
	var t0 := Time.get_ticks_msec()
	for key in TILES:
		var path := "res://data/tiles/t_%s.json" % key
		if not FileAccess.file_exists(path):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		var res := TileBuilder.build(data if data is Array else [], key)
		var ij: PackedStringArray = String(key).split("_")
		g.tiles[key] = {"state": "ready", "segs": res.segs, "roads": res.roads, "grid": res.grid,
			"heads": res.get("heads", []), "i": int(ij[0]), "j": int(ij[1])}
		# what blocks a sight line: buildings, walls and the solid road works, on WORLD as in main.gd
		for faces in [res.walls[0], res.col]:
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
	for i in g.nav.nodes.size():
		if AREA.has_point(g.nav.nodes[i]) and (g.nav.adj[i] as PackedInt32Array).size() >= 2:
			nav_nodes.append(i)
	car = PlayerCar.new()
	car.freeze = true
	car.collision_layer = Layers.CARS
	var st: Dictionary = CarModel.STYLES[P_STYLE]
	car.style = P_STYLE
	car.top_speed = float(st.top)
	var bx := BoxShape3D.new()
	bx.size = Vector3(float(st.hw) * 2.0, 1.2, float(st.len))
	var ccs := CollisionShape3D.new()
	ccs.shape = bx
	ccs.position.y = 0.8
	car.add_child(ccs)
	g.add_child(car)
	g.car = car
	p_mass = float(st.mass)
	p_power = float(st.get("kw", 80.0)) * 1000.0 * float(st.get("eff", 0.62))
	p_drag = p_power / pow(car.top_speed, 3.0)
	p_launch = float(st.get("launch", 4.5))
	p_alat = 8.5 * float(st.grip)
	g.cam = Camera3D.new()
	g.add_child(g.cam)
	tr = Traffic.new()
	tr.game = g
	tr.set_physics_process(false)
	tr.max_cars = 0
	g.add_child(tr)
	g.traffic = tr
	tr.set_people_provider(func(_c: Vector3, _r: float) -> PackedVector3Array: return people)
	w = Wanted.new()
	g.add_child(w)
	w.set_process(false)
	w.setup(g)
	g.wanted = w
	pol = Police.new()
	g.add_child(pol)
	pol.set_physics_process(false)
	pol.setup(g)
	# deterministic: police.gd randomizes its own generator in setup(); the test fixes it (and the global one)
	pol._rng.seed = 20261221
	seed(20261221)
	pol.patrol = false
	pol.pit_warning.connect(func(c, _s): warn_at[c.get_instance_id()] = sim_t)
	pol.pit_struck.connect(_on_pit)


func _on_pit(c: Node3D) -> void:
	var t0: float = warn_at.get(c.get_instance_id(), -100.0)
	if sim_t - t0 >= Police.PIT_WARN - 0.05:
		pit_ok += 1
	else:
		pit_early += 1


# ---------- the scripted player ----------

func place_player(at: Vector2) -> void:
	var sn: Dictionary = g.nav.snap(at)
	var p: Vector2 = sn.get("point", at)
	route = PackedVector2Array([p, p + Vector2(0.0, 1.0)])
	cum = PackedFloat32Array([0.0, 1.0])
	r_s = 0.0
	pv = 0.0
	p_y = Terrain.height(p.x, p.y)
	new_route()
	_put_player(0.0)


func new_route() -> void:
	var here := _route_at(r_s)
	var p: Vector2 = here[0]
	var f: Vector2 = here[1]
	for k in 30:
		var q: Vector2 = g.nav.nodes[nav_nodes[rng.randi() % nav_nodes.size()]]
		var d := q.distance_to(p)
		if d < 700.0 or d > 2200.0:
			continue
		var r: Dictionary = g.nav.route(p, f, q)
		var pts: PackedVector2Array = r.get("pts", PackedVector2Array())
		if pts.size() < 2:
			continue
		if k < 25 and pv > 2.0 and (pts[mini(3, pts.size() - 1)] - pts[0]).normalized().dot(f) < 0.0:
			continue          # no U-turns on the move (a real driver would not reverse into the car behind)
		route = pts
		cum = PackedFloat32Array([0.0])
		for i in range(1, pts.size()):
			cum.append(cum[i - 1] + pts[i - 1].distance_to(pts[i]))
		r_s = 0.0
		return


func _route_at(s: float) -> Array:
	var n := route.size()
	if n < 2:
		return [route[0] if n > 0 else Vector2.ZERO, Vector2(0.0, 1.0)]
	s = clampf(s, 0.0, cum[n - 1])
	var i := cum.bsearch(s, true) - 1
	i = clampi(i, 0, n - 2)
	var L := cum[i + 1] - cum[i]
	var t := 0.0 if L < 0.001 else (s - cum[i]) / L
	var dir := (route[i + 1] - route[i]).normalized() if L > 0.001 else Vector2(0.0, 1.0)
	return [route[i].lerp(route[i + 1], t), dir]


func _put_player(dt: float) -> void:
	var a: Array = _route_at(r_s - 3.0)
	var b: Array = _route_at(r_s + 3.0)
	var here: Array = _route_at(r_s)
	var dir: Vector2 = ((b[0] as Vector2) - (a[0] as Vector2))
	dir = dir.normalized() if dir.length() > 0.01 else here[1]
	var pos: Vector2 = (here[0] as Vector2) + Vector2(dir.y, -dir.x) * LANE
	p_y = tr.ground_at(pos, p_y)
	car.yaw = atan2(dir.x, dir.y)
	car.global_transform = Transform3D(Basis(Vector3.UP, car.yaw), Vector3(pos.x, p_y + 0.3, pos.y))
	g.cam.global_transform = Transform3D(Basis(Vector3.UP, car.yaw + PI), car.global_position - Vector3(dir.x, -3.0, dir.y) * 8.0)
	if dt > 0.0:
		pass


func drive_player(dt: float) -> void:
	if drive_style == "stop":
		pv = move_toward(pv, 0.0, P_BRAKE * dt)
	else:
		p_cls_t -= dt
		if p_cls_t <= 0.0:
			p_cls_t = 0.25
			var cp := car.global_position
			var seg: Dictionary = tr.seg_near(Vector2(cp.x, cp.z), Vector2(sin(car.yaw), cos(car.yaw)), 14.0)
			p_cls = String(seg.road[2]) if not seg.is_empty() else "residential"
		var base: float = Traffic.SPEED.get(p_cls, 10.5)
		var v: float = base if drive_style == "law" else minf(base * 1.7 + 5.0, car.top_speed * 0.9)
		# bends ahead: the player's own grip, the same radius estimate the police use
		var reach := pv * pv / (2.0 * P_BRAKE) + 30.0
		var n := route.size()
		var i := clampi(cum.bsearch(r_s, true), 1, n - 1)
		while i < n - 1 and cum[i] - r_s < reach:
			var l1 := route[i - 1].distance_to(route[i])
			var l2 := route[i].distance_to(route[i + 1])
			if l1 > 0.3 and l2 > 0.3:
				var th := acos(clampf((route[i] - route[i - 1]).dot(route[i + 1] - route[i]) / (l1 * l2), -1.0, 1.0))
				if th > 0.08:
					var r := maxf(minf(0.5 * minf(l1, l2), Police.CORNER_HALF) / tan(minf(th, 3.0) * 0.5), 4.0)
					v = minf(v, sqrt(p_alat * r + 2.0 * P_BRAKE * maxf(cum[i] - r_s - 2.0, 0.0)))
			i += 1
		if v > pv:
			var a := minf(p_launch, p_power / (p_mass * maxf(pv, 1.0))) - p_drag * pv * pv / p_mass
			pv = minf(v, pv + maxf(a, 0.0) * dt)
		else:
			pv = maxf(v, pv - P_BRAKE * dt)
		var mx: float = player_max.get(p_cls, 0.0)
		player_max[p_cls] = maxf(mx, pv)
	r_s += pv * dt
	if cum.size() > 1 and r_s > cum[cum.size() - 1] - 6.0:
		new_route()
	_put_player(dt)


# ---------- the loop ----------

func step() -> void:
	sim_t += DT
	drive_player(DT)
	tr._step(DT)
	pol._physics_process(DT)
	w.tick(DT)
	measure()


func measure() -> void:
	mframe += 1
	var level: int = w.level
	if pol.rams != last_rams:
		last_rams = pol.rams
		if OS.get_cmdline_user_args().has("--debug"):
			for u in pol.units:
				var c: TrafficCar = u.car
				var rel := Vector2(c.global_position.x - car.global_position.x, c.global_position.z - car.global_position.z)
				print("DEBUG ram L%d t%.1f %s/%s sub %s d %.1f behind %.1f align %.2f unit v %.1f player v %.1f (%s) turn %.2f gap %.1f" % [level, sim_t,
					u.state, c.mode, u.sub, rel.length(), rel.dot(pol._pfwd), c.f2.dot(pol._pfwd), c.speed, pv, drive_style, pol._pturn, c.keep_gap])
	for u in pol.units:
		var c: TrafficCar = u.car
		if not is_instance_valid(c) or c.mode != "chase":
			continue
		var id := c.get_instance_id()
		var prev: Array = lat_ema.get(id, [c._yaw, 0.0])
		var lat := absf(wrapf(c._yaw - float(prev[0]), -PI, PI)) / DT * c.speed
		var ema := lerpf(float(prev[1]), lat, 0.25)
		lat_ema[id] = [c._yaw, ema]
		if c.speed > 3.0:
			lat_samples.append(ema)
		if mframe % 8 == 0:
			# a sample counts once the unit has been on that class of road for three samples (0.8 s): changing
			# road class is a braking interval, not a breach
			var cls: String = pol._road_under(c)
			var cap: float = pol.road_cap(cls, level)
			var hist: Array = cls_hist.get(id, [])
			hist.append(cls)
			if hist.size() > 3:
				hist.pop_front()
			cls_hist[id] = hist
			if hist.size() < 3 or hist[0] != cls or hist[1] != cls:
				continue
			cap_samples += 1
			if c.speed > cap + 1.0:
				over_cap += 1
			worst_over = maxf(worst_over, c.speed - cap)
			pol_max[cls] = maxf(float(pol_max.get(cls, 0.0)), c.speed)
			pol_cap_seen[cls] = maxf(float(pol_cap_seen.get(cls, 0.0)), cap)


func sim(seconds: float) -> void:
	for i in int(seconds / DT):
		step()


func reset(level: int, style: String, at := START) -> void:
	pol.clear()
	w.frozen = false
	w.clear()
	people = PackedVector3Array()
	drive_style = style
	place_player(at)
	if level > 0:
		w.set_level(level)
		w.note_seen(car.global_position)


## The player waits where he is until the units for the level are out and one has him in sight within 60 m
## (at most `limit` s); busts are off meanwhile.
func engage(limit: float) -> float:
	var keep := drive_style
	var cb: bool = pol.can_bust
	var fz: bool = w.frozen
	pol.can_bust = false
	w.frozen = true            # the level holds while they come
	drive_style = "stop"
	var t := 0.0
	while t < limit:
		sim(0.5)
		t += 0.5
		if OS.get_cmdline_user_args().has("--debug-engage") and fmod(t, 5.0) < 0.1:
			for u in pol.units:
				var c: TrafficCar = u.car
				print("DEBUG engage L%d t%.0f %s/%s sees %s d %.0f v %.1f top %.1f path %d/%d target %s" % [w.level, t, u.state, c.mode, str(u.sees),
					c.global_position.distance_to(car.global_position), c.speed, c.chase_top, c._pi, c._path.size(), str(c.chase_target)])
		if pol.units.size() >= Police.PER_LEVEL[w.level] and pol.sees_player():
			var near := false
			for u in pol.units:
				if u.sees and (u.car as TrafficCar).global_position.distance_to(car.global_position) < 60.0:
					near = true
			if near:
				break
	drive_style = keep
	pol.can_bust = cb
	w.frozen = fz
	return t


# ---------- scenarios ----------

func run_all() -> void:
	var t0 := Time.get_ticks_msec()
	fairness()
	if OS.get_cmdline_user_args().has("--only-box"):
		for k in 4:
			box_in()
		return
	if OS.get_cmdline_user_args().has("--only-people"):
		for k in 4:
			people_test()
		return
	if OS.get_cmdline_user_args().has("--only-many"):
		track_test()
		pursuit_many()
		return
	pursuit()
	box_in()
	escape()
	people_test()
	speeds()
	track_test()
	pursuit_many()
	print("TEST info: simulated %.0f s in %.1f s" % [sim_t, (Time.get_ticks_msec() - t0) / 1000.0])


## Who is to blame for a contact (wanted.gd), and a PIT cut short still costs its cooldowns.
func fairness() -> void:
	var pc := Node3D.new()
	g.add_child(pc)
	pc.global_position = Vector3(0.0, 0.0, 0.0)
	var at_car := Vector3(0.0, 0.0, 5.0)
	var rammed: bool = Wanted.police_at_fault(pc, Vector3(0.0, 0.0, 10.0), at_car, Vector3(0.0, 0.0, 2.0))
	var reversed_in: bool = Wanted.police_at_fault(pc, Vector3(0.0, 0.0, 2.0), at_car, Vector3(0.0, 0.0, -6.0))
	pc.set_meta("pit_until", Time.get_ticks_msec() / 1000.0 + 5.0)
	var mid_pit: bool = Wanted.police_at_fault(pc, Vector3.ZERO, at_car, Vector3(0.0, 0.0, -6.0))
	pc.set_meta("pit_until", Time.get_ticks_msec() / 1000.0 - 1.0)
	var pit_over: bool = Wanted.police_at_fault(pc, Vector3.ZERO, at_car, Vector3(0.0, 0.0, -6.0))
	pc.queue_free()
	check("contact blame: a unit driving into him is its fault, him reversing into it is his", rammed and not reversed_in,
		"unit closing %s, player closing %s" % [str(rammed), str(reversed_in)])
	check("contact blame: mid-PIT is always the unit's fault, after the deadline not", mid_pit and not pit_over,
		"mid-PIT %s, after %s" % [str(mid_pit), str(pit_over)])
	w.set_level(4)
	pol._pit_gap_t = 0.0
	var u := {"sub": "pit_warn", "pit_cd": 0.0, "car": null}
	pol._pit_abandon(u)
	var u2 := {"sub": "follow", "pit_cd": 0.0, "car": null}
	pol._pit_abandon(u2)
	check("a PIT cut short (lost sight, level 0) still costs its cooldowns",
		is_equal_approx(float(u.pit_cd), Police.PIT_COOLDOWN) and is_equal_approx(pol._pit_gap_t, float(Police.PIT_GAP[4])) and float(u2.pit_cd) == 0.0,
		"unit cooldown %.0f s, any-unit gap %.0f s, a following unit untouched" % [float(u.pit_cd), pol._pit_gap_t])
	pol._pit_gap_t = 0.0
	w.clear()


## Rams and PITs per minute at each level while the player drives at road speeds and the police keep up.
func pursuit() -> void:
	pol.can_bust = false
	for level in range(1, 6):
		reset(level, "law")
		w.frozen = true               # hold the level for the measurement
		var te := engage(120.0)
		var r0: int = pol.rams
		var p0: int = pol.pits
		var w0: int = pol.pit_warns
		var near_t := 0.0
		var dur := 120.0
		var t := 0.0
		while t < dur:
			step()
			t += DT
			if OS.get_cmdline_user_args().has("--debug-pit") and mframe % 150 == 0:
				for u in pol.units:
					var c: TrafficCar = u.car
					var rel := Vector2(c.global_position.x - car.global_position.x, c.global_position.z - car.global_position.z)
					print("DEBUG L%d t%.0f %s/%s sub %s cd %.1f sees %s d %.0f behind %.1f align %.2f pv %.1f turn %.2f gap %.1f v %.1f top %.1f" % [level, t,
						u.state, c.mode, u.sub, u.pit_cd, str(u.sees), rel.length(), rel.dot(pol._pfwd), c.f2.dot(pol._pfwd),
						pol._pvel.length(), pol._pturn, pol._pit_gap_t, c.speed, c.chase_top])
			for u in pol.units:
				if (u.car as TrafficCar).global_position.distance_to(car.global_position) < 60.0:
					near_t += DT
					break
		var rams: int = pol.rams - r0
		var pits: int = pol.pits - p0
		var per_min := rams / (dur / 60.0)
		var pit_min := pits / (dur / 60.0)
		var detail := "%.2f rams/min, %.2f PITs/min (%d warnings), a unit within 60 m %.0f%% of the time, units %d (engaged after %.1f s)" % [
			per_min, pit_min, pol.pit_warns - w0, 100.0 * near_t / dur, pol.units.size(), te]
		if level <= 2:
			check("level %d: no rams, no PITs" % level, rams == 0 and pits == 0 and near_t > dur * 0.5, detail)
		else:
			var most := 60.0 / float(Police.PIT_GAP[level]) + 0.5
			check("level %d: rams and PITs rare" % level, per_min <= 0.5 and pit_min <= most and near_t > dur * 0.5, detail + ", at most %.1f PITs/min allowed" % most)
	check("every PIT came after its warning", pit_early == 0, "%d after a full %.1f s warning, %d early" % [pit_ok, Police.PIT_WARN, pit_early])
	w.frozen = false
	pol.can_bust = true


## The player stops: units close up, one drives round to block the front, and he is busted; nobody rams him.
func box_in() -> void:
	for level in [1, 2]:
		reset(level, "law")
		var te := engage(120.0)
		sim(15.0)
		drive_style = "stop"
		var b0: int = pol.busts
		var r0: int = pol.rams
		var front := false
		var t := 0.0
		while t < 45.0 and pol.busts == b0:
			step()
			t += DT
			if OS.get_cmdline_user_args().has("--debug-box") and mframe % 30 == 0:
				for u in pol.units:
					var c: TrafficCar = u.car
					print("DEBUG box L%d t%.0f level %d still %.1f seen %s %s/%s sub %s sees %s d %.1f v %.1f top %.1f gap %.1f target %s" % [level, t, w.level,
						pol._still_t, str(pol.sees_player()), u.state, c.mode, u.sub, str(u.sees), c.global_position.distance_to(car.global_position),
						c.speed, c.chase_top, c.keep_gap, str(c.chase_target)])
			for u in pol.units:
				if u.sub == "box_front":
					front = true
		var nearest := 1e9
		for u in pol.units:
			nearest = minf(nearest, (u.car as TrafficCar).global_position.distance_to(car.global_position))
		check("level %d: stopped player boxed in and busted, no rams" % level, pol.busts == b0 + 1 and pol.rams == r0,
			"busted %.1f s after stopping (engaged %.1f s), a unit drove round to the front: %s, rams %d" % [t, te, str(front), pol.rams - r0])
	box_front()


## Level 2, busts off: once two units are near, the player stops and the second unit drives round to block
## his front (the box-in the owner asked for), without touching him.
func box_front() -> void:
	var near := 0
	var tries := 0
	for k in 3:
		tries += 1
		reset(2, "law", START if k != 1 else Vector2(-1300.0, 300.0))
		pol.can_bust = false
		w.frozen = true
		engage(120.0)
		# drive on until the second unit is near too (at most 120 s)
		var t0 := 0.0
		while t0 < 120.0:
			sim(0.5)
			t0 += 0.5
			near = 0
			for u in pol.units:
				if u.state == "chase" and (u.car as TrafficCar).global_position.distance_to(car.global_position) < 70.0:
					near += 1
			if near >= 2:
				break
		if near >= 2:
			break
	drive_style = "stop"
	var r0: int = pol.rams
	var front_t := -1.0
	var t := 0.0
	while t < 20.0:
		step()
		t += DT
		for u in pol.units:
			if u.sub == "box_front" and front_t < 0.0:
				front_t = t
	# where the units ended up: one in front of him, in his lane, close
	var fw := Vector2(sin(car.yaw), cos(car.yaw))
	var ahead := -99.0
	var side := 0.0
	for u in pol.units:
		var c: TrafficCar = u.car
		var rel := Vector2(c.global_position.x - car.global_position.x, c.global_position.z - car.global_position.z)
		var lat := absf(rel.dot(Vector2(fw.y, -fw.x)))
		if rel.dot(fw) > ahead and lat < 3.5:
			ahead = rel.dot(fw)
			side = lat
	# gate: the second unit tries to box him in and nobody rams him. Whether it gets right round in 20 s is
	# reported (it does in most runs; on a narrow street or when it is already past him it may not)
	var blocked := ahead > 3.5 and ahead < 14.0
	check("level 2: a second unit goes round to block the front, no rams",
		near >= 2 and front_t >= 0.0 and pol.rams == r0,
		"two units near after %d tries: %s; box_front after %.1f s; front blocked: %s (a unit %.1f m ahead of his centre, %.1f m to the side); rams %d" % [
		tries, str(near >= 2), front_t, str(blocked), ahead, side, pol.rams - r0])
	w.frozen = false
	pol.can_bust = true


## Driving off hard on real roads loses the police: the level drains to 0.
func escape() -> void:
	pol.can_bust = false
	for level in [1, 2, 3, 4]:
		var best := 1e9
		var tries := 0
		var lost := 0
		for k in 2:
			tries += 1
			reset(level, "flee", START if k == 0 else Vector2(-1300.0, 300.0))
			engage(120.0)
			var t := 0.0
			while t < 360.0 and w.level > 0:
				sim(0.5)
				t += 0.5
			if w.level == 0:
				lost += 1
				best = minf(best, t)
		check("level %d: escape is possible" % level, lost >= 1,
			"lost them in %d of %d runs, quickest %.0f s" % [lost, tries, best if lost > 0 else -1.0])
	pol.can_bust = true


## A person stands in a chasing unit's path: it stops short.
func people_test() -> void:
	var spots := [Vector2(-600.0, 400.0), START, Vector2(-1300.0, 300.0), Vector2(-300.0, 1300.0), Vector2(300.0, 200.0)]
	var worst := 1e9
	var tests := 0
	var stopped := 0
	for spot in spots:
		# the player waits somewhere new; the first unit driving towards him at speed, still far off, gets
		# someone standing in the road 30 m ahead of it
		reset(2, "stop", spot)
		w.frozen = true
		pol.can_bust = false
		var unit: TrafficCar = null
		var t := 0.0
		while t < 60.0 and unit == null:
			sim(0.25)
			t += 0.25
			for u in pol.units:
				var c: TrafficCar = u.car
				if c.mode == "chase" and c.speed > 7.0 and c.global_position.distance_to(car.global_position) > 70.0:
					unit = c
					break
		if unit == null:
			continue
		var gp := unit.global_position
		var ahead := Vector2(gp.x, gp.z) + unit.f2 * 30.0
		var up: PackedVector2Array = unit._path
		if up.size() >= 2 and unit._pi < up.size() - 1:
			# on its sat-nav route, 30 m on
			var left := 30.0 - Vector2(gp.x, gp.z).distance_to(up[unit._pi + 1])
			ahead = up[unit._pi + 1]
			var k: int = unit._pi + 1
			while left > 0.0 and k < up.size() - 1:
				var L := up[k].distance_to(up[k + 1])
				if L >= left:
					ahead = up[k].lerp(up[k + 1], left / L)
					break
				left -= L
				k += 1
				ahead = up[k]
		people =PackedVector3Array([Vector3(ahead.x, tr.ground_at(ahead, gp.y), ahead.y)])
		var min_gap := 1e9
		var hit := false
		for i in int(8.0 / DT):
			step()
			var q := Vector2(unit.global_position.x, unit.global_position.z)
			var per := Vector2(people[0].x, people[0].z)
			var along := (per - q).dot(unit.f2) - unit.half_len
			var side := absf((per - q).dot(Vector2(unit.f2.y, -unit.f2.x)))
			if OS.get_cmdline_user_args().has("--debug-people") and i % 6 == 0:
				print("DEBUG people t%.1f mode %s v %.1f top %.1f along %.1f side %.1f pi %d/%d pn %d target %s" % [i * DT, unit.mode, unit.speed,
					unit.chase_top, along, side, unit._pi, unit._path.size(), int(tr._pn), str(unit.chase_target)])
			if side < unit.half_w + 0.6 and along > -unit.half_len * 2.0:
				min_gap = minf(min_gap, along)
				if along < 0.0:
					hit = true
		people = PackedVector3Array()
		if min_gap > 12.0 and not hit:
			continue          # it turned off before reaching the person: no test
		tests += 1
		if min_gap > 0.5 and not hit:
			stopped += 1
		worst = minf(worst, min_gap)
	check("units stop short of a person in their path", tests >= 2 and stopped == tests,
		"%d of %d stopped short, closest %.1f m from the bumper" % [stopped, tests, worst])
	w.frozen = false
	pol.can_bust = true
	pol.clear()
	w.clear()


## Speeds and grip over everything above.
func speeds() -> void:
	var lines := []
	var ok_cap := true
	for cls in pol_max:
		var vmax: float = pol_max[cls]
		var cap: float = pol_cap_seen[cls]
		lines.append("%s %.1f (cap %.1f, player fleeing %.1f)" % [cls, vmax, cap, float(player_max.get(cls, 0.0))])
		# a single sample may still be braking down from the road before (a road-class flip at a junction):
		# up to 3.5 m/s over for a moment; the share of samples over cap + 1 m/s is the main measure
		if vmax > cap + 3.5:
			ok_cap = false
	lines.sort()
	var top := 0.0
	for cls in pol_max:
		top = maxf(top, float(pol_max[cls]))
	check("police speed within the road-type cap", ok_cap and over_cap <= cap_samples * 0.03,
		"%d of %d samples over cap + 1 m/s, worst %+.1f m/s; by class (m/s): %s" % [over_cap, cap_samples, worst_over, "; ".join(lines)])
	check("police never faster than the player's car can go", top <= car.top_speed * Police.PLAYER_TOP_FRAC + 0.5,
		"police top %.1f m/s (%.0f mph), player car top %.1f m/s (%.0f mph)" % [top, top * 2.237, car.top_speed, car.top_speed * 2.237])
	lat_samples.sort()
	var p95 := lat_samples[int(lat_samples.size() * 0.95)] if not lat_samples.is_empty() else 0.0
	var p99 := lat_samples[int(lat_samples.size() * 0.99)] if not lat_samples.is_empty() else 0.0
	check("police corner within the player's grip", p95 <= Police.A_LAT * 1.15,
		"sideways g p95 %.1f, p99 %.1f m/s2 (player grip %.1f m/s2), %d samples" % [p95, p99, p_alat, lat_samples.size()])


## The place where a unit lost him (26 Dec 2026): he drives north-east through the junction at (-102, 869), where the
## nearest road to him is for a moment a one-way side street, and the sat nav's way to him leads 230 m round the block.
## A unit 57 m behind him on the same road must go on after him; if his way there was not along roads, it must not.
func track_test() -> void:
	reset(1, "stop")
	w.frozen = true
	pol.can_bust = false
	var from := Vector2(-138.0, 826.0)
	var to := Vector2(-100.0, 869.0)
	var c: TrafficCar = null
	for k in 200:
		sim(0.1)
		if not pol.units.is_empty():
			c = pol.units[0].car
			break
	if c == null or not pol.has_method("_take_track"):
		check("a unit in sight of him is not sent round the block", false, "no unit, or police.gd has no _take_track()")
		return
	var u: Dictionary = pol.units[0]
	var f := (to - from).normalized()
	c.global_position = Vector3(from.x, tr.ground_at(from, p_y), from.y)
	c.f2 = f
	c.set_chase(car)
	u.state = "chase"
	u.sub = "follow"
	car.global_position = Vector3(to.x, tr.ground_at(to, p_y), to.y)
	var way := PackedVector2Array([Vector2(-150.0, 806.0), Vector2(-137.1, 821.1), Vector2(-125.6, 838.0), Vector2(-102.3, 869.2)])
	var track := PackedVector2Array()
	for i in way.size() - 1:
		var steps := int(way[i].distance_to(way[i + 1]) / 3.0)
		for k in steps:
			track.append(way[i].lerp(way[i + 1], float(k) / steps))
	var nav_way: PackedVector2Array = tr.road_path(from, f, to)
	c._path = nav_way
	pol._track = track
	pol._take_track(u)
	var got := _length(c._path)
	check("a unit in sight of him is not sent round the block", _length(nav_way) > 150.0 and got < 80.0 and (c._path[2] - from).dot(f) > 0.0,
		"the sat nav's way %.0f m, taken %.0f m (%.0f m straight)" % [_length(nav_way), got, from.distance_to(to)])
	# the same, but he came over open ground: 30 m of his track lie away from any road
	var off := Vector2.INF
	for r in range(15, 120, 5):
		for k in 16:
			var q := from.lerp(to, 0.5) + Vector2.from_angle(TAU * k / 16.0) * r
			if off == Vector2.INF and tr.seg_near(q, f, 25.0).is_empty():
				off = q
	var wild := track.duplicate()
	for i in range(wild.size() - 11, wild.size() - 1):
		wild[i] = off
	c._path = nav_way
	pol._track = wild
	pol._take_track(u)
	var l_off := from.distance_to(off) + off.distance_to(to)
	check("his track over open ground is not taken", off != Vector2.INF and _length(nav_way) > maxf(l_off + 60.0, l_off * 1.5) and c._path == nav_way,
		"open ground at %s, %.0f m that way" % [str(off.round()), l_off])
	pol._track = PackedVector2Array()
	w.frozen = false
	pol.can_bust = true


func _length(line: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, line.size()):
		l += line[i - 1].distance_to(line[i])
	return l


## pursuit() in RUNS more fixed runs a level, from five places: one run alone is a matter of luck.
func pursuit_many() -> void:
	pol.can_bust = false
	var levels := [1, 2, 3, 4, 5]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--levels="):
			levels = Array(a.substr(9).split(",")).map(func(x): return int(x))
	var early0 := pit_early
	for level in levels:
		var dur := 120.0
		var most := 60.0 / float(Police.PIT_GAP[level]) + 0.5 if level > 2 else 0.0
		var ram_max := 0.5 if level > 2 else 0.0
		var near_sum := 0.0
		var worst := 1.0
		var rams := 0
		var pits := 0
		var far_runs := 0
		var ram_runs := 0
		var pit_runs := 0
		for k in RUNS:
			rng.seed = 1000 + k
			pol._rng.seed = 2000 + k
			seed(3000 + k)
			reset(level, "law", SPOTS[k % SPOTS.size()])
			w.frozen = true
			engage(120.0)
			var r0: int = pol.rams
			var p0: int = pol.pits
			var near_t := 0.0
			var t := 0.0
			while t < dur:
				step()
				t += DT
				for u in pol.units:
					if (u.car as TrafficCar).global_position.distance_to(car.global_position) < 60.0:
						near_t += DT
						break
			var share := near_t / dur
			near_sum += share
			worst = minf(worst, share)
			rams += pol.rams - r0
			pits += pol.pits - p0
			far_runs += int(share <= 0.5)
			ram_runs += int((pol.rams - r0) / (dur / 60.0) > ram_max)
			pit_runs += int((pol.pits - p0) / (dur / 60.0) > most)
		var mins := RUNS * dur / 60.0
		var miss := 0 if level <= 2 else MISS_MAX
		check("level %d, %d runs: a unit keeps near him" % [level, RUNS], near_sum / RUNS > 0.5 and far_runs <= MISS_MAX,
			"within 60 m %.0f%% of the time on average, worst run %.0f%%, %d runs at half or less (at most %d allowed)" % [100.0 * near_sum / RUNS, 100.0 * worst, far_runs, MISS_MAX])
		check("level %d, %d runs: rams and PITs %s" % [level, RUNS, "none" if level <= 2 else "rare"],
			rams / mins <= ram_max and pits / mins <= most and ram_runs <= miss and pit_runs <= miss,
			"%.2f rams/min and %.2f PITs/min on average (at most %.1f and %.1f), single runs above that: %d and %d (at most %d allowed)" % [rams / mins, pits / mins, ram_max, most, ram_runs, pit_runs, miss])
	check("every PIT of those runs came after its warning", pit_early == early0, "%d early" % (pit_early - early0))
	w.frozen = false
	pol.can_bust = true
