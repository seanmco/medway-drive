extends SceneTree
## Headless test of the police helicopter (scripts/police_heli.gd) over flat, empty ground with a bridge, a covered
## car park and a tower:
##   godot --headless --path . --fixed-fps 60 --script res://tools/police_heli_test.gd
## Checks and measures: nothing runs below level 4, it starts out of view and comes in, the orbit, its lag and limits,
## the tower, sight lost under cover and only the last known place kept, the open cutting, night and the searchlight,
## outrunning it, and leaving. Prints "TEST police_heli PASS/FAIL (n failed)". No files are written.

const Heli = preload("res://scripts/police_heli.gd")
const Wanted = preload("res://scripts/wanted.gd")
const Layers = preload("res://scripts/layers.gd")

const O := Vector3(40000.0, 0.0, 40000.0)
const DT := 1.0 / 60.0


class FakeGame extends Node3D:
	var playing := true
	var car: Node3D
	var car_below := false
	var cam: Camera3D
	var wanted: Node
	var daynight: Node
	var hud: Node = null


class FakeSky extends Node:
	var night := 0.0


var fails := 0
var g: FakeGame
var w: Node
var h: Node3D
var car: RigidBody3D
var sky: FakeSky
var rotor := []
var lines := []


func check(n: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [n, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func _initialize() -> void:
	Engine.physics_ticks_per_second = 60
	_dog()
	_run.call_deferred()


func _dog() -> void:
	await create_timer(600.0, true, true, true).timeout
	print("TEST police_heli FAIL (timed out)")
	quit(2)


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func block(size: Vector3, at: Vector3, layer := Layers.WORLD) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	b.add_child(cs)
	g.add_child(b)
	b.global_position = at
	return b


func flat_dist() -> float:
	return Vector2(h.global_position.x - car.global_position.x, h.global_position.z - car.global_position.z).length()


## Drive the car at v for secs; returns [least, most] flat distance and the share of the time it was seen.
func drive(v: Vector3, secs: float) -> Dictionary:
	var lo := INF
	var hi := 0.0
	var seen := 0
	var n := int(secs * 60.0)
	for i in n:
		car.global_position += v * DT
		await ticks(1)
		lo = minf(lo, flat_dist())
		hi = maxf(hi, flat_dist())
		if h.sees_player():
			seen += 1
	return {"lo": lo, "hi": hi, "seen": float(seen) / n}


func _run() -> void:
	seed(3)
	g = FakeGame.new()
	root.add_child(g)
	block(Vector3(6000, 2, 6000), O + Vector3.DOWN, Layers.TERRAIN)
	car = RigidBody3D.new()
	car.freeze = true
	car.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	car.collision_layer = Layers.CARS
	g.add_child(car)
	car.global_position = O
	g.car = car
	g.cam = Camera3D.new()
	g.add_child(g.cam)
	g.cam.global_position = O + Vector3(0, 3, -6)
	g.cam.look_at(O + Vector3(0, 1, 0))
	sky = FakeSky.new()
	g.add_child(sky)
	g.daynight = sky
	w = Wanted.new()
	g.add_child(w)
	w.setup(g)
	g.wanted = w
	h = Heli.new()
	h.ground_fn = func(_x: float, _z: float) -> float: return 0.0
	g.add_child(h)
	h.setup(g)
	h._rng.seed = 9
	h.rotor_changed.connect(func(on: bool) -> void: rotor.append(on))
	h.radio.connect(func(l: String) -> void: lines.append(l))
	await ticks(3)
	w.set_level(3)
	check("asleep_below_4", not h.is_physics_processing() and not h.visible)
	if ResourceLoader.exists(Heli.MODEL):
		check("real_model", h._model.is_ancestor_of(h._main) and h._main.name == "MainRotor" and h._tail.name == "TailRotor" and h._pivot.name == "SearchPivot"
			and h._main.position.y > 2.0, "rotor at %.1f m" % h._main.position.y)
	await t_arrive()
	await t_orbit()
	await t_cover()
	await t_tower()
	await t_night()
	await t_outrun()
	await t_leave()
	print("TEST police_heli %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func t_arrive() -> void:
	w.last_known = car.global_position
	w.set_level(4)
	var n := 0
	while not h.visible and n < 60 * 30:
		await ticks(1)
		n += 1
	check("starts_out_of_view", not h._in_view(h.global_position) and flat_dist() > 400.0, "%.0f m away, after %.1f s" % [flat_dist(), n / 60.0])
	var m := 0
	while not h.sees_player() and m < 60 * 60:
		await ticks(1)
		m += 1
	check("comes_in_heard_first", h.sees_player() and m > 60 * 4 and rotor == [true], "sees him %.1f s after it is first heard" % (m / 60.0))
	check("tells_wanted", w.is_seen() and w.last_known.distance_to(car.global_position) < 1.0)


func t_orbit() -> void:
	await ticks(60 * 20)
	var r := await drive(Vector3.ZERO, 30.0)
	check("orbit", r.lo > 25.0 and r.hi < 85.0 and r.seen > 0.99, "%.0f to %.0f m round him, %.0f m up" % [r.lo, r.hi, h.global_position.y])
	# follows a car at 18 m/s that stops dead
	var f := await drive(Vector3(0, 0, 18.0), 25.0)
	check("follows_a_car", f.hi < 130.0 and f.seen > 0.95, "%.0f to %.0f m at 18 m/s" % [f.lo, f.hi])
	var top := 0.0
	var acc := 0.0
	var pv: Vector3 = h.vel
	for i in 60 * 12:
		await ticks(1)
		var fl := Vector3(h.vel.x, 0, h.vel.z)
		acc = maxf(acc, (fl - Vector3(pv.x, 0, pv.z)).length() / DT)
		top = maxf(top, fl.length())
		pv = h.vel
	check("flight_limits", acc <= Heli.ACC * 1.6 + 0.1 and top <= Heli.V_MAX + 0.1, "at most %.1f m/s2, %.1f m/s, when he stops dead" % [acc, top])


func t_cover() -> void:
	# a bridge deck, then a covered car park with walls, round where the car is
	for what in ["bridge", "car_park"]:
		var at := car.global_position
		var parts: Array = []
		if what == "bridge":
			parts.append(block(Vector3(300, 1, 14), at + Vector3(0, 6, 0)))
		else:
			parts.append(block(Vector3(40, 0.5, 40), at + Vector3(0, 4, 0)))
			for s in [-1.0, 1.0]:
				parts.append(block(Vector3(0.4, 4, 40), at + Vector3(20 * s, 2, 0)))
				parts.append(block(Vector3(40, 4, 0.4), at + Vector3(0, 2, 20 * s)))
		w.frozen = true              # the level holds while it looks for him
		await ticks(60 * 6)
		var r := await drive(Vector3.ZERO, 30.0)
		var most := 0.25 if what == "bridge" else 0.0
		check("hidden_" + what, r.seen <= most, "seen %.0f%% of 30 s" % (r.seen * 100.0))
		if what == "car_park":
			# only the last known place: he moves about inside, and it does not learn of it
			var known: Vector3 = w.last_known
			await drive(Vector3(3, 0, 0), 4.0)
			check("keeps_only_last_known", w.last_known.distance_to(known) < 0.1 and h._aim.distance_to(known) <= Heli.SEARCH_MAX + 1.0 and "heli_lost" in lines,
				"searches %.0f m round it" % h._aim.distance_to(known))
			w.frozen = false
			var s := 0
			while w.level > 3 and s < 60 * 60:
				await ticks(1)
				s += 1
			check("level_falls_in_hiding", w.level == 3 and h.state == Heli.St.LEAVING, "%.0f s after it lost him, and it leaves" % (s / 60.0))
		for b in parts:
			b.queue_free()
		w.frozen = false
		w.last_known = car.global_position
		w.set_level(4)
		var m := 0
		while not h.sees_player() and m < 60 * 60:
			await ticks(1)
			m += 1
		print("TEST info: found again %.1f s after the %s has gone" % [m / 60.0, what])
	# the ground mesh over an open cutting does not hide him; a tunnel lining under it does
	var lid := block(Vector3(80, 0.2, 80), car.global_position + Vector3(0, 5, 0), Layers.TERRAIN)
	g.car_below = true
	w.frozen = true
	await ticks(90)
	var open := await drive(Vector3.ZERO, 5.0)
	var tube := block(Vector3(80, 0.2, 80), car.global_position + Vector3(0, 4.6, 0))
	await ticks(60)
	var shut := await drive(Vector3.ZERO, 5.0)
	check("cutting_and_tunnel", open.seen > 0.99 and shut.seen == 0.0, "cutting seen %.0f%%, tunnel %.0f%%" % [open.seen * 100.0, shut.seen * 100.0])
	g.car_below = false
	w.frozen = false
	lid.queue_free()
	tube.queue_free()
	w.last_known = car.global_position
	w.set_level(4)
	await ticks(60 * 15)


func t_tower() -> void:
	# a 90 m tower of 16 m across, on the line he drives along, 25 m to one side
	var c := car.global_position + Vector3(25, 45, 260)
	var tower := block(Vector3(16, 90, 16), c)
	var least := INF
	var worst := INF
	for i in 60 * 45:
		if car.global_position.z < c.z + 10.0:
			car.global_position += Vector3(0, 0, 15.0 * DT)
		await ticks(1)
		var p: Vector3 = h.global_position
		var dx := maxf(absf(p.x - c.x) - 8.0, 0.0)
		var dz := maxf(absf(p.z - c.z) - 8.0, 0.0)
		var dy := maxf(p.y - 90.0, 0.0)
		var d := Vector3(dx, dy, dz).length()
		least = minf(least, d)
		if dx == 0.0 and dz == 0.0:
			worst = minf(worst, p.y - 90.0)
	check("clears_a_tower", least > 6.0, "never nearer than %.1f m%s" % [least, "" if worst == INF else ", %.0f m over the top" % worst])
	tower.queue_free()
	await ticks(60 * 5)


func t_night() -> void:
	check("light_off_by_day", not h.light.visible)
	sky.night = 1.0
	await ticks(60 * 3)
	var r := await drive(Vector3(0, 0, 14.0), 15.0)
	check("searchlight_on_him", h.light.visible and r.seen > 0.9, "seen %.0f%% at 14 m/s" % (r.seen * 100.0))
	var away: Vector3 = -h.light.global_transform.basis.z
	var to: Vector3 = (car.global_position - h.light.global_position).normalized()
	check("light_points_at_him", away.angle_to(to) < 0.12, "%.1f deg off" % rad_to_deg(away.angle_to(to)))
	# faster than the light can follow
	var n := 0
	while h.sees_player() and n < 60 * 40:
		car.global_position += Vector3(38.0 * DT, 0, 0)
		await ticks(1)
		n += 1
	check("outruns_the_light", not h.sees_player(), "after %.1f s at 38 m/s" % (n / 60.0))
	sky.night = 0.0
	w.last_known = car.global_position
	w.set_level(4)
	var m := 0
	while not h.sees_player() and m < 60 * 60:
		await ticks(1)
		m += 1


func t_outrun() -> void:
	await ticks(60 * 15)
	var n := 0
	while h.sees_player() and n < 60 * 60:
		car.global_position += Vector3(0, 0, -50.0 * DT)
		await ticks(1)
		n += 1
	check("a_fast_car_gets_away", not h.sees_player(), "50 m/s by day: lost after %.0f s" % (n / 60.0))


func t_leave() -> void:
	w.set_level(3)
	var told: bool = "heli_leaving" in lines
	await ticks(2)
	var blind: bool = not h.sees_player() and not h.light.visible
	var n := 0
	while h.visible and n < 60 * 90:
		await ticks(1)
		n += 1
	check("leaves", told and blind and not h.visible and not h.is_physics_processing() and rotor[-1] == false, "gone after %.0f s, %.0f m off" % [n / 60.0, flat_dist()])
	w.set_level(4)
	w.clear()
	check("call_cancelled", not h.is_physics_processing())
	# cost
	w.last_known = car.global_position
	w.set_level(5)
	while not h.visible:
		await ticks(1)
	var us := 0
	for i in 600:
		await ticks(1)
		var a := Time.get_ticks_usec()
		h._physics_process(0.0001)
		us += Time.get_ticks_usec() - a
	check("cost", us / 600.0 < 300.0, "%.0f us a frame" % (us / 600.0))
	h.clear()
