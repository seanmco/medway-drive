extends Node
## Time trials (plan 2.1): four runs on real Medway roads that each reward a different mod. The routes are in
## data/time_trials.json, written by tools/make_time_trials.gd from the road network (data/nav.json), so every
## gate sits on a mapped carriageway and the line obeys the one-way streets:
##   Blue Bell Hill climb (A229, power), the M2 Medway bridge sprint (top speed, nitrous), a Medway Tunnel run
##   (A289, the exhaust under the river), a Chatham one-way loop (The Brook, New Road, Best Street: handling).
## How it plays: stop in the marked start box facing along the road and hold still; a 3-2-1 countdown runs
## (move and it is a false start); then the clock runs through each gate in order to the finish. Gates are
## lines across the road, crossed the right way; the time is taken to a fraction of a physics tick. Best times
## are kept per trial and per car (CarModel style); the best run in each car is recorded (the car's transform
## ten times a second) and replayed as a see-through ghost car on the next attempt.
##
## ======================================== INTEGRATION (main.gd) ========================================
## Exact lines are in docs/INTEGRATE_2_1.md ("Chain: tuning, HUD and street events"). In short:
##   const TimeTrials = preload("res://scripts/time_trials.gd")     var time_trials: Node = null
##   in _setup_story(), after the garage:
##       time_trials = TimeTrials.new(); time_trials.name = "TimeTrials"; add_child(time_trials); time_trials.setup(self)
##   on every teleport / back to the menu:  time_trials.cancel()
##   save: SaveGame "trials" key <-> time_trials.to_save() / from_save(d)      (ghosts: its own file, ghost_path)
##   map: time_trials.get_map_markers() -> [{"pos": Vector2, "label", "color", "goal": false}, ...]
## Reads (all optional): game.car (global_transform, linear_velocity, style, mods), game.car_entry.driving(),
##   game.nearest_road() (deck height on bridges and in the tunnel), game.missions.active (no trials mid-job),
##   game.hud (its own layer hides with it), game.playing.
## No input actions. Headless test: godot --headless --path . --script res://tools/time_trials_test.gd
## Cost: idle, a distance check to four start points twice a second. In a run: one line-crossing test a physics
##   tick, a label ten times a second, one ghost transform a frame. Start boards exist only within 350 m.
## =========================================================================================================

const ShowCar = preload("res://scripts/show_car.gd")

signal trial_armed(id: String)
signal trial_started(id: String)
signal gate_passed(id: String, index: int, time: float)
signal trial_finished(id: String, time: float, new_best: bool, medal: String)
signal trial_abandoned(id: String, reason: String)

const DATA := "res://data/time_trials.json"
const MAP_COLOUR := Color(1.0, 0.75, 0.2)
const START_R := 5.0            # m: the start box
const START_FACING := 0.5       # cosine: how squarely the car must face along the road
const STILL := 0.6              # m/s
const HOLD := 1.5               # s still in the box before the countdown
const COUNT := 3.0              # s of countdown
const JUMP := 2.0               # m moved during the countdown: a false start
const REARM := 20.0             # m to leave the box by before it offers the trial again
const OFF_ROUTE := 150.0        # m from the line: the run is over
const SLOW_MULT := 2.5          # times the bronze time: out of time
const RESULT_S := 7.0
const NEAR_BOARD := 350.0       # start boards exist within this of the player
const FAR_BOARD := 450.0
const NEAR_ACTIVE := 60.0       # the start-box check runs within this of a start
const GHOST_DT := 0.1           # s between recorded ghost transforms
const GHOST_FLOATS := 7         # x, y, z and a quaternion per sample
const GHOST_MAX := 9000         # samples (15 minutes)

## Where the ghosts are kept (their own file: they are bulky and are not part of the game save). The headless
## test points this somewhere else.
static var ghost_path := "user://trial_ghosts.json"

