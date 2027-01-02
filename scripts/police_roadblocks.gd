extends Node
## Roadblocks and spike strips ahead of the player (2.2, docs/PLAN_2_2_OPEN_WORLD.md section 1), wanted level 3 up.
##
## - Where: the road ahead is walked over data/nav.json from the player's car (straightest way on, same road
##   first). The named places in data/police_roadblocks.json come first (Rochester Bridge, both Medway Tunnel
##   mouths, Blue Bell Hill, the A2), else any straight on a tertiary road or bigger, away from junctions.
## - Fair (find_site() refuses anything else):
##     * never in view: every corner of it is out of the camera's picture, behind something solid, or more than
##       VIEW_FAR m away, now and where the camera will be half a second later;
##     * never near: at least NEAR_MIN m and NEAR_T s of driving ahead;
##     * seen in time: the straight before it gives SEE_T s at the road's pace x 1.3 (or the player's speed if
##       higher) plus the room to brake to a stand, with no bend or crest of the road in the way;
##     * never on traffic or people, and no car that could not stop short of it;
##     * a gap a car fits through (GAP_3 m, or GAP_5 "just" at level 5), checked against walls and parked cars.
## - "block" (level 3 up): police cars across part of the road, a taper of cones, officers beside them. On a two-way
##   road the gap is the oncoming lane, with cones across it at levels 3 and 4 that fly when hit; on a one-way road it
##   is the right-hand lane. At level 5 there are two rows ROW_GAP m apart with the narrow gap.
## - "strip" (level 3 up): one police car at the kerb with its lights on and an officer beside it, who throws spikes
##   across all but the gap lane. They are down flat at least STRIP_REACT s before the player gets there, or are
##   not thrown at all; strip_thrown fires as they go. A wheel that crosses bursts (scripts/tyre_damage.gd).
## - Traffic: hold_speed(car), asked by traffic.gd, stops it short of the block; on a one-way road the gap lane is
##   waved through at WAVE_V, so a queue never fills the way out. Oncoming traffic is held HOLD_FAR m past it. A car
##   that traffic puts down in between goes back to the pool unseen, or drives out through the gap (_sweep()).
## - police.gd starts no spin-out (PIT) while he is PIT_FREE_T s or less from it: one threat at a time.
## - One at a time, then GAP_T[level] s of peace. It goes once passed, lost, too old or the level is under 3: at once
##   if nobody can see it, else the cars drive off first.
## The strip and cones use assets/models/pol_spike_link.glb and pol_cone.glb once imported, plain shapes until then.
## Cars are traffic.spawn_special() vehicles with police.gd's light bar and livery, never police.gd "units": they
## do not chase, ram or bust anybody. Officers are figure.gd people and only stand there and step out of the way.
##
## Integration (main.gd, traffic.gd, car.gd, garage.gd): docs/INTEGRATE_2_2.md. No input actions, no flags.
## Signals: block_placed(kind, pos), block_warning(kind, metres, pos) once, WARN_T s before it (message and yelp),
##   strip_thrown(pos), strip_hit(wheel), cone_hit(pos, speed), block_passed(kind), block_gone.
## Cost: no tick at all under level 3 with nothing standing. Looking for a place: one possible place tested a frame,
## a new list of them every LOOK_EVERY s at most. Standing: a few dozen sums a frame, one draw call for the cones and one for the strip.
## Test: tools/police_roadblocks_test.gd

const Layers = preload("res://scripts/layers.gd")

signal block_placed(kind: String, pos: Vector3)
signal block_warning(kind: String, metres: float, pos: Vector3)
signal strip_thrown(pos: Vector3)
signal strip_hit(wheel: int)
signal cone_hit(pos: Vector3, speed: float)
signal block_passed(kind: String)
signal block_gone

const DATA := "res://data/police_roadblocks.json"
const MIN_LEVEL := 3
const FIRST_T := 10.0                               # s at level 3 before the first one
const GAP_T := [0.0, 0.0, 0.0, 45.0, 38.0, 28.0]    # s of peace between two, by level
const STRIP_SHARE := [0.0, 0.0, 0.0, 0.4, 0.35, 0.25]
const LOOK_EVERY := 0.5
const TRY_MAX := 6

# ---- fairness ----
const NEAR_MIN := 170.0
const NEAR_T := 8.0
const LOOK_MAX := 700.0
const VIEW_FAR := 460.0          # m: a car is under three pixels high at 1080p, its lamps still off
const LAMPS_AT := 400.0          # m: the light bars come on
const SEE_T := 2.0
const SEE_BRAKE := 6.5           # m/s2
const WARN_T := 6.0
const LOST_T := 5.0              # s unseen: they do not know where to put one

# ---- the layout (metres; x along the player's way, lat to his left of the centreline) ----
const CAR_L := 4.78              # TrafficCar's collision box for the police body
const CAR_W := 1.8
const CAR_EXT := 4.7             # most road width one car covers
const GAP_3 := 3.4
const GAP_5 := 2.7               # the widest car the player can drive is 2.03
const ROW_GAP := 24.0
const HOLD_NEAR := 18.0          # traffic going his way stops this far short
const HOLD_FAR := 45.0           # oncoming traffic stops this far past the last row
const WAVE_V := 8.0
const MOVE_OVER := 75.0
const W_MIN := 7.4
const W_MAX := 15.0
const OFF_LINE := 0.9             # the road may bend this far off the block's straight line
const NO_CLASS_FROM := 3         # nav classes from here (local streets) never get one

# ---- the spike strip ----
const STRIP_THROW := 5.5         # s before he gets there
const STRIP_OUT := 0.7           # s to roll out
const STRIP_REACT := 3.0         # s it lies in plain sight before he reaches it
const LINK := 0.35

const MAX_CONES := 24
const MAX_LINKS := 44
const MAX_OFFICERS := 4
const PIT_FREE_T := 10.0          # s: police.gd needs up to 9.9 s from lining up to striking
const DONE_WAIT := 6.0           # s a finished block stands if somebody is looking at it
const AGE_MAX := 120.0

var game: Node = null
var enabled := true
var allow_strips := true
var pinches: Array = []           # [{name, pos: Vector2, dir: Vector2, radius}]
## The block that stands now ({} if none): what find_site() returned plus "state" ("up", "done", "off").
var site := {}
var cars: Array[TrafficCar] = []
var placed := 0                   # this session (tests, debug printout)

