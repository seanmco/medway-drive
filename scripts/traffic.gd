class_name Traffic
extends Node3D
## Other cars. They follow the road network around the player: keep left, obey one-way streets,
## pick a way at each junction, slow for bends and queue behind each other and the player.
## They are spawned out of sight around the player and removed once far away.

var game: Node = null
var max_cars := 60
var cars: Array[TrafficCar] = []
var _spawn_t := 0.0
var _rng := RandomNumberGenerator.new()
var _tick := 0
var last_us := 0   # time spent last physics step, for the test
var rb_done := 0  # cars that went round a roundabout and left by an exit (for the test)

const NO_TRAFFIC := ["track", "pedestrian", "service", "living_street", "busway", "raceway", "road"]
const SPEED := {   # m/s
	"motorway": 31.0, "motorway_link": 18.0, "trunk": 26.0, "trunk_link": 16.0,
	"primary": 17.0, "primary_link": 13.0, "secondary": 15.5, "secondary_link": 12.0,
	"tertiary": 13.5, "tertiary_link": 11.0, "unclassified": 12.0, "residential": 10.5,
}
const COLOURS := ["#e8e8e8", "#1b1c1e", "#5d6166", "#a8adb3", "#1d3b6e", "#7a1215", "#2f4f3a",
	"#c9c4b8", "#0f2a4a", "#e2e2dc", "#3a3d42", "#8a6a3c", "#b22222", "#24476b", "#f0f0f0", "#26282b"]


func _ready() -> void:
	_rng.randomize()


func clear() -> void:
	for c in cars:
		c.queue_free()
	cars.clear()


func _physics_process(dt: float) -> void:
	if game == null or not game.playing or game.waiting_spawn:
		return
	var t0 := Time.get_ticks_usec()
	_step(dt)
	last_us = Time.get_ticks_usec() - t0


func _step(dt: float) -> void:
	var pp: Vector3 = game.car.global_position
	_spawn_t -= dt
	if _spawn_t <= 0.0 and cars.size() < max_cars:
		_spawn_t = 0.05 if cars.size() < max_cars / 2 else 0.25
		for k in 8:
			if _try_spawn(pp):
				break
	var i := cars.size() - 1
	while i >= 0:
		var c := cars[i]
		if not c.alive or c.global_position.distance_to(pp) > 480.0:
			cars.remove_at(i)
			c.queue_free()
		i -= 1
	_tick += 1
	for k in cars.size():
		var c := cars[k]
		if (k + _tick) % 3 == 0:   # the look-ahead is the costly part: each car updates it every third step
			c.target_speed = _target_speed(c, pp)
		c.drive(dt)


## Speed limit, bends, and keeping a gap to whatever is in front.
func _target_speed(c: TrafficCar, pp: Vector3) -> float:
	var v: float = c.limit
	v = minf(v, c.bend_speed())
	var f := c.fwd2()
	var p := Vector2(c.position.x, c.position.z)
	var look := 8.0 + c.speed * 2.2
	var gap := INF
	for o in cars:
		if o == c:
			continue
		var r := Vector2(o.position.x, o.position.z) - p
		var ahead := r.dot(f)
		if ahead <= 0.0 or ahead > look or absf(o.position.y - c.position.y) > 3.0:
			continue
		if absf(r.dot(Vector2(f.y, -f.x))) < 2.0 and o.fwd2().dot(f) > -0.2:
			gap = minf(gap, ahead)
	var rp := Vector2(pp.x, pp.z) - p
	var ap := rp.dot(f)
	if ap > 0.0 and ap < look and absf(rp.dot(Vector2(f.y, -f.x))) < 2.4 and absf(pp.y - c.position.y) < 3.0:
		gap = minf(gap, ap)
	if gap < INF:
		v = minf(v, maxf(0.0, (gap - 7.0) * 0.55))
	# give way to traffic already on a roundabout (it comes from the right)
	if not c.on_rb():
		var ent: Array = c.rb_entry_ahead(40.0)
		if not ent.is_empty():
			var e: Vector2 = ent[1]
			var busy := false
			for o in cars:
				if o == c or not o.on_rb():
					continue
				var op := Vector2(o.position.x, o.position.z)
				var de := op.distance_to(e)
				if de < 24.0 and o.fwd2().dot(e - op) > -1.0 and o.speed > 0.5:
					busy = true
					break
			var pe := Vector2(pp.x, pp.z)
			if pe.distance_to(e) < 16.0 and pe.distance_to(p) > 6.0 and game.car.linear_velocity.length() > 1.0:
				busy = true
			var d: float = ent[0]
			if busy:
				v = minf(v, maxf(0.0, (d - 3.5) * 0.6))
			else:
				v = minf(v, maxf(6.0, d * 0.5))   # slow down to enter
	return v


static func is_rb(road: Array) -> bool:
	return road.size() > 6 and road[6]


# ---------- road network ----------

