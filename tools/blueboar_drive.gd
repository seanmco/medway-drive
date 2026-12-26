extends RefCounted
## Drives and walks Blue Boar Lane car park in the running game. Needs one line at the top of main.gd _run_autotest()
## (put there for the test only):  if "--blueboar" in OS.get_cmdline_user_args(): await load("res://tools/blueboar_drive.gd").new().run(self); return
const P := preload("res://scripts/lm_sv_blueboar.gd")
var g: Node

func run(game: Node) -> void:
	g = game
	g.traffic.max_cars = 0
	await g._spawn_at(P.st(53.0, -3.0))
	var w0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - w0 < 200000: await g.get_tree().process_frame
	await g._await_models()
	await g.get_tree().create_timer(2.0).timeout
	print("  start: waiting_spawn %s, freeze %s, hold %s, %d ms" % [g.waiting_spawn, g.car.freeze, g.streaming_hold, Time.get_ticks_msec()])
	g.car.freeze = false
	var a := [57.0, 12.5, 53.9, 1.0, 51.5, -5.6, 47.5, -7.6, 40.0, -7.9, 35.0, -7.9, 31.6, -4.0, 31.0, 4.0, 28.0, 9.8, 22.0, 10.7, 16.5, 9.0, 15.0, 4.0, 15.0, -14.0, 15.0, -26.0,
		12.0, -31.0, 6.0, -32.3, 1.5, -30.5, 0.1, -25.0, 0.1, -8.0, 0.1, 10.0, 2.5, 14.8, 8.0, 15.6, 16.0, 11.8, 24.0, 10.6, 29.0, 8.5, 31.0, 3.0, 31.0, -7.0, 33.0, -12.6, 38.0, -14.0, 46.0, -13.9, 49.5, -16.5, 47.0, -23.5]
	var b := []
	for i in range(a.size() - 2, -1, -2):
		b.append_array([a[i], a[i + 1]])
	var c := [47.5, -21.0, 44.5, -30.0, 40.5, -34.0, 34.0, -34.0, 30.6, -30.0, 30.7, -20.0, 30.7, 2.0, 29.0, 9.0, 22.0, 11.5, 15.0, 15.0, 11.0, 22.0, 2.0, 28.0, -4.0, 36.5]
	var d := []
	for i in range(c.size() - 2, -1, -2):
		d.append_array([c[i], c[i + 1]])
	var ok := 0
	for r: Array in [["in from Corporation Street, round, out", a], ["the same the other way", b], ["south way in, to the north end", c], ["back the other way", d]]:
		ok += 1 if await _drive(r[0], r[1]) else 0
	print("TEST blueboar drives: %d of 4 passed" % ok)
	await _walk()