var _rng := RandomNumberGenerator.new()
var _wait := FIRST_T
var _todo: Array = []             # cars and officers still to come out, one a frame
var _bars: Array = []             # light bar of cars[i]
var _t := 0.0
var _tick := 0.0
var _lit := false
var _warned := false
var _passed := false
var _pp := Vector3.INF
var _pv := Vector2.ZERO
var _px := 0.0                    # the player in the block's own coordinates
var _plat := 0.0
var _officers: Array = []         # [{node, fig, on, lat}]
var _figure: Script = null
var _exit: Node3D = null
var _q: PhysicsRayQueryParameters3D = null
var _sq: PhysicsShapeQueryParameters3D = null
# cones: resting place, then a simple throw
var _cones: MultiMeshInstance3D = null
var _cone_p := PackedVector3Array()
var _cone_v := PackedVector3Array()
var _cone_s := PackedByteArray()  # 0 standing, 1 flying, 2 lying
var _cone_n := 0
var _cones_fly := 0
# the strip
var _strip: MultiMeshInstance3D = null
var _strip_s := "in"              # "in" | "out" (thrown) | "back"
var _strip_t := 0.0
var _strip_up := 0.03              # m the links' origin lies above the road (the box is centred on it)
var _wheel_x := PackedFloat32Array([NAN, NAN, NAN, NAN])
# the road ahead (walk())
var _w_p := PackedVector2Array()
var _w_d := PackedFloat32Array()
var _w_c := PackedInt32Array()
var _w_j := PackedFloat32Array()  # distances of the junctions
# the search in hand
var _try: Array[Dictionary] = []
var _try_i := 0
var _try_full := 0
var _try_v := 0.0
var _try_level := 0
var _try_kind := "block"


func setup(g: Node) -> void:
	game = g
	_rng.randomize()
	_load()
	if ResourceLoader.exists("res://scripts/figure.gd"):
		_figure = load("res://scripts/figure.gd")
	_q = PhysicsRayQueryParameters3D.new()
	_q.collision_mask = Layers.SIGHT_MASK
	_sq = PhysicsShapeQueryParameters3D.new()
	_sq.shape = BoxShape3D.new()
	_sq.collision_mask = Layers.WORLD
	_exit = Node3D.new()
	add_child(_exit)
	var w: Node = g.get("wanted")
	if w != null:
		w.level_changed.connect(_on_level)
	var tr: Node = g.get("traffic")
	if tr != null:
		tr.car_pooled.connect(_on_car_pooled)
	set_physics_process(_level() >= MIN_LEVEL)


func _load() -> void:
	pinches.clear()
	var d = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not d is Dictionary:
		push_warning("police_roadblocks: %s not read" % DATA)
		return
	for p in d.pinches:
		pinches.append({"name": String(p.name), "pos": Vector2(p.pos[0], p.pos[1]),
			"dir": Vector2(p.dir[0], p.dir[1]), "radius": float(p.radius)})


## Everything out of the world now (menu, teleport, mission start), seen or not.
func clear() -> void:
	_remove()
	_try.clear()
	_try_i = 0
	_wait = FIRST_T
	_pp = Vector3.INF
	set_physics_process(_level() >= MIN_LEVEL)


## Is a block or strip standing (or still coming out)?
func active() -> bool:
	return not site.is_empty()


func _level() -> int:
	var w: Node = game.get("wanted") if game != null else null
	return int(w.level) if w != null else 0


func _on_level(level: int, old: int) -> void:
	if level >= MIN_LEVEL:
		if old < MIN_LEVEL:
			_wait = FIRST_T
		set_physics_process(true)
	elif active():
		_finish()
	else:
		_try.clear()          # places ahead of where he was then
		_try_i = 0
		set_physics_process(false)


func _player() -> Node3D:
	return game.car_entry.vehicle if _off_road() else game.get("car")


## In an aircraft or a boat: no block is put up for him, and one that stands is taken away.
func _off_road() -> bool:
	var ce = game.get("car_entry")
	return ce != null and ce.has_method("in_boat") and ce.in_boat()


func _on_foot() -> bool:
	var ce = game.get("car_entry")
	return ce != null and ce.has_method("driving") and (not ce.driving() or _off_road())


# ---------- every physics frame (level 3 up, or while something stands) ----------

func _physics_process(dt: float) -> void:
	if game == null or game.get("playing") == false:
		return
	var car := _player()
	if car == null or game.get("traffic") == null:
		return
	var pp := car.global_position
	if _pp != Vector3.INF and dt > 0.0:
		var mv := Vector2(pp.x - _pp.x, pp.z - _pp.z) / dt
		_pv = Vector2.ZERO if mv.length() > 80.0 else _pv.lerp(mv, 0.35)
	_pp = pp
	if not active():
		if _level() < MIN_LEVEL:
			set_physics_process(false)
			return
		if searching():
			var s := search_step()
			if not s.is_empty() and _allowed() and not _on_foot() and _try_level == _level():
				place(s)
			return
		_wait -= dt
		if _wait <= 0.0 and _allowed():
			_wait = LOOK_EVERY
			_look(car)
		return
	if not _todo.is_empty():
		_place_next()
	_step(dt, car)


## Switched off with the police (a mission that sets police.enabled = false), or by itself.
func _allowed() -> bool:
	var pol: Node = game.get("police")
	return enabled and (pol == null or bool(pol.enabled))


func _look(car: Node3D) -> void:
	if _on_foot() or not _known() or _pv.length() < 4.0:
		return
	var level := _level()
	var kind := "strip" if allow_strips and _rng.randf() < float(STRIP_SHARE[level]) else "block"
	search_begin(car.global_position, _pv.normalized(), _pv.length(), level, kind)


## The police know where he is, or did a moment ago.
func _known() -> bool:
	var w: Node = game.get("wanted")
	return w == null or float(w.unseen_t) < LOST_T


# ---------- choosing the place ----------

## A fair place on the road ahead for a "block" or a "strip", or {}. Changes nothing in the world.
## {kind, name, o: Vector2, d: Vector2 (his way), s: Vector2 (his left), y, grade, w, ow, gc, gl, gr (the gap: its
##  middle, left and right edge), rows: [x, ...], last, cars: [[x, lat, turn], ...], dist, sight, v}
func find_site(pos: Vector3, heading: Vector2, speed: float, level: int, kind: String) -> Dictionary:
	search_begin(pos, heading, speed, level, kind)
	while searching():
		var s := search_step()
		if not s.is_empty():
			return s
	return {}


