extends SceneTree
## The hire kart by itself (2.8.0): stands level, pull, top speed, brakes, bends, kerbs, tyre walls, hills, no car-only things.
##   godot --headless --path . --fixed-fps 120 --script res://tools/kart_drive_test.gd
const Kart = preload("res://scripts/karts/kart.gd")
const Circuit = preload("res://scripts/karts/kart_circuit.gd")
const Track = preload("res://scripts/karts/kart_track.gd")
const Kit = preload("res://scripts/karts/kart_kit.gd")
const Layers = preload("res://scripts/layers.gd")
var bad := 0
var w: Node3D


func _initialize() -> void: _run.call_deferred()


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST kart_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func ticks(n: int) -> void:
	for i in n: await physics_frame


func slab(tilt := 0.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(1200, 2, 1200)
	c.shape = s
	c.position.y = -1.0
	b.add_child(c)
	b.rotation.x = tilt
	w.add_child(b)
	return b


func kart(at := Vector3.ZERO, d := Vector3.BACK, up := Vector3.UP) -> Kart:
	var k := Kart.new()
	k.auto_input = true
	w.add_child(k)
	k.driver_present = true
	k.place(at + up * 0.02, d, up)
	return k


func kmh(v: float) -> float: return v * 3.6


func _run() -> void:
	w = Node3D.new()
	root.add_child(w)
	var ground := slab()
	var k := kart(Vector3(0, 0, -550))
	await ticks(240)
	check("rest", absf(k.global_position.y) < 0.012 and k.global_basis.y.y > 0.9999, "origin %.4f m over the ground, up %.5f" % [k.global_position.y, k.global_basis.y.y])
	var con := 0
	for x in k.wheels: con += int(x.is_in_contact())
	check("four_wheels", con == 4 and is_equal_approx(k.wheels[0].wheel_radius, 0.13) and is_equal_approx(k.wheels[2].wheel_radius, 0.14))
	var missing := []
	for p in ["mods", "boost", "tyres", "fuel", "nos_in"]:
		if p in k: missing.append(p)
	check("nothing_of_a_car", missing.is_empty() and k.find_children("*", "SpotLight3D", true, false).is_empty(), str(missing))

	# pull
	k.throttle_in = 1.0
	var t := 0.0
	var t50 := -1.0
	var t60 := -1.0
	var from := k.global_position
	var rpm_top := 0.0
	while t < 34.0:
		await physics_frame
		t += 1.0 / 120.0
		var v := kmh(k.linear_velocity.length())
		if t50 < 0.0 and v >= 50.0: t50 = t
		if t60 < 0.0 and v >= 60.0: t60 = t
	var top := kmh(k.linear_velocity.length())
	rpm_top = k.rpm
	check("top_speed", top >= 70.0 and top <= 75.0, "%.1f km/h, 0-50 %.1f s, 0-60 %.1f s, %d rpm" % [top, t50, t60, rpm_top])
	check("pull", t50 > 3.0 and t50 < 7.0)
	check("straight", absf(k.global_position.x - from.x) < 0.5, "%.3f m to the side" % absf(k.global_position.x - from.x))
	check("one_gear", k.gear == 0 and k.spec.gears == 1)
	# brakes
	from = k.global_position
	var v0 := k.linear_velocity.length()
	k.throttle_in = 0.0
	k.brake_in = 1.0
	while k.linear_velocity.dot(k.fwd()) > 0.3: await physics_frame
	var d := from.distance_to(k.global_position)
	check("brakes", v0 * v0 / 2.0 / d > 5.5 and v0 * v0 / 2.0 / d < 9.0, "%.1f m from %.0f km/h, %.1f m/s2" % [d, kmh(v0), v0 * v0 / 2.0 / d])
	k.brake_in = 0.0
	# bends: steady at full steering, pedal held for about the speed
	for want in [6.0, 9.0, 13.0, 18.0]:
		for sd in [1.0, -1.0]:
			k.place(Vector3.UP * 0.02, Vector3.BACK)
			k.linear_velocity = Vector3.BACK * want
			var lat := 0.0
			var roll := 0.0
			var slide := 0.0
			var n := 0
			for i in 480:
				var sp := k.linear_velocity.length()
				k.throttle_in = clampf((want - sp) * 2.0 + 0.3, 0.0, 1.0)
				k.steer_in = sd
				await physics_frame
				if i > 200:
					lat += absf(k.angular_velocity.y) * sp
					roll = maxf(roll, rad_to_deg(k.global_basis.y.angle_to(Vector3.UP)))
					slide += rad_to_deg(absf(atan2(k.linear_velocity.dot(k.global_basis.x), k.linear_velocity.dot(k.fwd()))))
					n += 1
			var sp := k.linear_velocity.length()
			lat /= n * 9.8
			check("bend_%d_%s" % [want, "l" if sd > 0 else "r"], lat > 0.55 and lat < 1.7 and roll < 2.0 and slide / n < 14.0 and signf(k.angular_velocity.y) == sd,
				"%.2f g at %.0f km/h, radius %.1f m, leans %.2f deg, slides %.1f deg" % [lat, kmh(sp), sp / maxf(absf(k.angular_velocity.y), 0.01), roll, slide / n])
	# hard on brakes in a bend, and flat out with the wheel thrown from side to side
	k.place(Vector3.UP * 0.02, Vector3.BACK)
	k.linear_velocity = Vector3.BACK * 18.0
	k.steer_in = 1.0
	k.throttle_in = 0.0
	k.brake_in = 1.0
	var worst := 0.0
	for i in 180:
		await physics_frame
		if k.linear_velocity.length() > 2.0: worst = maxf(worst, rad_to_deg(k.linear_velocity.angle_to(k.fwd())))
	check("brake_in_bend", worst < 45.0, "slides %.0f deg at most" % worst)
	k.brake_in = 0.0
	k.place(Vector3.UP * 0.02, Vector3.BACK)
	k.linear_velocity = Vector3.BACK * 19.0
	worst = 0.0
	var tilt := 0.0
	for i in 720:
		k.throttle_in = 1.0
		k.steer_in = 1.0 if (i / 60) % 2 == 0 else -1.0
		await physics_frame
		worst = maxf(worst, rad_to_deg(k.linear_velocity.angle_to(k.fwd())))
		tilt = maxf(tilt, rad_to_deg(k.global_basis.y.angle_to(Vector3.UP)))
	check("weave", worst < 35.0 and tilt < 3.0, "slides %.0f deg, leans %.1f deg at most" % [worst, tilt])
	k.steer_in = 0.0
	# standing still backwards: only pushed by foot
	k.place(Vector3.UP * 0.02, Vector3.BACK)
	k.throttle_in = 0.0
	k.brake_in = 1.0
	await ticks(480)
	var back := -k.linear_velocity.dot(k.fwd())
	check("no_reverse_gear", back > 0.5 and back < 2.2, "%.1f km/h backwards" % kmh(back))
	k.queue_free()
	ground.queue_free()
	await ticks(2)

	# hills: up, down, across, and standing on them
	for deg in [8.0, 14.0]:
		var b := slab(-deg_to_rad(deg))     # rises towards +z
		var up := b.global_basis.y
		var f := b.global_basis.z
		k = kart(Vector3.ZERO, f, up)
		k.driver_present = false
		await ticks(360)
		check("stands_on_hill_%d" % deg, k.global_position.length() < 0.12, "%.3f m in 3 s" % k.global_position.length())
		k.driver_present = true
		k.throttle_in = 1.0
		await ticks(1200)
		check("climbs_%d" % deg, k.linear_velocity.dot(f) > 3.0 and k.global_basis.y.angle_to(up) < 0.05, "%.0f km/h" % kmh(k.linear_velocity.length()))
		k.place(up * 0.02, b.global_basis.x, up)
		k.linear_velocity = b.global_basis.x * 12.0
		await ticks(240)
		check("across_%d" % deg, k.global_basis.y.angle_to(up) < 0.05 and absf(k.global_position.dot(up)) < 0.05)
		k.queue_free()
		b.queue_free()
		await ticks(2)

	# kerbs and walls of a real circuit
	var tr: Track = Track.open("duckmore_provisional")
	check("track_reads", tr != null and tr.gates.size() == 11, "%.0f m, %d checkpoints" % [tr.length, tr.gates.size() - 1])
	var c := Circuit.new()
	w.add_child(c)
	c.build(tr)
	await ticks(3)
	k = kart()
	var kerbs := []
	for q in tr.data.kerbs: kerbs.append(tr.stretch(q))
	var fly := 0.0
	tilt = 0.0
	var turned := 0.0
	var runs := 0
	for q in kerbs:
		for how in [0.0, 12.0, 35.0, 90.0]:         # along it with two wheels, over it at an angle, straight over
			for sp in [6.0, 13.0, 19.0]:
				var s: float = (float(q[0]) + float(q[1])) * 0.5
				var sd: float = q[2]
				var e := tr.half_at(s)
				var f := tr.along(s).rotated(tr.up(s), deg_to_rad(how) * sd)
				var o := tr.at(s, sd * (e - 0.2 if how > 0.0 else e + 0.4)) - f * (3.0 if how > 0.0 else 0.0)
				k.place(o + Vector3.UP * (0.03 if how > 0.0 else 0.06), f)
				k.linear_velocity = f * sp
				k.throttle_in = 0.3
				runs += 1
				for i in int(120 * (3.0 + 2.5) / sp):
					await physics_frame
					fly = maxf(fly, k.global_position.y - tr.at(s).y)
					tilt = maxf(tilt, rad_to_deg(k.global_basis.y.angle_to(Vector3.UP)))
				if how < 90.0: turned = maxf(turned, rad_to_deg(k.fwd().angle_to(f)))
	check("kerbs", fly < 0.16 and tilt < 12.0 and turned < 25.0, "%d runs: %.3f m up, leans %.1f deg, turned %.0f deg at most" % [runs, fly, tilt, turned])
	# tyre walls at every angle and speed
	fly = 0.0
	tilt = 0.0
	var through := 0
	var spring := 0.0
	runs = 0
	for q in tr.data.walls:
		var st := tr.stretch(q)
		for how in [10.0, 25.0, 50.0, 90.0]:
			for sp in [8.0, 14.0, 20.0]:
				var s: float = (float(st[0]) + float(st[1])) * 0.5
				var sd: float = st[2]
				var o := tr.half_at(s) + float(q.off)
				var f := tr.along(s).rotated(tr.up(s), deg_to_rad(how) * sd)
				k.place(tr.at(s, sd * (o - 2.4)) + Vector3.UP * 0.03, f)
				k.linear_velocity = f * sp
				k.throttle_in = 1.0
				runs += 1
				for i in 150:
					await physics_frame
					fly = maxf(fly, k.global_position.y - tr.at(s).y)
					tilt = maxf(tilt, rad_to_deg(k.global_basis.y.angle_to(Vector3.UP)))
				var wh := tr.find(k.global_position)
				if absf(wh.off) > tr.half[wh.i] + float(q.off) + 1.5 and tr.ahead(s, wh.s) < 3.0 and tr.ahead(s, wh.s) > -3.0: through += 1
				spring = maxf(spring, -k.linear_velocity.dot(f))
	check("tyre_walls", fly < 0.25 and tilt < 15.0 and through == 0, "%d runs: %.3f m up, leans %.1f deg, %d through, %.1f m/s back at most" % [runs, fly, tilt, through, spring])
	# kart into kart
	var k2 := kart()
	fly = 0.0
	tilt = 0.0
	for how in [0.0, 30.0, 90.0, 180.0]:
		for sp in [5.0, 12.0]:
			var f := tr.along(30.0)
			k.place(tr.at(30.0) + Vector3.UP * 0.02, f.rotated(Vector3.UP, deg_to_rad(how)))
			k.throttle_in = 0.0
			k2.place(tr.at(24.0) + Vector3.UP * 0.02, f)
			k2.linear_velocity = f * sp
			k2.throttle_in = 1.0
			for i in 240:
				await physics_frame
				for o in [k, k2]:
					fly = maxf(fly, o.global_position.y - tr.at(30.0).y)
					tilt = maxf(tilt, rad_to_deg(o.global_basis.y.angle_to(Vector3.UP)))
	check("kart_into_kart", fly < 0.2 and tilt < 15.0, "%.3f m up, leans %.1f deg at most" % [fly, tilt])
	# grass is slow
	k2.queue_free()
	k.place(Vector3(20, 0.0, 25), Vector3.RIGHT)
	k.ground_of = func(_p: Vector3) -> int: return Kart.GRASS
	k.throttle_in = 1.0
	k.linear_velocity = Vector3.RIGHT * 15.0
	for i in 200: await physics_frame
	check("grass_is_slow", k.linear_velocity.length() < 15.0, "%.0f km/h after 1.7 s from 54" % kmh(k.linear_velocity.length()))
	# on its roof: asks to be put back
	var asked := [0]
	k.put_back.connect(func(_k: Node3D) -> void: asked[0] += 1)
	k.global_transform = Transform3D(Basis(Vector3.FORWARD, PI), Vector3(20, 1.0, 25))
	k.throttle_in = 0.0
	await ticks(400)
	check("upside_down", asked[0] > 0 or k.global_basis.y.y > 0.9, "asked %d times, up %.2f" % [asked[0], k.global_basis.y.y])
	print("TEST kart_drive %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(1 if bad else 0)