var game: Node = null
var enabled := true
var trials: Array = []            # as loaded, plus "line2" (PackedVector2Array) and "gate_list" (see _prepare)
var best := {}                    # trial id -> style -> {"t": float, "splits": Array of float}
var ghosts := {}                  # trial id -> style -> {"t": float, "rec": PackedFloat32Array}
var state := "idle"               # idle, countdown, running, done
var current := {}                 # the trial being run ({} when idle)
var style := ""                   # the car it is being run in
var run_t := 0.0
var count_t := 0.0
var next_gate := 0
var splits := PackedFloat32Array()
var last_time := -1.0             # the last finished run
var last_medal := ""
var last_delta := 0.0             # against the best at the last gate passed (negative: ahead)
var message := ""                 # what the HUD line says (tests read it)

var _prev := Vector3.INF
var _best_sp: Array = []          # gate times of the run being chased (best_splits() when the run began)
var _has_delta := false           # last_delta was worked out at the last gate
var _hold := 0.0
var _armed := true
var _last := Vector3.INF         # where the car was at the last tick
var _off_at := Vector3.INF       # where it was when the boxes were last disarmed
var _count_pos := Vector3.ZERO
var _done_t := 0.0
var _line_i := 0
var _route_t := 0.0
var _idle_t := 0.0
var _near_t := 0.0
var _any_near := false
var _rec := PackedFloat32Array()
var _rec_t := 0.0
var _ghost_rec := PackedFloat32Array()
var _ghost: Node3D = null
var _boards := {}                 # trial id -> Node3D
var _gate_nodes: Array = []
var _mats := {}                   # Color -> StandardMaterial3D
var _ghost_mat: StandardMaterial3D = null
var _layer: CanvasLayer = null
var _title: Label = null
var _clock: Label = null
var _big: Label = null
var _hud_t := 0.0


func setup(g: Node) -> void:
	game = g
	load_data()
	load_ghosts()
	_build_hud()


# ---------- data ----------

func load_data(path := DATA) -> bool:
	trials.clear()
	if not FileAccess.file_exists(path):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary) or not ((d as Dictionary).get("trials") is Array):
		return false
	for t in d.trials:
		if t is Dictionary and _prepare(t):
			trials.append(t)
	return not trials.is_empty()


## Typed copies of what the run needs each tick: gates as [pos, dir, half width], the line as points.
static func _prepare(t: Dictionary) -> bool:
	if not (t.get("gates") is Array) or (t.gates as Array).is_empty() or not (t.get("start") is Dictionary):
		return false
	var list: Array = []
	for g in t.gates:
		list.append(gate_of(g))
	t["gate_list"] = list
	var line := PackedVector2Array()
	var raw: Array = t.get("line", [])
	for i in range(0, raw.size() - 1, 2):
		line.append(Vector2(float(raw[i]), float(raw[i + 1])))
	t["line2"] = line
	t["start_gate"] = gate_of(t.start)
	return true


## A gate from its Dictionary: [centre (x, z), unit direction of travel, half width in metres].
static func gate_of(g: Dictionary) -> Array:
	return [Vector2(float(g.x), float(g.z)), Vector2(float(g.dx), float(g.dz)).normalized(), float(g.get("w", 10.0))]


func trial(id: String) -> Dictionary:
	for t in trials:
		if str(t.id) == id:
			return t
	return {}


func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for t in trials:
		out.append(str(t.id))
	return out


## Line across the road at gate g, crossed from a to b (ground positions, x and z): how far along a -> b the
## crossing is (0..1), or -1 when the move does not cross it the right way within the gate's width.
static func gate_cross(a: Vector2, b: Vector2, g: Array) -> float:
	var c: Vector2 = g[0]
	var d: Vector2 = g[1]
	var da := (a - c).dot(d)
	var db := (b - c).dot(d)
	if da > 0.0 or db <= 0.0:
		return -1.0            # behind it both times, past it both times, or going the wrong way
	var f := -da / (db - da)
	var hit := a.lerp(b, f)
	var side := absf((hit - c).dot(Vector2(-d.y, d.x)))
	return f if side <= float(g[2]) else -1.0


static func medal_for(t: Dictionary, secs: float) -> String:
	var m: Dictionary = t.get("medals", {})
	for k in ["gold", "silver", "bronze"]:
		if m.has(k) and secs <= float(m[k]):
			return k
	return ""


static func clock_text(secs: float) -> String:
	if secs < 0.0:
		return "-"
	var whole := int(secs)
	return "%d:%05.2f" % [whole / 60, secs - float((whole / 60) * 60)]