## The same search spread out: list the places, then test one a call (one a frame in play).
func search_begin(pos: Vector3, heading: Vector2, speed: float, level: int, kind: String) -> void:
	_try.clear()
	_try_i = 0
	_try_full = 0
	_try_v = speed
	_try_level = level
	_try_kind = kind
	if not walk(Vector2(pos.x, pos.z), heading, LOOK_MAX):
		return
	var far := minf(_w_d[_w_d.size() - 1], LOOK_MAX)      # the last road walked may run on well past it
	# a second of driving on top, for the frames the search takes
	var d := maxf(NEAR_MIN, speed * NEAR_T) + speed
	var named := 0
	while d < far - ROW_GAP - 20.0:
		var at := _walk_at(d)
		var nm := _pinch_at(at, (_walk_at(d + 6.0) - at).normalized())
		if nm != "":
			_try.insert(named, {"at": d, "name": nm})
			named += 1
		else:
			_try.append({"at": d, "name": ""})
		d += 15.0
	# the named places first, then the others in any order
	for i in range(_try.size() - 1, named, -1):
		var j := _rng.randi_range(named, i)
		var tmp := _try[i]
		_try[i] = _try[j]
		_try[j] = tmp


func searching() -> bool:
	return _try_i < _try.size()


## Test the next place: the site if it will do, else {}.
func search_step() -> Dictionary:
	var c := _try[_try_i]
	_try_i += 1
	var s := _shape_at(float(c.at), _try_level, _try_kind)
	if s.is_empty():
		return {}
	s.name = c.name
	s.v = clampf(maxf(_try_v, float(Traffic.SPEED.get(s.hw, 13.5)) * 1.3), 12.0, 60.0)
	if float(c.at) < see_need(s.v) + 30.0:
		return {}
	s.sight = _sight_before(float(c.at), float(s.w), see_need(s.v) + 10.0)
	if float(s.sight) < see_need(s.v):
		return {}
	_try_full += 1
	if _try_full >= TRY_MAX:
		_try_i = _try.size()
	return s if is_hidden(s, _pv * 0.5) and _clear_of_traffic(s) and _gap_open(s) and _no_crest(s) else {}


## The straight a driver at v m/s needs before a block: SEE_T s to take it in, then braking to a stand.
static func see_need(v: float) -> float:
	return v * SEE_T + v * v / (2.0 * SEE_BRAKE) + 10.0


func _pinch_at(p: Vector2, dir: Vector2) -> String:
	for q in pinches:
		if p.distance_to(q.pos) < float(q.radius) and (q.dir == Vector2.ZERO or dir.dot(q.dir) > 0.7):
			return q.name
	return ""


## The likely road ahead of p, as points with their distances, nav classes and junctions. False if he is not on a
## road, or is on the wrong side of a dual carriageway.
func walk(p: Vector2, f: Vector2, reach: float) -> bool:
	_w_p.clear()
	_w_d.clear()
	_w_c.clear()
	_w_j.clear()
	var nav: Nav = game.get("nav")
	if nav == null or not nav.ready:
		return false
	var sn := nav.snap(p, f)
	if sn.is_empty() or p.distance_to(sn.point) > 25.0:
		return false
	var e: int = sn.e
	var k: int = sn.k
	var fwd := (nav.pts[k + 1] - nav.pts[k]).dot(f) >= 0.0
	if (nav.e_dir[e] == 1 and not fwd) or (nav.e_dir[e] == -1 and fwd):
		return false
	_walk_add(sn.point, nav.e_cls[e])
	var first := k + 1 if fwd else k
	var used := {}
	while true:
		used[e] = true
		var a := nav.e_p0[e]
		var b := a + nav.e_pn[e] - 1
		var i := first
		while i >= a and i <= b:
			_walk_add(nav.pts[i], nav.e_cls[e])
			i += 1 if fwd else -1
		if _w_d[_w_d.size() - 1] > reach:
			break
		var node := nav.e_b[e] if fwd else nav.e_a[e]
		var list: PackedInt32Array = nav.adj[node]
		if list.size() > 2:
			_w_j.append(_w_d[_w_d.size() - 1])
		var n := _w_p.size()
		if n < 2:
			break
		var din := (_w_p[n - 1] - _w_p[n - 2]).normalized()
		var best := -1
		var bs := -0.3
		var bf := true
		for o in list:
			if used.has(o) or nav.e_pn[o] < 2:
				continue
			var of := nav.e_a[o] == node
			if (nav.e_dir[o] == 1 and not of) or (nav.e_dir[o] == -1 and of):
				continue
			var o0 := nav.e_p0[o]
			var o1 := o0 + nav.e_pn[o] - 1
			var dout := (nav.pts[o0 + 1] - nav.pts[o0]) if of else (nav.pts[o1 - 1] - nav.pts[o1])
			var turn := din.dot(dout.normalized())
			if turn < -0.3:
				continue
			var sc := turn + (0.6 if nav.e_cls[o] == nav.e_cls[e] else 0.0) + (0.3 if nav.e_name[o] == nav.e_name[e] else 0.0)
			if sc > bs:
				bs = sc
				best = o
				bf = of
		if best < 0:
			break
		e = best
		fwd = bf
		first = nav.e_p0[e] if fwd else nav.e_p0[e] + nav.e_pn[e] - 1
	return _w_p.size() >= 2


func _walk_add(p: Vector2, cls: int) -> void:
	var n := _w_p.size()
	var step := 0.0 if n == 0 else _w_p[n - 1].distance_to(p)
	if n > 0 and step < 0.05:
		return
	_w_p.append(p)
	_w_d.append(0.0 if n == 0 else _w_d[n - 1] + step)
	_w_c.append(cls)


func _walk_at(d: float) -> Vector2:
	var i := clampi(_w_d.bsearch(d, true), 1, _w_p.size() - 1)
	var l := _w_d[i] - _w_d[i - 1]
	return _w_p[i - 1].lerp(_w_p[i], clampf((d - _w_d[i - 1]) / maxf(l, 0.001), 0.0, 1.0))


