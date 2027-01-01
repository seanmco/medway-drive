extends RefCounted
## The rules of the kart circuit (2.8.0): who is where, laps, times, checkpoints, lights, false starts, the finish. Numbers in,
## numbers out: no nodes, no input, no clock of its own, so tools/kart_rules_test.gd can run a race without a single kart.
##
##   var r := Race.new(); r.setup(track); r.add("Player", true); ...
##   r.practice()  or  r.grid_up(laps)            then every physics tick: r.step(dt, [positions], [velocities])
## A lap counts when the start line is crossed the right way with every checkpoint passed in order before it. Checkpoints are
## lines right across the track and MARGIN past its edges; whoever leaves the track and comes back further on has missed one,
## gets no further in the order until he goes back to it (reset_point() says where), and gains no place by it.

const Track = preload("res://scripts/karts/kart_track.gd")

signal lamps(red: int, green: bool)
signal started
signal false_start(k: int)
signal lap_done(k: int, lap: int, secs: float, best: bool)       ## best: the quickest of this kart since setup()
signal missed(k: int)              ## came to a checkpoint that is not the next one
signal finished(k: int, place: int, secs: float)
signal over                         ## all home, or time is up

const MARGIN := 2.5            # m past the edge that a checkpoint still sees
const JUMP := 0.6              # m of movement on the grid that is a false start
const PENALTY := 5.0           # s for it
const RED_EVERY := 1.0         # s from one red lamp to the next
const HOLD := Vector2(0.8, 2.4)      # s from the fifth red lamp to green: drawn anew each time
const WRONG_V := 1.5           # m/s against the direction
const WRONG_T := 0.8           # s of it before it is called wrong way
const TIME_AFTER := 60.0       # s after the winner that the rest have
const LEAP := 12.0             # m along the line in one tick: not driven, put there

var track: Track = null
var state := "idle"            # idle, practice, lights, race, over
var laps := 5
var clock := 0.0               # s since green, or since practice began
var karts: Array[Dictionary] = []
var order: Array[int] = []     # kart numbers, first to last
var rng := RandomNumberGenerator.new()
var red := 0
var _light_t := 0.0
var _green_at := 0.0
var _won_at := -1.0


func setup(t: Track) -> void:
	track = t
	laps = t.laps


func add(who: String, player := false) -> int:
	karts.append({"name": who, "player": player})
	_clear(karts[-1])
	order.append(karts.size() - 1)
	return karts.size() - 1


func _clear(k: Dictionary) -> void:
	k.merge({"where": {}, "hint": -1, "s": 0.0, "lap": 0, "next": 0, "lap_t0": 0.0, "last": -1.0, "best": -1.0, "times": [], "done": false,
		"total": -1.0, "place": 0, "penalty": 0.0, "jumped": false, "wrong": false, "wrong_t": 0.0, "lost": false, "from": Vector3.INF, "along": 0.0}, true)


func practice() -> void:
	state = "practice"
	clock = 0.0
	for k in karts: _clear(k)
	_lamps(0, true)


## Everyone is on his place: the lights begin.
func grid_up(n_laps := 0) -> void:
	if n_laps > 0: laps = n_laps
	state = "lights"
	clock = 0.0
	_light_t = 0.0
	_green_at = 5.0 * RED_EVERY + rng.randf_range(HOLD.x, HOLD.y)
	_won_at = -1.0
	for k in karts: _clear(k)
	_lamps(0, false)


func stop() -> void:
	state = "idle"
	_lamps(0, false)


func _lamps(r: int, g: bool) -> void:
	red = r
	lamps.emit(r, g)


func step(dt: float, at: Array, vel: Array) -> void:
	if state == "idle": return
	if state == "lights":
		_light_t += dt
		var r := mini(5, int(_light_t / RED_EVERY))
		if _light_t >= _green_at:
			state = "race"
			clock = _light_t - _green_at
			for k in karts:
				# rolled over the line before green: that was his crossing
				if track.ahead(0.0, k.s) > 0.0 and k.hint >= 0:
					k.lap = 1
					k.next = 1
			_lamps(0, true)
			started.emit()
		elif r != red: _lamps(r, false)
	elif state != "over":
		clock += dt
	for i in karts.size(): _track_one(i, at[i], vel[i], dt)
	if state != "over": _places()      # (the result stands: who was not home by then stays where he was)
	if state == "race":
		if _won_at < 0.0 and karts.any(func(k: Dictionary) -> bool: return k.done): _won_at = clock
		if karts.all(func(k: Dictionary) -> bool: return k.done) or (_won_at >= 0.0 and clock > _won_at + TIME_AFTER):
			state = "over"
			_places()
			over.emit()