# ---------- best times (the game save) ----------

## Best time for a trial in a car, or -1. The ghost file is written the moment a best is set and the game save
## only when the player saves, so a recorded ghost that is quicker than the saved time (or has none) counts.
func best_time(id: String, car_style: String) -> float:
	var e = (best.get(id, {}) as Dictionary).get(car_style)
	var t := float(e.t) if e is Dictionary else -1.0
	var g = (ghosts.get(id, {}) as Dictionary).get(car_style)
	if g is Dictionary and float(g.t) > 0.0 and (t < 0.0 or float(g.t) < t):
		t = float(g.t)
	return t


## The gate times of that best run ([] when they were not kept), so the clock's "+0.42" is against the run
## best_time() names: the saved one, or the ghost's when that is the quicker.
func best_splits(id: String, car_style: String) -> Array:
	var e = (best.get(id, {}) as Dictionary).get(car_style)
	var g = (ghosts.get(id, {}) as Dictionary).get(car_style)
	var te := float(e.t) if e is Dictionary else -1.0
	var tg := float(g.t) if g is Dictionary else -1.0
	if tg > 0.0 and (te < 0.0 or tg < te):
		return g.get("splits", [])
	return e.get("splits", []) if e is Dictionary else []


## The quickest time in any car: [seconds, style] or [-1, ""].
func best_overall(id: String) -> Array:
	var out: Array = [-1.0, ""]
	var styles := {}
	for s in (best.get(id, {}) as Dictionary):
		styles[s] = true
	for s in (ghosts.get(id, {}) as Dictionary):
		styles[s] = true
	for s in styles:
		var t := best_time(id, str(s))
		if t > 0.0 and (float(out[0]) < 0.0 or t < float(out[0])):
			out = [t, str(s)]
	return out


## For savegame.gd ("trials" key): {trial id: {style: {"t": seconds, "splits": [seconds, ...]}}}.
## A best that so far lives only with its ghost (set, then the game shut without saving) goes in as well.
func to_save() -> Dictionary:
	var out := best.duplicate(true)
	for id in ghosts:
		for s in ghosts[id]:
			var t := best_time(str(id), str(s))
			var e = (out.get(id, {}) as Dictionary).get(s)
			if t > 0.0 and (not (e is Dictionary) or t < float(e.t)):
				if not out.has(id):
					out[id] = {}
				out[id][s] = {"t": t, "splits": best_splits(str(id), str(s)).duplicate()}
	return out


func from_save(d) -> void:
	best = {}
	if not (d is Dictionary):
		return
	for id in d:
		if not (d[id] is Dictionary):
			continue
		var per := {}
		for s in d[id]:
			var e = d[id][s]
			if e is Dictionary and (e.get("t") is float or e.get("t") is int) and float(e.t) > 0.0:
				var sp: Array = []
				if e.get("splits") is Array:
					for x in e.splits:
						if x is float or x is int:
							sp.append(float(x))
				per[str(s)] = {"t": float(e.t), "splits": sp}
		if not per.is_empty():
			best[str(id)] = per


# ---------- ghosts ----------

## Where the recorded car was `t` seconds into its run (samples every GHOST_DT; held at the ends).
static func ghost_pose(rec: PackedFloat32Array, t: float) -> Transform3D:
	var n := rec.size() / GHOST_FLOATS
	if n == 0:
		return Transform3D.IDENTITY
	var f := clampf(t / GHOST_DT, 0.0, float(n - 1))
	var i := mini(int(f), n - 1)
	var j := mini(i + 1, n - 1)
	var a := _sample(rec, i)
	if i == j:
		return a
	var b := _sample(rec, j)
	var k := f - float(i)
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), k)), a.origin.lerp(b.origin, k))


static func _sample(rec: PackedFloat32Array, i: int) -> Transform3D:
	var o := i * GHOST_FLOATS
	var q := Quaternion(rec[o + 3], rec[o + 4], rec[o + 5], rec[o + 6])
	if q.length_squared() < 0.0001:
		q = Quaternion.IDENTITY
	return Transform3D(Basis(q.normalized()), Vector3(rec[o], rec[o + 1], rec[o + 2]))