func _walk_class(d: float) -> int:
	return _w_c[clampi(_w_d.bsearch(d, true), 1, _w_c.size() - 1)]


## The block or strip as it would stand d metres on, or {} if the road does not suit.
func _shape_at(d: float, level: int, kind: String) -> Dictionary:
	if _walk_class(d) >= NO_CLASS_FROM:
		return {}
	var double := kind == "block" and level >= 5
	var last := ROW_GAP if double else 0.0
	if d - 22.0 < 0.0 or d + last + 18.0 > _w_d[_w_d.size() - 1]:
		return {}
	for j in _w_j:
		if j > d - 20.0 and j < d + last + 14.0:
			return {}
	var a := _walk_at(d - 20.0)
	var b := _walk_at(d + last + 16.0)
	if a.distance_to(b) < 1.0:
		return {}
	var dir := (b - a).normalized()
	var x := d - 14.0
	while x < d + last + 14.0:
		if absf((_walk_at(x) - a).cross(dir)) > OFF_LINE:
			return {}
		x += 6.0
	var tr: Traffic = game.traffic
	var seg := tr.seg_near(_walk_at(d), dir, 6.0)
	var road := _road_ok(seg, dir)
	if road.is_empty():
		return {}
	var w: float = road[3]
	var ow: int = road[4]
	var lay := layout(w, ow, int(road[5]), GAP_5 if double else GAP_3)
	if lay.is_empty():
		return {}
	var o := (seg.a as Vector2).lerp(seg.b, float(seg.frac))
	if last > 0.0:
		var s2 := tr.seg_near(o + dir * last, dir, 6.0)
		var r2 := _road_ok(s2, dir)
		if r2.is_empty() or absf(float(r2[3]) - w) > 0.5 or int(r2[4]) != ow:
			return {}
		if absf(((s2.a as Vector2).lerp(s2.b, float(s2.frac)) - o).cross(dir)) > OFF_LINE:
			return {}
	var y := lerpf(seg.ha, seg.hb, float(seg.frac)) + TrafficCar.ROAD_LIFT
	var y2 := tr.ground_at(o + dir * 24.0, y)
	var list: Array = []
	if kind == "strip":
		list.append([7.0, w * 0.5 - CAR_W * 0.5, 0.0])        # at the kerb, past the strip
	else:
		for row in (2 if double else 1):
			for k in lay.cars.size():
				var turn: float = lay.cars[k][1]
				list.append([row * ROW_GAP, lay.cars[k][0], turn if (k + row) % 2 == 0 else -turn])
	return {"kind": kind, "name": "", "o": o, "d": dir, "s": Vector2(dir.y, -dir.x), "y": y, "grade": (y2 - y) / 24.0,
		"w": w, "ow": ow, "hw": String(road[2]), "gc": lay.gc, "gl": lay.gl, "gr": lay.gr, "last": last,
		"double": double, "level": level, "cars": list, "dist": d, "sight": 0.0, "v": 0.0, "state": "up"}


## The road under a site, or [] when it is no place for one (a roundabout, inside the tunnel, too narrow or wide,
## the other carriageway).
func _road_ok(seg: Dictionary, dir: Vector2) -> Array:
	if seg.is_empty():
		return []
	var road: Array = seg.road
	if Traffic.is_rb(road) or String(road[0]).contains("Tunnel") or float(road[3]) < W_MIN or float(road[3]) > W_MAX:
		return []
	if ((seg.b as Vector2) - (seg.a as Vector2)).normalized().dot(dir) < 0.97:
		return []
	return road


## Which part of a road w metres wide the cars cover and where the gap is: {gc, gl, gr, cars: [[lat, turn], ...]}, or
## {} if it does not work. The gap is centred on the lane traffic.gd uses: the oncoming one, or the right-hand
## one of a one-way road. `turn` is each car's angle to the road (radians) that makes it cover just its share.
static func layout(w: float, ow: int, lanes: int, gap: float) -> Dictionary:
	if ow != 0 and lanes < 2:
		return {}
	var gc := -w * 0.25 if ow == 0 else w * 0.5 - (lanes - 0.5) * w / lanes
	gc = maxf(gc, -w * 0.5 + gap * 0.5 + 0.1)
	var gl := gc + gap * 0.5
	var room := w * 0.5 - gl
	if room < CAR_W + 0.1:
		return {}
	var n := ceili(room / (CAR_EXT + 0.1))
	var ext := minf(CAR_EXT, (room - 0.1 * (n - 1)) / n)
	if ext < CAR_W + 0.05:
		return {}
	var r := sqrt(CAR_L * CAR_L + CAR_W * CAR_W)
	var turn := asin(minf(ext / r, 1.0)) - atan2(CAR_W, CAR_L)
	var out: Array = []
	for k in n:
		out.append([gl + ext * 0.5 + k * (ext + 0.1), maxf(turn, 0.0)])
	return {"gc": gc, "gl": gl, "gr": gc - gap * 0.5, "cars": out}


## How far back along the road the place at d can be seen from: the sight line stays over the road and its verges.
func _sight_before(d: float, w: float, enough := 300.0) -> float:
	var q := _walk_at(d)
	var back := 20.0
	while back <= enough + 10.0 and d - back > 0.0:
		var p := _walk_at(d - back)
		var line := (q - p).normalized()
		var x := d - back + 10.0
		while x < d:
			if absf((_walk_at(x) - p).cross(line)) > w * 0.5 + 2.0:
				return back - 10.0
			x += 10.0
		back += 10.0
	return back - 10.0


## The road on the way up to it never hides the block: from every point of the stretch he needs, a driver's eyes
## (1.2 m up) see its roofs (1.4 m) over the road between.
func _no_crest(s: Dictionary) -> bool:
	var tr: Traffic = game.traffic
	var top := float(s.y) + 1.4
	var h := float(s.y)
	var steepest := -INF
	var back := 15.0
	while back <= see_need(s.v):
		h = tr.ground_at(_walk_at(float(s.dist) - back), h)
		if (h + 1.2 - top) / back < steepest:
			return false
		steepest = maxf(steepest, (h - top) / back)
		back += 15.0
	return true


static func world(s: Dictionary, x: float, lat: float, up := 0.0) -> Vector3:
	var p: Vector2 = s.o + s.d * x + s.s * lat
	return Vector3(p.x, float(s.y) + float(s.grade) * x + up, p.y)