func _drive(what: String, r: Array) -> bool:
	var car: Car = g.car
	var pts := []
	for i in range(0, r.size(), 2):
		pts.append(P.st(r[i], r[i + 1]))
	var q: Vector2 = pts[0]
	var y: float = car._ground_ray(Vector3(q.x, Terrain.ground(q.x, q.y) + 1.0, q.y), 3.0, 6.0)
	if is_nan(y): y = Terrain.ground(q.x, q.y)
	car.place(Vector3(q.x, y + 0.7, q.y), Vector3(pts[1].x - q.x, 0, pts[1].y - q.y))
	car.auto_input = true
	car.throttle_in = 0.0
	car.brake_in = 1.0
	for i in 120: await g.get_tree().physics_frame
	car.brake_in = 0.0
	var k := 1
	var t := 0.0
	var still := 0.0
	var jolt := 0.0
	var tilt := 0.0
	var vy := car.linear_velocity.y
	var dmg := car.damage
	while k < pts.size() and t < 150.0 and still < 6.0:
		await g.get_tree().physics_frame
		if g.streaming_hold: continue
		var dt: float = g.get_physics_process_delta_time()
		t += dt
		var at := Vector2(car.global_position.x, car.global_position.z)
		if at.distance_to(pts[k]) < 2.4 or (at - pts[k]).dot(pts[k] - pts[k - 1]) > 0.0 and at.distance_to(pts[k]) < 4.0:
			k += 1
			continue
		var f := car.fwd()
		var d: Vector2 = (pts[k] - at).normalized()
		var off := atan2(f.z * d.x - f.x * d.y, f.x * d.x + f.z * d.y)
		car.steer_in = clampf(off * 2.2, -1.0, 1.0)
		var v := car.linear_velocity.length()
		var want := 2.6 if absf(off) > 0.3 else 5.0
		car.throttle_in = 0.45 if v < want else 0.0
		car.brake_in = 0.35 if v > want + 1.0 else 0.0
		still = still + dt if v < 0.3 else 0.0
		jolt = maxf(jolt, absf(car.linear_velocity.y - vy) / dt)
		vy = car.linear_velocity.y
		tilt = maxf(tilt, rad_to_deg(car.global_basis.y.angle_to(Vector3.UP)))
	car.throttle_in = 0.0
	car.steer_in = 0.0
	car.brake_in = 1.0
	for i in 60: await g.get_tree().physics_frame
	if k < pts.size():
		print("  stuck at %s (terrain %.2f, ray %.2f) wheels down %d wrecked %s sleeping %s fwd %s next %s" % [car.global_position, Terrain.ground(car.global_position.x, car.global_position.z), car._ground_ray(car.global_position, 2.0, 4.0), car.wheels.filter(func(w): return w.is_in_contact()).size(), car.wrecked, car.sleeping, car.fwd(), pts[k]])
		var q3 := PhysicsShapeQueryParameters3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(2.0, 1.0, 4.6)
		q3.shape = bx
		q3.transform = Transform3D(car.global_basis, car.global_position + Vector3.UP * 0.7)
		q3.collision_mask = 0xFFFF
		q3.exclude = [car.get_rid()]
		for h in car.get_world_3d().direct_space_state.intersect_shape(q3, 8):
			var sh: Node3D = h.collider
			print("  touching %s layer %d at %s, wheels down %d, wrecked %s, speed %.2f" % [sh.get_path(), sh.collision_layer, sh.global_position, car.wheels.filter(func(w): return w.is_in_contact()).size(), car.wrecked, car.linear_velocity.length()])
	var d2 := Vector2(car.global_position.x, car.global_position.z) - P.ORIGIN
	var good := k >= pts.size() and car.damage - dmg < 0.5
	print("TEST blueboar %s: %s, %d of %d points in %.0f s, damage %.1f, hardest jolt %.1f m/s2, tilt %.1f deg, ended at s %.1f t %.1f, freeze %s" % [what, "PASS" if good else "FAIL", k, pts.size(), t, car.damage - dmg, jolt, tilt, d2.dot(P.S), d2.dot(P.T), car.freeze])
	return good

func _walk() -> void:
	var car: Car = g.car
	var home := P.st(47.0, -22.0)
	car.place(Vector3(home.x, car.global_position.y + 0.6, home.y), Vector3(-P.T.x, 0, -P.T.y))
	await g.get_tree().create_timer(1.5).timeout
	var from := P.st(44.6, -19.6)
	g.car_entry.start_on_foot(Vector3(from.x, car.global_position.y + 0.5, from.y), 0.0)
	await g.get_tree().create_timer(1.5).timeout
	var p: Node3D = g.player
	var ok := true
	# over the paved corner, the way out and both islands, up the aisle, the verge, and against the city wall
	for e: Array in [[42.4, -16.6, true], [40.0, -13.9, true], [40.0, -11.0, true], [40.0, -8.0, true], [40.0, -5.4, true], [36.5, -3.0, true], [31.0, 3.0, true], [29.0, 9.5, true], [15.0, 10.5, true], [0.0, 14.0, true],
			[-4.5, 15.6, true], [-10.0, 15.0, true], [-22.0, 15.0, false], [-10.5, 19.0, true], [0.0, 17.0, true], [15.0, 13.5, true], [36.5, 9.0, true], [37.4, 14.6, true], [48.5, 14.0, true]]:
		var to := P.st(e[0], e[1])
		var t := 0.0
		var near := 1e9
		while t < 14.0:
			await g.get_tree().physics_frame
			t += g.get_physics_process_delta_time()
			var d := to - Vector2(p.global_position.x, p.global_position.z)
			near = minf(near, d.length())
			if d.length() < 0.6: break
			d = d.normalized()
			p.auto_move = Vector3(d.x, 0, d.y)
		var there := near < 0.6
		var rel := Vector2(p.global_position.x, p.global_position.z) - P.ORIGIN
		var good := there == bool(e[2])
		ok = ok and good
		print("  %s walk to %.1f,%.1f: %s, now at s %.1f t %.1f, feet %.2f m over the terrain" % ["ok  " if good else "FAIL", e[0], e[1], "there" if there else "stopped", rel.dot(P.S), rel.dot(P.T), p.global_position.y - Terrain.ground(p.global_position.x, p.global_position.z)])
	p.auto_move = Vector3.ZERO
	print("TEST blueboar walk %s" % ("PASS" if ok else "FAIL"))