static func ghost_add(rec: PackedFloat32Array, xf: Transform3D) -> void:
	var q := xf.basis.orthonormalized().get_rotation_quaternion()
	rec.append(xf.origin.x)
	rec.append(xf.origin.y)
	rec.append(xf.origin.z)
	rec.append(q.x)
	rec.append(q.y)
	rec.append(q.z)
	rec.append(q.w)


## The ghost to chase for a trial in a car: that car's best run, else the quickest in any car; {} if none.
func ghost_for(id: String, car_style: String) -> Dictionary:
	var per: Dictionary = ghosts.get(id, {})
	if per.has(car_style):
		var g: Dictionary = per[car_style]
		return {"t": g.t, "rec": g.rec, "style": car_style}
	var pick := {}
	for s in per:
		if pick.is_empty() or float(per[s].t) < float(pick.t):
			pick = {"t": per[s].t, "rec": per[s].rec, "style": str(s)}
	return pick


## Positions in centimetres and the quaternion in ten-thousandths, as whole numbers (small in JSON).
func save_ghosts() -> bool:
	var out := {}
	for id in ghosts:
		var per := {}
		for s in ghosts[id]:
			var rec: PackedFloat32Array = ghosts[id][s].rec
			var d: Array = []
			d.resize(rec.size())
			for i in rec.size():
				d[i] = roundi(rec[i] * (100.0 if i % GHOST_FLOATS < 3 else 10000.0))
			per[s] = {"t": ghosts[id][s].t, "dt": GHOST_DT, "d": d, "splits": ghosts[id][s].get("splits", [])}
		out[id] = per
	var f := FileAccess.open(ghost_path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"version": 1, "ghosts": out}))
	f.close()
	var dir := DirAccess.open(ghost_path.get_base_dir())
	if dir == null:
		return false
	if dir.file_exists(ghost_path.get_file()):
		dir.remove(ghost_path.get_file())
	return dir.rename(ghost_path.get_file() + ".tmp", ghost_path.get_file()) == OK


func load_ghosts() -> void:
	ghosts = {}
	if not FileAccess.file_exists(ghost_path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(ghost_path))
	if not (d is Dictionary) or not ((d as Dictionary).get("ghosts") is Dictionary):
		return
	for id in d.ghosts:
		if not (d.ghosts[id] is Dictionary):
			continue
		var per := {}
		for s in d.ghosts[id]:
			var e = d.ghosts[id][s]
			if not (e is Dictionary) or not (e.get("d") is Array) or absf(float(e.get("dt", 0.0)) - GHOST_DT) > 0.0001:
				continue
			var raw: Array = e.d
			if raw.size() < GHOST_FLOATS or raw.size() % GHOST_FLOATS != 0:
				continue
			var rec := PackedFloat32Array()
			rec.resize(raw.size())
			for i in raw.size():
				rec[i] = float(raw[i]) / (100.0 if i % GHOST_FLOATS < 3 else 10000.0)
			var sp: Array = []
			if e.get("splits") is Array:
				for x in e.splits:
					if x is float or x is int:
						sp.append(float(x))
			per[str(s)] = {"t": float(e.get("t", 0.0)), "rec": rec, "splits": sp}
		if not per.is_empty():
			ghosts[str(id)] = per


# ---------- the run ----------

## Is a mission on, a menu up over the car (the lock-up, the tuning bay) or a meet sprint running? No trial
## starts then.
func busy() -> bool:
	if game == null:
		return false
	for menu in ["tuning", "garage"]:
		var mn = game.get(menu)
		if mn is Node and is_instance_valid(mn) and mn.get("is_open") == true:
			return true
	var nm = game.get("night_meet")
	if nm is Node and is_instance_valid(nm) and nm.has_method("racing") and nm.racing():
		return true
	return _job_on()


## A mission or side job is on.
func _job_on() -> bool:
	var ms = game.get("missions") if game != null else null
	if ms == null:
		return false
	var a = ms.get("active")
	return a is Dictionary and not (a as Dictionary).is_empty()


func running() -> bool:
	return state == "running" or state == "countdown"