## Can nobody see any of site s from the camera, nor from `lead` metres on (Vector2)?
func is_hidden(s: Dictionary, lead := Vector2.ZERO) -> bool:
	var h: float = float(s.w) * 0.5 + 1.0
	for x in [-14.0, float(s.last) + 9.0]:
		for lat in [-h, 0.0, h]:
			var p := world(s, x, lat, 1.9)
			if not _hidden(p, Vector3.ZERO):
				return false
			if lead != Vector2.ZERO and not _hidden(p, Vector3(lead.x, 0.0, lead.y)):
				return false
	for c in s.cars:              # and the cars between those corners
		if not _hidden(world(s, c[0], c[1], 1.6), Vector3.ZERO):
			return false
	return true


func _hidden(p: Vector3, lead: Vector3) -> bool:
	var cam: Camera3D = game.get("cam")
	if cam == null or not cam.is_inside_tree():
		return false
	var from := cam.global_position + lead
	var dist := from.distance_to(p)
	if dist > VIEW_FAR:
		return true
	if dist > 60.0 and not cam.is_position_in_frustum(p):
		return true
	var car := _player()
	_q.from = from
	_q.to = p
	if car is CollisionObject3D:
		_q.exclude = [(car as CollisionObject3D).get_rid()]
	var space := cam.get_world_3d().direct_space_state
	return space != null and not space.intersect_ray(_q).is_empty()


## No vehicle or person where it would stand, and nobody moving who could not stop short of it.
func _clear_of_traffic(s: Dictionary) -> bool:
	var tr: Traffic = game.traffic
	var last: float = s.last
	var half: float = float(s.w) * 0.5
	for c in tr.cars:
		var r := Vector2(c.position.x, c.position.z) - (s.o as Vector2)
		var x := r.dot(s.d)
		if absf(r.dot(s.s)) > half + 4.0 or absf(x) > 220.0 or absf(c.position.y - float(s.y) - float(s.grade) * x) > 5.0:
			continue
		if x > -HOLD_NEAR - 4.0 and x < last + 14.0:
			return false
		var way := c.f2.dot(s.d)
		var stop := c.half_len + c.speed * c.speed / (2.0 * 4.0) + 2.0
		if way > 0.5 and x < 0.0 and x + stop > -HOLD_NEAR:
			return false
		if way < -0.5 and int(s.ow) == 0 and x > 0.0 and x - stop < last + HOLD_FAR:
			return false
	for i in mini(tr._pn, tr._ppl.size()):
		var q := tr._ppl[i]
		var r := Vector2(q.x, q.z) - (s.o as Vector2)
		if r.dot(s.d) > -16.0 and r.dot(s.d) < last + 12.0 and absf(r.dot(s.s)) < half + 2.5 and absf(q.y - float(s.y)) < 5.0:
			return false
	return true


## No wall, parked car or bollard in the way through.
func _gap_open(s: Dictionary) -> bool:
	var car := _player()
	if car == null or not car.is_inside_tree():
		return false
	var len: float = float(s.last) + 30.0
	(_sq.shape as BoxShape3D).size = Vector3(2.1, 0.9, len)
	var f := Vector3(s.d.x, float(s.grade), s.d.y).normalized()
	_sq.transform = Transform3D(Basis.looking_at(-f, Vector3.UP), world(s, float(s.last) * 0.5, s.gc, 1.0))
	return car.get_world_3d().direct_space_state.intersect_shape(_sq, 1).is_empty()


# ---------- putting it there ----------

## Put a site from find_site() into the world (cones and strip now, then a car or an officer each frame).
func place(s: Dictionary) -> void:
	_remove()
	_try.clear()          # the rest of this search is not wanted: one at a time, then the peace
	_try_i = 0
	site = s
	placed += 1
	_t = 0.0
	_tick = 0.0
	_warned = false
	_passed = false
	_lit = false
	_exit.global_position = world(s, float(s.last) + 260.0, float(s.w) * 0.2)
	for c in s.cars:
		_todo.append(["car", c])
	var beside := 0
	for c in s.cars:
		if beside < MAX_OFFICERS and beside < (1 if s.kind == "strip" else 3):
			# behind the car he drives up to, towards the kerb side
			var lat: float = float(s.w) * 0.5 + 0.7 if s.kind == "strip" else maxf(float(c[1]), float(s.gl) + 1.6)
			_todo.append(["officer", [0.0 if s.kind == "strip" else float(c[0]) + 3.6, lat]])
			beside += 1
	_set_cones(s)
	_strip_s = "in"
	_strip_t = 0.0
	_wheel_x.fill(NAN)
	set_physics_process(true)
	block_placed.emit(s.kind, world(s, 0.0, 0.0))


func _place_next() -> void:
	var item: Array = _todo.pop_front()
	if item[0] == "officer":
		_officer_on(item[1][0], item[1][1])
		return
	var tr: Traffic = game.traffic
	var pol: Node = game.get("police")
	var at := world(site, item[1][0], item[1][1])
	var f := (site.d as Vector2) * cos(item[1][2]) + (site.s as Vector2) * sin(item[1][2])
	var c: TrafficCar = tr.spawn_special("police", at, f, Color(0.93, 0.93, 0.91))
	c.start_free(at, f)
	var n := Vector3(-site.d.x * float(site.grade), 1.0, -site.d.y * float(site.grade)).normalized()
	var f3 := Vector3(f.x, 0.0, f.y).slide(n).normalized()
	c.global_transform = Transform3D(Basis.looking_at(-f3, n), at)
	c.set_meta("police", true)
	cars.append(c)
	_bars.append(pol._take_bar(c) if pol != null and pol.has_method("_take_bar") else null)
	_lamps(cars.size() - 1, _lit)


func _lamps(i: int, on: bool) -> void:
	var pol: Node = game.get("police")
	if _bars[i] != null and is_instance_valid(_bars[i]) and pol != null:
		pol._lights({"bar": _bars[i]}, on)


## A car left the world without being asked (traffic.clear(), the player took it, a wreck cleared away).
func _on_car_pooled(c: Node) -> void:
	var i := cars.find(c)
	if i >= 0:
		_drop_bar(i)
		cars.remove_at(i)
		_bars.remove_at(i)