## Directed segments leaving point p: [{a, b, ha, hb, road}], obeying one-way streets.
func links(p: Vector2) -> Array:
	var out := []
	var cell := Vector2i(floori(p.x / 40.0), floori(p.y / 40.0))
	for t in game.tiles.values():
		if t.state != "ready" or not (t.grid as Dictionary).has(cell):
			continue
		var segs: PackedFloat32Array = t.segs
		var roads: Array = t.roads
		for si in t.grid[cell]:
			var o := int(si) * TileBuilder.SEG
			var road: Array = roads[int(segs[o + 4])]
			if road[2] in NO_TRAFFIC:
				continue
			var a := Vector2(segs[o], segs[o + 1])
			var b := Vector2(segs[o + 2], segs[o + 3])
			var ow: int = road[4] if road.size() > 4 else 0
			if a.distance_squared_to(p) < 0.04 and ow >= 0:
				out.append({"a": a, "b": b, "ha": segs[o + 5], "hb": segs[o + 6], "road": road})
			elif b.distance_squared_to(p) < 0.04 and ow <= 0:
				out.append({"a": b, "b": a, "ha": segs[o + 6], "hb": segs[o + 5], "road": road})
	return out


## Which way to go after segment `prev`: mostly straight on along the same road.
## On a roundabout the car keeps going round until its chosen exit (1st, 2nd or 3rd).
func next_seg(prev: Dictionary, car: TrafficCar = null) -> Dictionary:
	var opts := links(prev.b)
	var d0: Vector2 = (prev.b - prev.a).normalized()
	var best := {}
	var bw := -1.0
	var back := {}
	if is_rb(prev.road):
		var cont := []
		var exits := []
		for s in opts:
			if s.b.distance_squared_to(prev.a) < 0.04:
				continue
			if is_rb(s.road):
				cont.append(s)
			else:
				exits.append(s)
		if car != null and car.rb_exit < 0:
			car.rb_exit = _rng.randi_range(1, 3)
		if not exits.is_empty() and car != null:
			car.rb_exit -= 1
			if car.rb_exit <= 0 or car.rb_len > 220.0 or cont.is_empty():
				car.rb_exit = -1
				car.rb_len = 0.0
				return exits[_rng.randi() % exits.size()]
		elif not exits.is_empty() and cont.is_empty():
			return exits[0]
		if not cont.is_empty():
			if car != null:
				car.rb_len += (prev.b as Vector2).distance_to(cont[0].b)
			return cont[0]
		return back
	for s in opts:
		var d: Vector2 = (s.b - s.a).normalized()
		if s.b.distance_squared_to(prev.a) < 0.04:
			back = s
			continue
		var turn := d0.dot(d)
		if is_rb(s.road):
			if car != null:
				car.rb_exit = _rng.randi_range(1, 3)
				car.rb_len = 0.0
			return s   # entering a roundabout: the only way on is round to the left
		if turn < -0.6:
			continue   # no hairpins
		var w := 0.5 + turn
		if s.road[0] == prev.road[0] and s.road[1] == prev.road[1]:
			w += 1.5
		if (prev.road[2] as String).begins_with("motorway") and not (s.road[2] as String).begins_with("motorway"):
			w *= 0.3
		w *= _rng.randf_range(0.2, 1.0)
		if w > bw:
			bw = w
			best = s
	if best.is_empty():
		return back   # dead end: turn round (empty if one-way, and the car is removed)
	return best


## Returns true when a car was added.
func _try_spawn(pp: Vector3) -> bool:
	var near := cars.size() < max_cars / 2
	var ang := _rng.randf() * TAU
	var dist := _rng.randf_range(40.0, 300.0) if near else _rng.randf_range(200.0, 400.0)
	var p := Vector2(pp.x, pp.z) + Vector2(cos(ang), sin(ang)) * dist
	var cell := Vector2i(floori(p.x / 40.0), floori(p.y / 40.0))
	var cands := []
	for t in game.tiles.values():
		if t.state != "ready" or not (t.grid as Dictionary).has(cell):
			continue
		for si in t.grid[cell]:
			cands.append([t, int(si)])
	if cands.is_empty():
		return false
	var pick: Array = cands[_rng.randi() % cands.size()]
	var segs: PackedFloat32Array = pick[0].segs
	var o: int = pick[1] * TileBuilder.SEG
	var road: Array = pick[0].roads[int(segs[o + 4])]
	if road[2] in NO_TRAFFIC:
		return false
	var a := Vector2(segs[o], segs[o + 1])
	var b := Vector2(segs[o + 2], segs[o + 3])
	var ha := segs[o + 5]
	var hb := segs[o + 6]
	var ow: int = road[4] if road.size() > 4 else 0
	if ow < 0 or (ow == 0 and _rng.randf() < 0.5):
		var tmp := a; a = b; b = tmp
		var th := ha; ha = hb; hb = th
	var mid := (a + b) * 0.5
	var y := lerpf(ha, hb, 0.5)
	var m3 := Vector3(mid.x, y, mid.y)
	if m3.distance_to(pp) < 45.0:
		return false
	if not near and game.cam.is_position_in_frustum(m3) and m3.distance_to(pp) < 350.0:
		return false   # don't pop into view
	for c in cars:
		if c.position.distance_to(m3) < 14.0:
			return false
	var col := Color.html(COLOURS[_rng.randi() % COLOURS.size()]).srgb_to_linear()
	var c := TrafficCar.new(self, col, _rng.randi_range(0, 3))
	add_child(c)
	if not c.start({"a": a, "b": b, "ha": ha, "hb": hb, "road": road}, 0.5):
		c.queue_free()
		return false
	cars.append(c)
	return true