## Start the countdown for a trial with the car where it stands (the start box does this; tests call it).
func begin(id: String, car_style: String, at := Vector3.INF) -> bool:
	var t := trial(id)
	if t.is_empty() or state == "countdown" or state == "running":
		return false
	current = t
	style = car_style
	state = "countdown"
	count_t = COUNT
	run_t = 0.0
	next_gate = 0
	splits = PackedFloat32Array()
	last_delta = 0.0
	_count_pos = at
	_prev = at
	_line_i = 0
	_route_t = 0.0
	_rec = PackedFloat32Array()
	_rec_t = 0.0
	_best_sp = best_splits(id, car_style)
	_has_delta = false
	var g := ghost_for(id, car_style)
	_ghost_rec = g.rec if not g.is_empty() else PackedFloat32Array()
	_make_ghost(str(g.get("style", "")))
	_show_gates()
	message = str(t.name)
	trial_armed.emit(id)
	return true


## Stop whatever is going on (a teleport, the menu, a job starting).
func cancel(reason := "") -> void:
	if state == "countdown" or state == "running":
		var id := str(current.get("id", ""))
		_end()
		if reason != "":
			_say(reason, 3.0)
		trial_abandoned.emit(id, reason)
	else:
		_end()


func _end() -> void:
	state = "idle"
	current = {}
	_hold = 0.0
	_armed = false
	_off_at = _last
	_prev = Vector3.INF
	_free_ghost()
	_hide_gates()
	if _clock != null:
		_clock.text = ""
		_title.text = ""
		_big.text = ""


## One physics tick: xf is the car's transform, speed in m/s, driving false when nobody is at the wheel.
func step(xf: Transform3D, speed: float, dt: float, driving := true) -> void:
	var pos := xf.origin
	_last = pos
	match state:
		"idle":
			_idle_t -= dt
			if _idle_t <= 0.0:
				_idle_step(xf, speed, 0.1 - _idle_t, driving)
				_idle_t = 0.1
		"countdown":
			if not driving:
				cancel("Trial called off")
			elif _count_pos.is_finite() and pos.distance_to(_count_pos) > JUMP:
				cancel("False start")
			else:
				if not _count_pos.is_finite():
					_count_pos = pos
				count_t -= dt
				if count_t <= 0.0001:
					state = "running"
					run_t = maxf(-count_t, 0.0)   # the part of this tick after the lights went out
					_prev = pos
					ghost_add(_rec, xf)
					trial_started.emit(str(current.id))
		"running":
			_run_step(xf, dt, driving)
		"done":
			_done_t -= dt
			if _done_t <= 0.0:
				_end()
	_prev = pos if state == "running" or state == "countdown" else _prev


func _idle_step(xf: Transform3D, speed: float, dt: float, driving: bool) -> void:
	if not driving or busy():
		_hold = 0.0
		return
	var p := Vector2(xf.origin.x, xf.origin.z)
	var f3 := xf.basis.z
	var facing := Vector2(f3.x, f3.z).normalized()
	var found := {}
	var nearest := INF
	for t in trials:
		var sg: Array = t.start_gate
		var d := p.distance_to(sg[0])
		nearest = minf(nearest, d)
		if d <= START_R and facing.dot(sg[1]) >= START_FACING:
			found = t
	# away from every box, or put down in this one from somewhere else (a jump on the map, a saved game: both cancel() first)
	if nearest > REARM or not _off_at.is_finite() or xf.origin.distance_to(_off_at) > REARM:
		_armed = true
	if found.is_empty() or not _armed or speed > STILL:
		if _hold > 0.0 and not found.is_empty() and _armed:
			_say("%s: hold still to start" % found.name, 1.0)
		_hold = 0.0
		return
	_hold += dt
	var car_style := _car_style()
	var bt := best_time(str(found.id), car_style)
	_say("%s    best %s    gold %s\nHold still to start" % [found.name, clock_text(bt), clock_text(float(found.medals.gold))], 0.5)
	if _hold >= HOLD:
		_hold = 0.0
		begin(str(found.id), car_style, xf.origin)