func _track_one(i: int, p: Vector3, v: Vector3, dt: float) -> void:
	var k := karts[i]
	var had: bool = k.hint >= 0
	var w := track.find(p, k.hint)
	k.where = w
	k.hint = w.i
	var was: float = k.s
	k.s = w.s
	k.along = v.dot(track.dir[w.i])
	if state == "lights":
		if not (k.from as Vector3).is_finite(): k.from = p
		elif not k.jumped and p.distance_to(k.from) > JUMP:
			k.jumped = true
			k.penalty += PENALTY
			false_start.emit(i)
	k.wrong_t = k.wrong_t + dt if k.along < -WRONG_V and absf(w.off) < track.half[w.i] + 6.0 else 0.0
	k.wrong = k.wrong_t > WRONG_T
	if not had or k.done or state == "lights": return
	var ds := track.ahead(was, w.s)
	if ds <= 0.0 or ds > LEAP: return
	for g in track.gates.size():
		var to := track.ahead(was, track.gates[g])
		if to <= 0.0 or to > ds or absf(w.off) > track.half[w.i] + MARGIN or absf(w.high) > 4.0: continue
		if g != k.next:
			# one he has passed already is no news; one further on means that he has cut (in a race also the start line itself:
			# who never crossed it would drive round uncounted)
			if posmod(g - int(k.next), track.gates.size()) < track.gates.size() / 2 and (k.lap > 0 or state == "race"):
				var news: bool = not k.lost
				k.lost = true
				if news: missed.emit(i)
			continue
		k.lost = false
		k.next = (g + 1) % track.gates.size()
		if g == 0: _line(i, clock - dt * (1.0 - to / ds))


## Kart i has crossed the start line at the time t with everything passed.
func _line(i: int, t: float) -> void:
	var k := karts[i]
	if k.lap == 0:
		k.lap = 1
		k.lap_t0 = t if state == "practice" else 0.0      # (a race is timed from the green light)
		return
	if state != "practice" and state != "race": return
	var secs: float = t - k.lap_t0
	k.lap_t0 = t
	k.last = secs
	k.times.append(secs)
	var best: bool = k.best < 0.0 or secs < k.best
	if best: k.best = secs
	lap_done.emit(i, k.lap, secs, best)
	if state == "race" and (k.lap >= laps or _won_at >= 0.0 or karts.any(func(o: Dictionary) -> bool: return o.done)):
		# the flag is out: everyone stops at his next crossing, on whatever lap he is
		k.done = true
		k.total = t + k.penalty
		_places()
		k.place = order.find(i) + 1
		finished.emit(i, k.place, k.total)
		return
	k.lap += 1


## How far kart i has got, in metres from the first crossing of the line. What was cut does not count.
func progress(i: int) -> float:
	var k := karts[i]
	var n := track.gates.size()
	if k.lap == 0: return track.ahead(0.0, k.s) if track.ahead(0.0, k.s) < 0.0 else 0.0
	var last := posmod(int(k.next) - 1, n)
	var a := track.gates[last]
	var room: float = (track.gates[k.next] if k.next != 0 else track.length) - a
	var into := track.ahead(a, k.s)
	if k.lost or into > room + 1.0: into = 0.0      # beyond a checkpoint he has not passed: what he cut does not count
	return (int(k.lap) - 1) * track.length + a + clampf(into, 0.0, room)


func _places() -> void:
	var key := []
	for i in karts.size():
		var k := karts[i]
		# home: by laps, then time; still out: behind everyone home on as many laps
		key.append([(k.times as Array).size() if k.done else -1, k.total, progress(i) - k.penalty * 0.001])
	order.sort_custom(func(a: int, b: int) -> bool:
		var x: Array = key[a]
		var y: Array = key[b]
		if (x[0] >= 0) != (y[0] >= 0): return x[0] >= 0
		if x[0] >= 0: return x[0] > y[0] if x[0] != y[0] else x[1] < y[1]
		return x[2] > y[2])
	for q in order.size():
		if karts[order[q]].done: karts[order[q]].place = q + 1      # (a penalty: others who come home later may be before him)


func place_of(i: int) -> int:
	return order.find(i) + 1


## Seconds of the lap kart i is on.
func lap_time(i: int) -> float:
	var k := karts[i]
	return clock - k.lap_t0 if k.lap > 0 and not k.done and (state == "practice" or state == "race") else 0.0


## Where to put kart i back: on the track where it left it; if it has missed a checkpoint, just before that one. [s, off]
func reset_point(i: int) -> Array:
	var k := karts[i]
	if k.lap == 0 and k.lost: return [track.ring(-3.0), 0.0]
	if k.lap == 0 and state != "practice": return [track.ring(track.ahead(0.0, k.s)) if track.ahead(0.0, k.s) < 0.0 else track.ring(-3.0), 0.0]
	var n := track.gates.size()
	var last := posmod(int(k.next) - 1, n)
	var into := track.ahead(track.gates[last], k.s)
	var room := track.ring(track.gates[k.next] - track.gates[last])
	if k.lost or into < 0.0 or into > room + 1.0:
		return [track.ring(track.gates[last] + 2.0), 0.0]
	return [k.s, 0.0]


## Kart i has been put somewhere: do not take the jump for driving.
func moved(i: int) -> void:
	karts[i].hint = -1
	karts[i].wrong_t = 0.0
	karts[i].from = Vector3.INF