func _drop_bar(i: int) -> void:
	var pol: Node = game.get("police")
	if _bars[i] != null and is_instance_valid(_bars[i]) and pol != null:
		pol._give_bar(_bars[i])
	_bars[i] = null
	if is_instance_valid(cars[i]) and cars[i].has_meta("block_off"):
		cars[i].remove_meta("block_off")


func _release_car(i: int) -> void:
	var c := cars[i]
	_drop_bar(i)
	cars.remove_at(i)
	_bars.remove_at(i)
	if is_instance_valid(c):
		game.traffic.release(c)


func _remove() -> void:
	_todo.clear()
	while not cars.is_empty():
		_release_car(cars.size() - 1)
	for o in _officers:
		o.on = false
		(o.node as Node3D).visible = false
	_cone_n = 0
	_cones_fly = 0
	if _cones != null:
		_cones.visible = false
	if _strip != null:
		_strip.visible = false
	_strip_s = "in"
	if not site.is_empty():
		site = {}
		_wait = float(GAP_T[clampi(_level(), MIN_LEVEL, 5)])
		block_gone.emit()


# ---------- while it stands ----------

func _step(dt: float, car: Node3D) -> void:
	_t += dt
	var r := Vector2(_pp.x, _pp.z) - (site.o as Vector2)
	_px = r.dot(site.d)
	_plat = r.dot(site.s)
	var near := absf(_px) < 60.0 and absf(_plat) < 20.0 and not _off_road()
	if near:
		_step_cones_hit(car)
		_step_officers(dt)
	if _cones_fly > 0:
		_step_cones_fly(dt)
	if site.kind == "strip" and not _off_road():
		_step_strip(dt, car)
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = 0.25
	var dist := r.length()
	if not _lit and site.state == "up" and dist < LAMPS_AT:
		_lit = true
		for i in cars.size():
			_lamps(i, true)
	var way := _pv.dot(site.d)
	if site.state == "up":
		if not _warned and _px < 0.0 and way > 2.0 and absf(_plat) < 60.0 and -_px < way * WARN_T + 60.0:
			_warned = true
			block_warning.emit(site.kind, -_px, world(site, 0.0, 0.0, 1.0))
		if _px > float(site.last) + 15.0 and _px < float(site.last) + 60.0 and absf(_plat) < 15.0 and not _passed:
			_passed = true
			block_passed.emit(site.kind)
		if site.state == "up":
			_sweep()
			_no_pit(way)
		if _passed or _off_road() or _t > AGE_MAX or not _allowed() or dist > LOOK_MAX + 60.0 or (dist > 90.0 and not _known()):
			_finish()
	if site.state != "up":
		_leave(dist)


## An oncoming car x metres along, inside the closed stretch, is through the gap and past the place where the player
## moves over for it (MOVE_OVER m before) by the time he gets there.
func _can_leave(x: float) -> bool:
	return (x + MOVE_OVER) / WAVE_V < (-_px - MOVE_OVER) / maxf(_pv.dot(site.d), 1.0)


## Traffic puts new cars down anywhere: one inside the closed stretch goes back to the pool if nobody can see it, or if
## it would still be in the way out when he comes (it has only just appeared there).
func _sweep() -> void:
	var tr: Traffic = game.traffic
	for i in range(tr.cars.size() - 1, -1, -1):
		var c := tr.cars[i]
		if c.special or c.mode != "road":
			continue
		var r := Vector2(c.position.x, c.position.z) - (site.o as Vector2)
		var x := r.dot(site.d)
		if x < -HOLD_NEAR or x > float(site.last) + HOLD_FAR or absf(r.dot(site.s)) > float(site.w) * 0.5 \
				or absf(c.position.y - float(site.y) - float(site.grade) * x) > 4.0:
			continue
		if int(site.ow) == 0 and c.f2.dot(site.d) < -0.5 and x > -3.0 \
				and (not _can_leave(x) and _px < x or _hidden(c.global_position + Vector3.UP * 1.5, Vector3.ZERO)):
			tr.release(c)


## No spin-out into a block: police.gd's own pause between two is kept running while he comes up to it.
func _no_pit(way: float) -> void:
	var pol: Node = game.get("police")
	if pol != null and way > 2.0 and absf(_plat) < 60.0 and -_px < way * PIT_FREE_T + 60.0 and _px < float(site.last) + 15.0:
		pol.set("_pit_gap_t", maxf(float(pol.get("_pit_gap_t")), 1.0))


## It is over: lights off, and away as soon as nobody is looking.
func _finish() -> void:
	if site.is_empty() or site.state != "up":
		return
	site.state = "done"
	_t = 0.0
	_todo.clear()
	if _strip_s == "out":
		_strip_s = "back"
		_strip_t = STRIP_OUT
	for i in cars.size():
		_lamps(i, false)


func _leave(dist: float) -> void:
	if dist > 25.0 and is_hidden(site) and _cars_hidden():
		_remove()
		return
	if site.state == "done" and _t > DONE_WAIT:
		site.state = "off"
		_t = 0.0
	if site.state != "off":
		return
	# somebody is still looking: the cars drive off one after the other, the officers in them
	for i in cars.size():
		var c := cars[i]
		if c.mode == "stop" and _t > i * 1.5 and not c.has_meta("block_off"):
			c.set_meta("block_off", true)
			c.chase_top = 11.0
			c.avoid_mask = Layers.WORLD | Layers.CARS
			c.keep_off = _player()             # never into him
			c.keep_gap = c.half_len + 3.4
			c.set_chase(_exit)
	if _t > 1.0:
		for o in _officers:
			o.on = false
			(o.node as Node3D).visible = false
	for i in range(cars.size() - 1, -1, -1):
		var c := cars[i]
		if c.has_meta("block_off") and (c.global_position.distance_to(_exit.global_position) < 12.0 or _hidden(c.global_position + Vector3.UP * 1.5, Vector3.ZERO)):
			_release_car(i)
	if cars.is_empty() and dist > 80.0:
		_remove()


func _cars_hidden() -> bool:
	for c in cars:
		if not _hidden(c.global_position + Vector3.UP * 1.6, Vector3.ZERO):
			return false
	return true


# ---------- traffic ----------