func _run_step(xf: Transform3D, dt: float, driving: bool) -> void:
	var pos := xf.origin
	var gates: Array = current.gate_list
	var a := Vector2(_prev.x, _prev.z)
	var b := Vector2(pos.x, pos.z)
	var f := gate_cross(a, b, gates[next_gate]) if _prev.is_finite() else -1.0
	if f >= 0.0:
		var at := run_t + dt * f
		splits.append(at)
		gate_passed.emit(str(current.id), next_gate, at)
		_has_delta = _best_sp.size() > next_gate
		if _has_delta:
			last_delta = at - float(_best_sp[next_gate])
		next_gate += 1
		if next_gate >= gates.size():
			run_t = at
			ghost_add(_rec, xf)
			_finish()
			return
		_show_gates()
	run_t += dt
	_rec_t += dt
	if _rec_t >= GHOST_DT and _rec.size() < GHOST_MAX * GHOST_FLOATS:
		_rec_t -= GHOST_DT
		ghost_add(_rec, xf)
	if not driving:
		cancel("Trial abandoned")
		return
	if run_t > float(current.medals.bronze) * SLOW_MULT:
		cancel("Out of time")
		return
	_route_t -= dt
	if _route_t <= 0.0:
		_route_t = 0.5
		if _off_route(b) > OFF_ROUTE:
			cancel("Left the route")
			return
		if _job_on():
			cancel("Trial called off")      # a job has started meanwhile (a call, a marker driven through)
			return
		# the gates were stood up from a gate back, perhaps before their road had loaded: set them on the
		# road again now the car is nearer and its own height is a better guide (bridge decks, the tunnel)
		_show_gates()


## Distance from p to the trial's line, looking only near where the car has got to (the line doubles back in
## the Chatham loop).
func _off_route(p: Vector2) -> float:
	var line: PackedVector2Array = current.line2
	if line.size() < 2:
		return 0.0
	var lo := maxi(_line_i - 4, 0)
	var hi := mini(_line_i + 25, line.size() - 1)
	var bd := INF
	var bi := _line_i
	for i in range(lo, hi):
		var d := p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]))
		if d < bd:
			bd = d
			bi = i
	_line_i = bi
	return sqrt(bd)


func _finish() -> void:
	var id := str(current.id)
	var t := run_t
	var old := best_time(id, style)
	var new_best := old < 0.0 or t < old
	last_time = t
	last_medal = medal_for(current, t)
	if new_best:
		if not best.has(id):
			best[id] = {}
		var sp: Array = []
		for x in splits:
			sp.append(x)
		best[id][style] = {"t": t, "splits": sp}
		if not ghosts.has(id):
			ghosts[id] = {}
		ghosts[id][style] = {"t": t, "rec": _rec, "splits": sp}
		save_ghosts()
	var line := "%s    %s" % [current.name, clock_text(t)]
	if last_medal != "":
		line += "    " + last_medal.capitalize()
	if new_best:
		line += "\nNew best" + ("" if old < 0.0 else " (was %s)" % clock_text(old))
	else:
		line += "\nBest %s  (+%.2f)" % [clock_text(old), t - old]
	state = "done"
	_done_t = RESULT_S
	_free_ghost()
	_hide_gates()
	_say(line, RESULT_S)
	if _clock != null:
		_clock.text = ""
		_title.text = ""
	trial_finished.emit(id, t, new_best, last_medal)


# ---------- the game around it ----------

func _car() -> Node3D:
	if game == null:
		return null
	var c = game.get("car")
	return c if c is Node3D and is_instance_valid(c) else null


func _car_style() -> String:
	var c := _car()
	return str(c.get("style")) if c != null and c.get("style") != null else "civic"


func _driving() -> bool:
	var ce = game.get("car_entry") if game != null else null
	if ce != null and ce.has_method("driving"):
		return ce.driving() and not (ce.has_method("in_boat") and ce.in_boat())
	return true


func _physics_process(dt: float) -> void:
	if game == null or not enabled or game.get("playing") == false:
		return
	if game.get("streaming_hold") == true:
		return          # (the car is held still while the road ahead loads: the clock waits with it)
	if state == "idle" and (not _any_near or game.get("waiting_spawn") == true):
		return          # (put down in a start box, the countdown would run behind the loading screen)
	var c := _car()
	if c == null:
		return
	var speed := (c as RigidBody3D).linear_velocity.length() if c is RigidBody3D else 0.0
	step(c.global_transform, speed, dt, _driving())


