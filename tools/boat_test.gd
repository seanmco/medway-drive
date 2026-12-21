extends SceneTree
## Headless test of the drivable boats (scripts/boat.gd, 2.0.0): on a test lake (Boat.water_override and
## Boat.bed_override: water for x in [-700, 150], z in [-2000, 2000], 6 m deep, with a mud bank rising out of
## the water from x = 40 to x = 110), checks that both hulls float level at rest, reach 15+ m/s, turn both
## ways, cannot be driven off the water, run aground on the mud and back off it, that an AI RIB follows (and
## rams) a moving launch, that the driver can step off onto a quay, and that the real map's water queries
## agree with main.gd's water mask.
##   godot --headless --path . --fixed-fps 60 --script res://tools/boat_test.gd

const Boat = preload("res://scripts/boat.gd")
const Layers = preload("res://scripts/layers.gd")

var fails := 0
var world: Node3D
var sy := 1.0
var hz := 60.0                     # physics ticks per second (project.godot sets 120)


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(400.0, true, true, true).timeout
	print("TEST boat FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func wait_s(t: float) -> void:
	await frames(int(t * hz))


func frames(n: int) -> void:
	for i in n:
		await physics_frame


static func lake(x: float, z: float) -> bool:
	return x >= -700.0 and x <= 150.0 and z >= -2000.0 and z <= 2000.0


static func lake_bed(x: float, _z: float) -> float:
	if x < 40.0:
		return -5.0
	return lerpf(-5.0, 1.6, clampf((x - 40.0) / 70.0, 0.0, 1.0))


func yaw_of(b: Node3D) -> float:
	var f := b.global_transform.basis.z
	return atan2(f.x, f.z)


func _run() -> void:
	Boat.water_override = lake
	Boat.bed_override = lake_bed
	sy = Boat.surface_y()
	hz = float(Engine.physics_ticks_per_second)
	world = Node3D.new()
	world.name = "World"
	root.add_child(world)
	await process_frame

	# ---- the models and the vehicle interface ----
	var a: RigidBody3D = Boat.spawn(world, "launch", Vector3(-300, 0, -1800), 0.0)
	var b: RigidBody3D = Boat.spawn(world, "rib", Vector3(-500, 0, -1800), 0.0)
	check("models_from_blender", a.from_glb and b.from_glb, "launch=%s rib=%s" % [a.from_glb, b.from_glb])
	var api_ok := true
	for m in ["fwd", "place", "repair", "set_lights", "seat_local", "eye_local", "board_local", "gap", "exit_spot", "unstick"]:
		api_ok = api_ok and a.has_method(m)
	for p in ["driver_present", "auto_input", "throttle_in", "steer_in", "brake_in", "handbrake", "style", "damage", "wrecked"]:
		api_ok = api_ok and (p in a)
	check("vehicle_interface", api_ok)

	# ---- floats at rest ----
	a.global_position.y = sy + 0.4      # dropped in from above: it must settle at its waterline
	await wait_s(4.0)
	for bt in [a, b]:
		var dy: float = bt.global_position.y - sy
		var v: float = bt.linear_velocity.length()
		var up: float = bt.global_transform.basis.y.y
		check("floats_at_rest_" + bt.style, absf(dy) < 0.12 and v < 0.08 and up > 0.995,
			"waterline offset=%.3f m speed=%.3f up=%.4f" % [dy, v, up])

	# ---- top speed ----
	for bt in [a, b]:
		bt.driver_present = true
		bt.auto_input = true
		bt.throttle_in = 1.0
	var top_a := 0.0
	var top_b := 0.0
	var t15 := -1.0
	var bob := 0.0
	for i in int(30.0 * hz):
		await physics_frame
		top_a = maxf(top_a, a.speed)
		top_b = maxf(top_b, b.speed)
		if t15 < 0.0 and a.speed >= 15.0:
			t15 = float(i) / hz
		if i > 10.0 * hz:
			bob = maxf(bob, absf(a.global_position.y - sy))
	check("top_speed_launch", top_a >= 15.0, "top=%.1f m/s (%.0f mph), 15 m/s after %.1f s" % [top_a, top_a * 2.237, t15])
	check("top_speed_rib", top_b >= 18.0, "top=%.1f m/s (%.0f mph)" % [top_b, top_b * 2.237])
	check("afloat_at_speed", bob < 0.6 and a.global_transform.basis.y.y > 0.95, "max height off the waterline=%.2f m" % bob)

	# ---- turns: full helm left, then right ----
	a.throttle_in = 0.7
	a.steer_in = 1.0
	var turned := 0.0
	var y0 := yaw_of(a)
	for i in int(5.0 * hz):
		await physics_frame
		var y1 := yaw_of(a)
		turned += wrapf(y1 - y0, -PI, PI)
		y0 = y1
	check("turns_left", turned > deg_to_rad(90.0), "turned %.0f deg in 5 s at %.1f m/s" % [rad_to_deg(turned), a.speed])
	a.steer_in = -1.0
	turned = 0.0
	for i in int(5.0 * hz):
		await physics_frame
		var y1 := yaw_of(a)
		turned += wrapf(y1 - y0, -PI, PI)
		y0 = y1
	check("turns_right", turned < -deg_to_rad(90.0), "turned %.0f deg in 5 s" % rad_to_deg(turned))
	a.throttle_in = 0.0
	a.steer_in = 0.0
	b.throttle_in = 0.0

	# ---- cannot leave the water: full throttle at the west shore (x = -700) ----
	var c: RigidBody3D = Boat.spawn(world, "launch", Vector3(-640, 0, 0), -PI * 0.5)
	c.driver_present = true
	c.auto_input = true
	c.throttle_in = 1.0
	var min_x := INF
	for i in int(15.0 * hz):
		await physics_frame
		min_x = minf(min_x, c.global_position.x)
	check("cannot_leave_water", min_x > -703.5 and c.in_water and Boat.water_at(c.global_position.x, c.global_position.z),
		"furthest x=%.1f (shore at -700), in water=%s" % [min_x, c.in_water])
	c.queue_free()

	# ---- beaching on the mud bank (x 40..110) and backing off ----
	# flat out onto the bank: it slides up the mud and stops high and dry; the reset (unstick) refloats it
	var d: RigidBody3D = Boat.spawn(world, "launch", Vector3(-60, 0, 600), PI * 0.5)
	d.driver_present = true
	d.auto_input = true
	d.throttle_in = 1.0
	await wait_s(25.0)
	d.throttle_in = 0.0
	await wait_s(3.0)
	var bx: float = d.global_position.x
	check("beaches_on_mud", d.beached and d.grounded > 0.2 and bx > 40.0 and bx < 150.0 and d.damage < 50.0,
		"x=%.1f height above the water=%.2f beached=%s grounded=%.2f damage=%.0f" % [bx, d.global_position.y - sy, d.beached, d.grounded, d.damage])
	var ex: Array = d.exit_spot()
	check("exit_onto_mud", not ex.is_empty() and (ex[0] as Vector3).y > sy, "spot=%s" % [ex])
	d.unstick()
	await wait_s(3.0)
	check("unstick_refloats", not d.beached and d.grounded == 0.0 and Boat.navigable(d.global_position.x, d.global_position.z, 1.0)
		and absf(d.global_position.y - sy) < 0.15, "moved to x=%.1f" % d.global_position.x)
	d.queue_free()
	# slowly onto the mud, throttle off at the first touch: it grounds softly, and backs off astern
	var e: RigidBody3D = Boat.spawn(world, "launch", Vector3(80, 0, 300), PI * 0.5)
	e.driver_present = true
	e.auto_input = true
	e.throttle_in = 0.1
	for i in int(40.0 * hz):
		await physics_frame
		if e.grounded > 0.0:
			break
	e.throttle_in = 0.0
	await wait_s(2.0)
	var ex0: float = e.global_position.x
	var soft: bool = e.beached
	e.brake_in = 1.0
	await wait_s(8.0)
	e.brake_in = 0.0
	check("backs_off_mud", soft and e.global_position.x < ex0 - 3.0 and e.grounded == 0.0,
		"grounded softly=%s at x=%.1f, astern to x=%.1f" % [soft, ex0, e.global_position.x])
	e.queue_free()

	# ---- AI: a RIB follows a launch going round in a wide circle; another RIB rams a second launch ----
	var t: RigidBody3D = Boat.spawn(world, "launch", Vector3(-300, 0, 1000), 0.0)
	var t2: RigidBody3D = Boat.spawn(world, "launch", Vector3(-300, 0, -300), 0.0)
	for tt in [t, t2]:
		tt.driver_present = true
		tt.auto_input = true
		tt.throttle_in = 0.65
		tt.steer_in = 0.15
	var f1: RigidBody3D = Boat.spawn(world, "rib", Vector3(-300, 0, 930), 0.0)
	f1.auto_input = true
	f1.ai_target = t
	f1.ai_mode = "follow"
	f1.ai_gap = 10.0
	var r1: RigidBody3D = Boat.spawn(world, "rib", Vector3(-340, 0, -340), PI * 0.25)
	r1.auto_input = true
	r1.ai_target = t2
	r1.ai_mode = "ram"
	var dsum := 0.0
	var dn := 0
	var dmax_late := 0.0
	var rmin := INF
	for i in int(40.0 * hz):
		await physics_frame
		var dd: float = f1.global_position.distance_to(t.global_position)
		rmin = minf(rmin, r1.global_position.distance_to(t2.global_position))
		if i >= 20.0 * hz:
			dsum += dd
			dn += 1
			dmax_late = maxf(dmax_late, dd)
	var dmean := dsum / maxf(dn, 1)
	check("ai_follows", dmean < 14.0 and dmax_late < 20.0 and f1.in_water,
		"mean gap over the last 20 s=%.1f m (wanted 10), max %.1f m, target at %.1f m/s" % [dmean, dmax_late, t.speed])
	check("ai_rams", rmin < 7.0, "closest=%.1f m between centres (bow on stern is about 6 m)" % rmin)
	var empty: RigidBody3D = Boat.spawn(world, "launch", Vector3(-600, 0, 1500), 0.0)
	check("ai_boat_not_boardable", not f1.boardable() and empty.boardable(),
		"a crewed (auto_input) boat cannot be boarded, an empty one can")

	# ---- the AI's target goes away (freed mid-chase): the pursuer goes astern to a stop ----
	t.queue_free()
	await wait_s(10.0)
	check("ai_target_freed_stops", absf(f1.speed) < 1.0 and f1.throttle_in == 0.0 and f1.in_water,
		"pursuer speed %.2f m/s, throttle %.2f" % [f1.speed, f1.throttle_in])
	f1.queue_free()
	r1.queue_free()
	t2.queue_free()

	# ---- shoved off the water (a collision): put back afloat where it last floated, damage kept ----
	var s: RigidBody3D = Boat.spawn(world, "launch", Vector3(-650, 0, -1000), 0.0)
	await wait_s(1.5)
	s.damage = 30.0
	s.global_position = Vector3(-720.0, sy, -1000.0)      # 20 m inland of the west shore
	await wait_s(1.5)
	check("off_water_reset_keeps_damage", s.in_water and Boat.water_at(s.global_position.x, s.global_position.z) and s.damage == 30.0,
		"back at x=%.1f, damage %.0f" % [s.global_position.x, s.damage])
	s.queue_free()

	# ---- AI keeps off the land: a goto across the mud bank stops short of it ----
	var g1: RigidBody3D = Boat.spawn(world, "rib", Vector3(-100, 0, -600), PI * 0.5)
	g1.auto_input = true
	g1.ai_mode = "goto"
	g1.ai_goal = Vector3(130, 0, -600)
	await wait_s(25.0)
	check("ai_avoids_mud", g1.global_position.x < 95.0 and not g1.beached and g1.grounded == 0.0,
		"stopped at x=%.1f (the bed is under 0.5 m of water from x=99)" % g1.global_position.x)

	# ---- stepping off onto a quay; none in open water ----
	var q: RigidBody3D = Boat.spawn(world, "launch", Vector3(-300, 0, 1800), 0.0)
	await wait_s(1.0)
	check("no_exit_in_open_water", q.exit_spot().is_empty())
	var quay := StaticBody3D.new()
	quay.collision_layer = Layers.WORLD
	var qs := CollisionShape3D.new()
	var qb := BoxShape3D.new()
	qb.size = Vector3(4.0, 5.0, 12.0)
	qs.shape = qb
	quay.add_child(qs)
	world.add_child(quay)
	# the helm is on the starboard side (-X when the bow is +Z): the quay's face 0.3 m off that side
	quay.global_position = q.global_position + Vector3(-1.0 - 0.3 - 2.0, 1.0 - 2.5, 0.0)
	await frames(4)
	var qs_spot: Array = q.exit_spot()
	check("exit_onto_quay", not qs_spot.is_empty() and absf((qs_spot[0] as Vector3).y - (sy + 1.0)) < 0.1 and (qs_spot[0] as Vector3).x < q.global_position.x,
		"spot=%s" % [qs_spot])
	var on_quay := q.global_position + Vector3(-2.0, 1.0, 0.0)
	check("board_gap", q.gap(on_quay) < 3.0 and q.gap(q.global_position + Vector3(0, 0, 9)) > 3.0,
		"from the quay %.2f m" % q.gap(on_quay))

	# ---- the real map's water (data/water_mask.png, LIDAR bed) ----
	Boat.water_override = Callable()
	Boat.bed_override = Callable()
	var river := Boat.water_at(-2050.0, -215.0)
	var bank := Boat.water_at(-1900.0, -150.0)
	var deep := Boat.depth_at(-2050.0, -215.0)
	var nw := Boat.nearest_water(Vector3(-1900.0, 0.0, -215.0), 120.0, 1.0)
	check("real_map_water", river and not bank and deep > 4.0 and nw.is_finite() and Boat.water_at(nw.x, nw.z),
		"Medway by Rochester Bridge water=%s depth=%.1f m, bank water=%s, nearest water from the bank %s" % [river, deep, bank, nw])

	# a launch on the real Medway below Rochester Bridge floats and makes way down the channel
	var m: RigidBody3D = Boat.spawn(world, "launch", Vector3(-2050.0, 0.0, -215.0), PI)
	m.driver_present = true
	m.auto_input = true
	await wait_s(3.0)
	var m_rest: float = m.global_position.y - sy
	m.throttle_in = 0.5
	await wait_s(6.0)
	check("real_map_float", absf(m_rest) < 0.12 and m.speed > 5.0 and m.in_water and m.grounded == 0.0,
		"waterline offset=%.3f m, %.1f m/s after 6 s at half throttle, at %s" % [m_rest, m.speed, m.global_position.snapped(Vector3.ONE * 0.1)])

	print("TEST boat %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)