## The most a traffic car may do because of the block (INF: nothing to do with it). traffic.gd asks in
## _target_speed(); see docs/INTEGRATE_2_2.md.
func hold_speed(c: TrafficCar) -> float:
	if site.is_empty() or site.state == "off" and cars.is_empty():
		return INF
	var r := Vector2(c.position.x, c.position.z) - (site.o as Vector2)
	var x := r.dot(site.d)
	var last: float = site.last
	if x < -130.0 or x > last + 170.0:
		return INF
	var lat := r.dot(site.s)
	if absf(lat) > float(site.w) * 0.5 + 3.0 or absf(c.position.y - float(site.y) - float(site.grade) * x) > 4.0:
		return INF
	var way := c.f2.dot(site.d)
	var room := 0.0
	if way > 0.5:
		if x + c.half_len > last + 3.0:
			return INF
		if int(site.ow) != 0 and absf(lat - float(site.gc)) + c.half_w < (float(site.gl) - float(site.gr)) * 0.5 + 0.05:
			return WAVE_V if x > -50.0 else INF
		room = -HOLD_NEAR - x - c.half_len
	elif way < -0.5 and int(site.ow) == 0:
		if x - c.half_len < -3.0:
			return INF
		room = x - c.half_len - last - HOLD_FAR
		if room < -2.0 and _can_leave(x):
			return WAVE_V              # put down inside it: out through the gap before he gets there
	else:
		return INF
	return minf(sqrt(2.0 * 4.0 * maxf(room - 0.5, 0.0)), maxf(room, 0.0) * 1.5)


# ---------- the spike strip ----------

func _step_strip(dt: float, car: Node3D) -> void:
	var v := _pv.dot(site.d)
	var nose := -_px - 2.4
	if _strip_s == "in":
		if site.state == "up" and _px < 0.0 and v > 3.0 and absf(_plat) < float(site.w) and nose < v * STRIP_THROW \
				and nose > v * (STRIP_REACT + STRIP_OUT) and _todo.is_empty() and not cars.is_empty():
			_strip_s = "out"
			_strip_t = 0.0
			for o in _officers:
				if o.on and o.fig != null and o.fig.has_method("play"):
					o.fig.play("punch")
			strip_thrown.emit(world(site, 0.0, float(site.gl) + 1.0))
		return
	if _strip_s == "out":
		if _strip_t < STRIP_OUT:
			_strip_t = minf(_strip_t + dt, STRIP_OUT)
			_draw_strip()
			return
		_check_wheels(car)
		if _px > 8.0:
			_strip_s = "back"
	elif _strip_t > 0.0:
		_strip_t = maxf(_strip_t - dt, 0.0)
		_draw_strip()


## The strip lies right across all but the gap, ready to burst a tyre.
func strip_down() -> bool:
	return _strip_s == "out" and _strip_t >= STRIP_OUT


func _check_wheels(car: Node3D) -> void:
	var list = car.get("wheels")
	if list == null or absf(_px) > 12.0 or absf(_pp.y - float(site.y)) > 3.0:
		_wheel_x.fill(NAN)
		return
	var tyres = car.get("tyres")
	for i in mini(list.size(), 4):
		var p := (list[i] as Node3D).global_position
		var r := Vector2(p.x, p.z) - (site.o as Vector2)
		var x := r.dot(site.d)
		var lat := r.dot(site.s)
		var was := _wheel_x[i]
		_wheel_x[i] = x
		if is_nan(was) or (was > 0.0) == (x > 0.0) or lat < float(site.gl) or lat > float(site.w) * 0.5 + 0.2:
			continue
		if tyres == null or tyres.burst(i, p):
			strip_hit.emit(i)


func _draw_strip() -> void:
	if _strip == null:
		_strip = _make_strip()
	var reach := (float(site.w) * 0.5 - float(site.gl)) * _strip_t / STRIP_OUT
	var n := mini(ceili(reach / LINK), MAX_LINKS)
	var b := Basis.looking_at(-Vector3(site.d.x, float(site.grade), site.d.y).normalized(), Vector3.UP)
	for i in n:
		_strip.multimesh.set_instance_transform(i, Transform3D(b, world(site, 0.0, float(site.w) * 0.5 - (i + 0.5) * LINK, _strip_up)))
	_strip.multimesh.visible_instance_count = n
	_strip.visible = n > 0


func _make_strip() -> MultiMeshInstance3D:
	var box := BoxMesh.new()
	box.size = Vector3(LINK * 0.94, 0.05, 0.42)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.emission_enabled = true          # reads at night too
	m.emission = Color(0.35, 0.22, 0.0)
	box.material = m
	var link: Mesh = box
	var model := _model("res://assets/models/pol_spike_link.glb")
	if model != null:
		model.surface_set_material(0, m)      # its plate takes the yellow and black, the spikes stay steel
		link = model
		_strip_up = 0.005                  # the model stands on its origin
	var mi := _multi(link, MAX_LINKS)
	for i in MAX_LINKS:
		mi.multimesh.set_instance_color(i, Color(1.0, 0.75, 0.05) if i % 2 == 0 else Color(0.05, 0.05, 0.05))
	return mi


## The mesh of a police model's "Body" node (docs/POLICE_MODELS.md), or null while it has not been imported.
func _model(path: String) -> ArrayMesh:
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var top := scene.instantiate()
	var body := (top if top.name == &"Body" else top.find_child("Body", true, false)) as MeshInstance3D
	var out: ArrayMesh = (body.mesh as ArrayMesh).duplicate() if body != null and body.mesh is ArrayMesh else null
	top.free()
	return out


func _multi(mesh: Mesh, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = n
	mm.visible_instance_count = 0
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-30000, -500, -30000), Vector3(60000, 1000, 60000))   # far from the origin
	add_child(mi)
	return mi


# ---------- cones ----------