func _process(dt: float) -> void:
	if game == null:
		return
	if _layer != null:
		var h = game.get("hud")
		_layer.visible = not (h is CanvasItem) or (h as CanvasItem).visible
	for id in _boards:
		(_boards[id] as Node3D).visible = not running()      # its name hung behind the countdown figures
	_near_t -= dt
	if _near_t <= 0.0:
		_near_t = 0.5
		_near_check()
	_say_t -= dt
	if _say_t <= 0.0 and _big != null and _big.text != "" and state != "countdown":
		_big.text = ""
	if state == "countdown" and _big != null:
		var n := ceili(count_t)
		_big.text = str(n) if n > 0 else "GO"
		_title.text = str(current.name)
	elif state == "running":
		_hud_t -= dt
		if _hud_t <= 0.0 and _clock != null:
			_hud_t = 0.1
			_title.text = "%s    gate %d / %d" % [current.name, next_gate, (current.gate_list as Array).size()]
			var tail := ""
			if _has_delta:
				tail = "    %+.2f" % last_delta
			_clock.text = clock_text(run_t) + tail
			if run_t < 1.0:
				_big.text = "GO"
			elif _big.text == "GO":
				_big.text = ""
		if _ghost != null and _ghost_rec.size() >= GHOST_FLOATS:
			_ghost.global_transform = ghost_pose(_ghost_rec, run_t)
			_ghost.visible = true


func _near_check() -> void:
	var c := _car()
	if c == null or game.get("playing") == false or not enabled:
		_any_near = false
		return
	var p := Vector2(c.global_position.x, c.global_position.z)
	_any_near = false
	for t in trials:
		var sg: Array = t.start_gate
		var d := p.distance_to(sg[0])
		if d < NEAR_ACTIVE:
			_any_near = true
		var id := str(t.id)
		if d < NEAR_ACTIVE and _boards.has(id):
			# close by, the car's own height finds the right road (the board was stood up from 350 m off)
			(_boards[id] as Node3D).position.y = _ground(sg[0], c.global_position.y)
		elif d < NEAR_BOARD and not _boards.has(id):
			_boards[id] = _make_board(t, c.global_position.y)
		elif d > FAR_BOARD and _boards.has(id):
			(_boards[id] as Node).queue_free()
			_boards.erase(id)
	if not _any_near:
		_armed = true      # well away from every start box: coming back to one by any means (a jump on the map) offers it


## Markers for the map: one per trial at its start.
func get_map_markers() -> Array:
	var out: Array = []
	for t in trials:
		out.append({"pos": (t.start_gate as Array)[0], "label": str(t.name), "color": MAP_COLOUR, "goal": false})
	return out


## The trial's line for the big map (a point every 20 m).
func route_points(id: String) -> PackedVector2Array:
	var t := trial(id)
	return t.line2 if not t.is_empty() else PackedVector2Array()


## Road height at p: the loaded road's own height near `hint_y` (bridge decks, the tunnel), else the ground.
func _ground(p: Vector2, hint_y: float) -> float:
	if game != null and game.has_method("nearest_road"):
		var n: Dictionary = game.nearest_road(p, 1, true, hint_y)
		if not n.is_empty() and float(n.d) < 9.0:
			return float(n.h)
	return Terrain.ground(p.x, p.y)


# ---------- what you see ----------

## Where the 3-D bits go: under the game's world node, or under this node in a test.
func _world() -> Node:
	return game if game is Node3D else self

var _say_t := 0.0

func _say(text: String, secs: float) -> void:
	message = text
	_say_t = secs
	if _big != null and state != "countdown":
		_big.text = text


func _build_hud() -> void:
	if _layer != null:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 5
	_layer.name = "TimeTrialHud"
	add_child(_layer)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER_TOP)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.offset_top = 132
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_layer.add_child(vb)
	_title = _label(20, Color(1.0, 0.85, 0.4))
	_clock = _label(40, Color.WHITE)
	_big = _label(30, Color.WHITE)
	for l in [_title, _clock, _big]:
		vb.add_child(l)


func _label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


## A start board beside the box: the trial's name over a painted box on the road.
func _make_board(t: Dictionary, hint_y: float) -> Node3D:
	var sg: Array = t.start_gate
	var p: Vector2 = sg[0]
	var d: Vector2 = sg[1]
	var root := Node3D.new()
	root.name = "TrialStart_" + str(t.id)
	var y := _ground(p, hint_y)
	root.position = Vector3(p.x, y, p.y)
	root.rotation.y = atan2(d.x, d.y)
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.0, 0.02, 5.4)
	box.mesh = bm
	box.material_override = _glow_mat(Color(MAP_COLOUR, 0.4))
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box.position.y = 0.06
	root.add_child(box)
	var lab := Label3D.new()
	lab.text = str(t.name).to_upper() + "\nTIME TRIAL"
	lab.font_size = 96
	lab.pixel_size = 0.008
	lab.modulate = MAP_COLOUR
	lab.outline_size = 14
	lab.outline_modulate = Color(0.08, 0.08, 0.08)
	lab.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lab.position = Vector3(0.0, 4.2, 0.0)
	lab.visibility_range_begin = 24.0        # close to, the box's own words are on the screen and this would lie behind them
	root.add_child(lab)
	_world().add_child(root)
	return root


## One material per colour, kept for the life of the node (boards and gates come and go).
func _glow_mat(col: Color) -> StandardMaterial3D:
	if _mats.has(col):
		return _mats[col]
	var m := StandardMaterial3D.new()
	_mats[col] = m
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## The next gate (bright) and the one after (dim): two posts and a bar, moved from gate to gate.
func _show_gates() -> void:
	if current.is_empty():
		return
	var gates: Array = current.gate_list
	var c := _car()
	var hint := c.global_position.y if c != null else 0.0
	for k in 2:
		var gi := next_gate + k
		if _gate_nodes.size() <= k:
			_gate_nodes.append(_make_gate_node(k == 0))
		var n: Node3D = _gate_nodes[k]
		if gi >= gates.size():
			n.visible = false
			continue
		var g: Array = gates[gi]
		var p: Vector2 = g[0]
		var d: Vector2 = g[1]
		n.position = Vector3(p.x, _ground(p, hint), p.y)
		n.rotation.y = atan2(d.x, d.y)
		n.visible = true
		var last := gi == gates.size() - 1
		(n.get_node("Text") as Label3D).text = "FINISH" if last else str(gi + 1)


func _hide_gates() -> void:
	for n in _gate_nodes:
		(n as Node3D).visible = false


func _make_gate_node(bright: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "TrialGate"
	var mat := _glow_mat(Color(MAP_COLOUR, 0.85 if bright else 0.3))
	for sx in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.18, 5.0, 0.18)
		post.mesh = pm
		post.material_override = mat
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		post.position = Vector3(float(sx) * 5.5, 2.5, 0.0)
		root.add_child(post)
	var bar := MeshInstance3D.new()
	var barm := BoxMesh.new()
	barm.size = Vector3(11.2, 0.3, 0.12)
	bar.mesh = barm
	bar.material_override = mat
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.position = Vector3(0.0, 5.0, 0.0)
	root.add_child(bar)
	var lab := Label3D.new()
	lab.name = "Text"
	lab.font_size = 96
	lab.pixel_size = 0.01
	lab.modulate = Color(MAP_COLOUR, 1.0 if bright else 0.45)
	lab.outline_size = 12
	lab.outline_modulate = Color(0.08, 0.08, 0.08)
	lab.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lab.position = Vector3(0.0, 5.9, 0.0)
	root.add_child(lab)
	_world().add_child(root)
	return root


func _make_ghost(car_style: String) -> void:
	_free_ghost()
	if _ghost_rec.size() < GHOST_FLOATS or not CarModel.STYLES.has(car_style):
		return
	var made: Dictionary = ShowCar.make(car_style, Color(-1, 0, 0), 0.0, 0.0, false)
	_ghost = made.root
	_ghost.name = "TrialGhost"
	if _ghost_mat == null:
		_ghost_mat = ShowCar.ghost_material()
	ShowCar.ghostify(_ghost, _ghost_mat)
	_ghost.visible = false
	_world().add_child(_ghost)
	_ghost.global_transform = ghost_pose(_ghost_rec, 0.0)


func _free_ghost() -> void:
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