func _set_cones(s: Dictionary) -> void:
	if _cones == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.7
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var model := _model("res://assets/models/pol_cone.glb")
		_cones = _multi(model if model != null else _cone_mesh(m), MAX_CONES)
		for i in MAX_CONES:
			_cones.multimesh.set_instance_color(i, Color.WHITE)
		_cone_p.resize(MAX_CONES)
		_cone_v.resize(MAX_CONES)
		_cone_s.resize(MAX_CONES)
	_cone_n = 0
	_cones_fly = 0
	var left: float = float(s.w) * 0.5 - 0.3
	for k in 5:                          # the taper up to the first car (or the strip), clear of the gap
		var u := k / 4.0
		_cone_add(s, lerpf(-14.0, -4.5, u), lerpf(left, float(s.gl) + 0.35, u))
	if s.kind == "block" and not s.double and int(s.ow) == 0:
		for k in 3:                      # across the gap: the breakable way through
			_cone_add(s, -3.4, lerpf(float(s.gr) + 0.4, float(s.gl) - 0.4, k / 2.0))
	if float(s.gr) + float(s.w) * 0.5 > 0.9 and s.kind == "block":
		_cone_add(s, 0.0, float(s.gr) - 0.45)
		if s.double:
			_cone_add(s, s.last, float(s.gr) - 0.45)
	_cones.multimesh.visible_instance_count = _cone_n
	_cones.visible = true


func _cone_add(s: Dictionary, x: float, lat: float) -> void:
	_cone_p[_cone_n] = world(s, x, lat)
	_cone_v[_cone_n] = Vector3.ZERO
	_cone_s[_cone_n] = 0
	_cones.multimesh.set_instance_transform(_cone_n, Transform3D(Basis(), _cone_p[_cone_n]))
	_cone_n += 1


func _step_cones_hit(car: Node3D) -> void:
	var speed := _pv.length()
	if speed < 0.5:
		return
	var f3 := car.global_transform.basis.z
	var f := Vector2(f3.x, f3.z).normalized()
	for i in _cone_n:
		if _cone_s[i] != 0:
			continue
		var r := Vector2(_cone_p[i].x - _pp.x, _cone_p[i].z - _pp.z)
		if absf(r.dot(f)) > 2.5 or absf(r.cross(f)) > 1.1:
			continue
		_cone_s[i] = 1
		_cones_fly += 1
		var out := r.normalized() * 1.5
		_cone_v[i] = Vector3(_pv.x * 0.8 + out.x, minf(1.5 + speed * 0.15, 5.0), _pv.y * 0.8 + out.y)
		cone_hit.emit(_cone_p[i], speed)


func _step_cones_fly(dt: float) -> void:
	for i in _cone_n:
		if _cone_s[i] != 1:
			continue
		_cone_v[i] += Vector3.DOWN * 9.8 * dt
		var p := _cone_p[i] + _cone_v[i] * dt
		var x := (Vector2(p.x, p.z) - (site.o as Vector2)).dot(site.d)
		var floor_y := float(site.y) + float(site.grade) * x + 0.16
		var way := Vector3(_cone_v[i].x, 0.0, _cone_v[i].z)
		var axis := Vector3.UP.cross(way).normalized() if way.length() > 0.1 else Vector3.RIGHT
		var roll := (p - world(site, 0.0, 0.0)).length() * 2.5
		if p.y < floor_y and _cone_v[i].y < 0.0:
			p.y = floor_y
			_cone_v[i] = Vector3(_cone_v[i].x * 0.5, -_cone_v[i].y * 0.25, _cone_v[i].z * 0.5)
			if way.length() < 1.0:
				_cone_s[i] = 2
				_cones_fly -= 1
				roll = PI * 0.5
		_cone_p[i] = p
		_cones.multimesh.set_instance_transform(i, Transform3D(Basis(axis, roll), p))


## A traffic cone turned on a lathe: [radius, height, colour] rings.
func _cone_mesh(m: Material) -> Mesh:
	var orange := Color(0.95, 0.25, 0.03)
	var white := Color(0.92, 0.92, 0.9)
	var rings := [[0.2, 0.0, orange], [0.2, 0.04, orange], [0.14, 0.05, orange], [0.105, 0.22, orange], [0.105, 0.22, white],
		[0.075, 0.38, white], [0.075, 0.38, orange], [0.03, 0.6, orange], [0.0, 0.6, orange]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in rings.size() - 1:
		for j in 10:
			var a0 := TAU * j / 10.0
			var a1 := TAU * (j + 1) / 10.0
			var lo: Array = rings[k]
			var hi: Array = rings[k + 1]
			var q := [Vector3(sin(a0) * lo[0], lo[1], cos(a0) * lo[0]), Vector3(sin(a1) * lo[0], lo[1], cos(a1) * lo[0]),
				Vector3(sin(a1) * hi[0], hi[1], cos(a1) * hi[0]), Vector3(sin(a0) * hi[0], hi[1], cos(a0) * hi[0])]
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_color(lo[2] if idx < 2 else hi[2])
				st.set_normal(Vector3(q[idx].x, 0.06, q[idx].z).normalized())
				st.add_vertex(q[idx])
	st.set_material(m)
	return st.commit()


# ---------- officers ----------

func _officer_on(x: float, lat: float) -> void:
	var o := {}
	for k in _officers:
		if not k.on:
			o = k
			break
	if o.is_empty():
		if _officers.size() >= MAX_OFFICERS:
			return
		var n := Node3D.new()
		n.name = "BlockOfficer"
		var fig: Node3D = null
		if _figure != null:
			fig = _figure.new()
			fig.configure({"cast": "police", "top": "#1a2230", "legs": "#141922", "shoes": "#0b0b0c", "hair": "#2a2018", "height": 1.8})
			n.add_child(fig)
		add_child(n)
		o = {"node": n, "fig": fig, "on": false, "x": 0.0, "lat": 0.0}
		_officers.append(o)
	o.on = true
	o.x = x
	o.lat = lat
	var node: Node3D = o.node
	node.visible = true
	node.global_position = world(site, x, lat)
	node.rotation.y = atan2(site.d.x, site.d.y)      # figures look along -Z: back down the road at him
	if o.fig != null:
		o.fig.set_motion(0.0, true, 0.0)


## An officer with the player's car coming at him steps away towards the kerb, never into the gap.
func _step_officers(dt: float) -> void:
	for o in _officers:
		if not o.on:
			continue
		var ahead: float = (float(o.x) - _px) * signf(_pv.dot(site.d))
		var go := ahead > -3.0 and ahead < 6.0 + _pv.length() * 0.8 and absf(float(o.lat) - _plat) < 2.2 and _pv.length() > 1.0
		if go:
			o.lat = float(o.lat) + 4.0 * dt
			(o.node as Node3D).global_position = world(site, o.x, o.lat)
		if o.fig != null:
			o.fig.set_motion(4.0 if go else 0.0, true, 0.0)