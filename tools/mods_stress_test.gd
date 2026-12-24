extends SceneTree
## Headless stress test of the car mods (plan 2.1 risks: short stiff suspension on steep roads, runaway
## nitrous, bad numbers):
##   godot --headless --path . --fixed-fps 120 --script res://tools/mods_stress_test.gd
## 1. Hill: a 16% climb and descent (steeper than any road in the map's grade check) with 20 mm ripples, a
##    60 mm pothole edge, a 75 mm hump on the top and 8 m grade changes. Seven cars, each standard and on the
##    lowest ride setting, climb at 30 mph, stop on the descent, then run it again at up to 50 mph. The
##    lowered car must stay finite, upright, on the road and unwrecked, and stand still on the slope.
## 2. Runaway: the lightest and the fastest car with everything fitted, a 150 kW shot and a 60 s bottle held
##    for 60 s: every read-out stays finite and the speed stays under what the power can give.
## 3. Refits in mid-flow, a frozen car, a driverless car: the flame goes out, nothing leaks, nothing is NaN.
## 4. Boost model fed rubbish (NaN, infinities, huge and zero steps): outputs stay finite and in range.
## 5. Save round trip of 300 random mod states through JSON, and of rubbish dictionaries.
## 6. Traffic cars are not Cars and carry no mod state; a standard Car has no boost model and no rays.
## Prints the measured numbers and "TEST mods_stress PASS/FAIL (n failed)".

const Spec = preload("res://scripts/vehicle_spec.gd")
const Mods = preload("res://scripts/vehicle_mods.gd")
const BoostModel = preload("res://scripts/boost.gd")

const MPH := 0.44704
const GRADE := 0.16
const BLEND := 8.0
const UP0 := 40.0          # the climb starts
const UP1 := 190.0         # the top
const DN0 := 250.0         # the descent starts
const DN1 := 400.0
const HUMP_Z := 220.0
const HILL_STYLES := ["civic", "hatch", "van", "wedge", "mini", "pickup", "tuner"]
const LANE := 9.0

var failed := 0
var checks := 0
var pending := 0
var dt := 1.0 / 120.0
var hill := {}
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	dt = 1.0 / float(Engine.physics_ticks_per_second)
	rng.seed = 2101
	_watchdog()
	_run.call_deferred()


func _watchdog() -> void:
	await create_timer(900.0, true, true, true).timeout
	print("TEST mods_stress FAIL (timed out)")
	quit(2)


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _mods(d: Dictionary) -> Mods:
	return Mods.from_dict(d) as Mods


func _run() -> void:
	_test_boost_rubbish()
	_test_dicts()
	_test_traffic()
	_build_hill()
	pending = HILL_STYLES.size() * 2 + 4
	var lane := 0
	for style in HILL_STYLES:
		_hill_run(String(style), false, lane)
		_hill_run(String(style), true, lane + 1)
		lane += 2
	_runaway("mini", 0)
	_runaway("wedge", 1)
	_refits(2)
	_frozen(3)
	while pending > 0:
		await physics_frame
	_report_hill()
	print("TEST mods_stress %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)


# ---------- 4. boost model fed rubbish ----------

func _boost_ok(b: BoostModel) -> bool:
	var full := BoostModel.max_psi(b.stage)
	return is_finite(b.psi) and b.psi >= 0.0 and b.psi <= full + 0.001 and is_finite(b.mul) and b.mul > 0.4 \
		and b.mul <= BoostModel.peak_mul(b.stage) + 0.001 and is_finite(b.heat) and b.heat >= 0.0 and b.heat <= 1.0 \
		and is_finite(b.nos_remaining) and b.nos_remaining >= 0.0 and b.nos_remaining <= b.nos_capacity \
		and is_finite(b.nos_w) and b.nos_w >= 0.0 and b.nos_w <= b.nos_shot_w and is_finite(b.whistle_level)


func _test_boost_rubbish() -> void:
	print("-- boost model fed rubbish")
	var odd := [NAN, INF, -INF, -5.0, 0.0, 1.0e30, 0.5, 1.0, 3.0]
	var bad := 0
	var steps := 0
	for stage in 4:
		for hot in [false, true]:
			var b := BoostModel.new()
			b.setup(stage, hot, 20.0, 20.0, 150.0)
			for i in 20000:
				var r: float = odd[rng.randi() % odd.size()] if rng.randf() < 0.3 else rng.randf()
				var th: float = odd[rng.randi() % odd.size()] if rng.randf() < 0.3 else rng.randf()
				var step: float = odd[rng.randi() % odd.size()] if rng.randf() < 0.2 else dt
				b.step(r, th, rng.randf() < 0.5, step)
				steps += 1
				if not _boost_ok(b):
					bad += 1
				if b.nos_remaining <= 0.0 and rng.randf() < 0.01:
					b.nos_refill()
	_check(bad == 0, "%d steps with NaN, infinite, negative and huge inputs: every output finite and in range (%d bad)" % [steps, bad])
	var z := BoostModel.new()
	z.setup(-4, true, -3.0, NAN, -9.0)
	z.step(1.0, 1.0, true, dt)
	_check(_boost_ok(z) and z.nos_w == 0.0 and z.mul == 1.0, "setup() with rubbish gives a model that does nothing")
	# a pad trigger let go over several ticks still blows off, once
	var b2 := BoostModel.new()
	b2.setup(2, false, 0.0, 0.0, 0.0)
	var ev := {"n": 0, "s": 0.0}
	b2.blow_off.connect(func(s: float) -> void:
		ev.n += 1
		ev.s = s)
	for i in 360:
		b2.step(0.9, 1.0, false, dt)
	for i in 10:
		b2.step(0.9, 1.0 - float(i + 1) / 10.0, false, dt)      # 83 ms release
	for i in 120:
		b2.step(0.6, 0.0, false, dt)
	_check(ev.n == 1 and ev.s > 0.35, "a trigger released over 10 ticks gives one blow-off (strength %.2f, %d sent)" % [ev.s, ev.n])
	for i in 360:
		b2.step(0.9, 0.25, false, dt)
	for i in 60:
		b2.step(0.9, 0.0, false, dt)
	_check(ev.n == 1, "lifting from a light throttle gives none")


# ---------- 5. save round trip ----------

func _test_dicts() -> void:
	print("-- save round trip")
	var diff := 0
	var worst := 0.0
	for i in 300:
		var m := Mods.new()
		m.ride_height_offset = snappedf(rng.randf_range(-0.18, 0.05), 0.005)
		m.turbo_stage = rng.randi_range(0, 3)
		m.nos_capacity = float(Mods.NOS_BOTTLES[rng.randi() % 4])
		m.nos_remaining = rng.randf() * m.nos_capacity
		m.nos_shot_kw = float(Mods.NOS_SHOTS[rng.randi() % 3])
		m.tyres = rng.randi_range(0, 3)
		m.brakes = rng.randi_range(0, 3)
		m.exhaust = rng.randi_range(0, 3)
		m.remap = rng.randi_range(0, 2)
		var d := m.to_dict()
		var back: Variant = JSON.parse_string(JSON.stringify({"cars": [{"mods": d}]}))
		var m2 := _mods(back.cars[0].mods)
		var d2 := m2.to_dict()
		var m3 := _mods(JSON.parse_string(JSON.stringify(d2)))
		# JSON text rounds the last digits of a float, so the bottle level may come back a hair different
		# (far under a millisecond of gas); the whole numbers are exact and a second trip changes nothing more
		var same := m3.to_dict() == d2 and typeof(d2.turbo) == TYPE_INT and typeof(d2.remap) == TYPE_INT
		for k in d:
			same = same and (absf(float(d2[k]) - float(d[k])) < 0.0005 if d[k] is float else d2[k] == d[k])
			worst = maxf(worst, absf(float(d2[k]) - float(d[k])))
		if not same:
			diff += 1
			if diff == 1:
				print("     first difference: %s -> %s" % [d, d2])
	_check(diff == 0, "300 random states: to_dict -> JSON -> from_dict gives the same state, and again unchanged (%d differ; JSON rounds the bottle level by at most %.9f s)" % [diff, worst])
	var junk := [
		{"ride": NAN, "turbo": INF, "nos_cap": -INF, "nos_left": NAN, "nos_shot": NAN, "tyres": NAN, "brakes": -INF, "exhaust": 1.0e300, "remap": -1.0e300},
		{"ride": "low", "turbo": [3], "nos_cap": {"a": 1}, "nos_left": null, "nos_shot": true, "tyres": "3", "brakes": Vector2.ONE, "exhaust": null, "remap": false},
		{"ride": 9.0e9, "turbo": -7, "nos_cap": 1.0e12, "nos_left": 1.0e12, "nos_shot": -4.0, "tyres": 99, "brakes": -99, "exhaust": 3.9, "remap": 2.0000001},
		{},
	]
	var ok := true
	var sp: Resource = Spec.for_style("civic")
	for j in junk:
		var m := _mods(j)
		for v in m.to_dict().values():
			ok = ok and is_finite(float(v))
		ok = ok and m.ride_height_offset >= Mods.RIDE_MIN and m.ride_height_offset <= Mods.RIDE_MAX and m.turbo_stage >= 0 and m.turbo_stage <= 3 \
			and m.nos_capacity >= 0.0 and m.nos_capacity <= 60.0 and m.nos_remaining >= 0.0 and m.nos_remaining <= m.nos_capacity \
			and m.tyres >= 0 and m.tyres <= 3 and m.brakes >= 0 and m.brakes <= 3 and m.exhaust >= 0 and m.exhaust <= 3 and m.remap >= 0 and m.remap <= 2
		ok = ok and is_finite(m.drop(sp)) and is_finite(m.top_speed(sp)) and is_finite(m.peak_power_kw(sp)) and is_finite(m.stiffness_mul(sp))
	_check(ok, "rubbish dictionaries (NaN, infinities, strings, arrays, nulls, huge numbers) load as finite, in-range states")
	var direct := Mods.new()
	direct.ride_height_offset = NAN
	direct.nos_capacity = INF
	direct.nos_remaining = NAN
	direct.nos_shot_kw = -INF
	direct.sanitise()
	_check(is_finite(direct.ride_height_offset) and is_finite(direct.nos_capacity) and is_finite(direct.nos_remaining) and is_finite(direct.nos_shot_kw) and direct.nos_remaining <= direct.nos_capacity,
		"sanitise() removes NaN and infinities set on the state directly")
	# every spec file is inside make_safe()'s limits (so it changes nothing), and a broken one is made drivable
	var changed := PackedStringArray()
	for style in CarModel.STYLES:
		var path := "res://data/cars/%s.tres" % style
		if not ResourceLoader.exists(path):
			continue
		var a: Resource = (load(path) as Resource).duplicate()
		var before := _props(a)
		a.make_safe()
		if _props(a) != before:
			changed.append(String(style))
	_check(changed.is_empty(), "make_safe() changes no shipped spec %s" % [changed])
	var broken: Resource = (Spec.for_style("civic") as Resource).duplicate()
	broken.gear_tops = PackedFloat32Array()
	broken.redline_rpm = 0.0
	broken.top_speed = 0.0
	broken.mass = 0.0
	broken.make_safe()
	_check(broken.gear_tops.size() == 5 and broken.redline_rpm > broken.idle_rpm and is_finite(broken.drag_c()) and broken.mass > 0.0, "a spec with no gears, no redline, no top speed and no mass is made safe")


func _props(r: Resource) -> Dictionary:
	var d := {}
	for p in r.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_STORAGE and int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			d[p.name] = r.get(p.name)
	return d


# ---------- 6. traffic ----------

func _test_traffic() -> void:
	print("-- traffic and standard cars")
	var ts: GDScript = load("res://scripts/traffic_car.gd")
	var names := PackedStringArray()
	for p in ts.get_script_property_list():
		names.append(String(p.name))
	var src := ts.source_code + (load("res://scripts/traffic.gd") as GDScript).source_code
	_check(ts.get_instance_base_type() != &"VehicleBody3D" and not names.has("mods") and not names.has("boost") and not names.has("spec"),
		"TrafficCar is not a Car (%s) and has no mods, boost or spec" % ts.get_instance_base_type())
	_check(not src.contains("vehicle_mods") and not src.contains("vehicle_spec") and not src.contains("boost.gd") and not src.contains("set_mods"),
		"traffic.gd and traffic_car.gd never load the spec, mod or boost scripts")
	var car := Car.new()
	car.auto_input = true
	root.add_child(car)
	var kids := car.get_child_count()
	_check(car.mods == null and car.boost == null and car._scrape_rays.is_empty(), "a standard Car has no mod state, no boost model and no scrape rays")
	car.set_mods(_mods({}))
	_check(car.boost == null and car._scrape_rays.is_empty() and car.get_child_count() == kids, "an empty mod state adds none either")
	car.set_mods(_mods({"ride": -0.18, "turbo": 3, "nos_cap": 14.0, "nos_left": 14.0}))
	_check(car.boost != null and car._scrape_rays.size() == 5, "a full set adds the boost model and five rays")
	car.set_mods(null)
	_check(car.boost == null and car._scrape_rays.is_empty() and car.wheels.size() == 4, "set_mods(null) takes them away again")
	car.queue_free()


# ---------- 1. the hill ----------

func _h(z: float) -> float:
	var y := 0.0
	# climb, top, descent, with BLEND m parabolic grade changes
	y = _ramp(z, UP0, UP1) - _ramp(z, DN0, DN1)
	# ripples on both slopes, a pothole edge on the climb, a hump on the top
	if (z > 90.0 and z < 140.0) or (z > 300.0 and z < 350.0):
		y += 0.02 * sin(TAU * z / 1.1)
	if z > 150.0 and z < 151.2:
		y -= 0.06
	var u := (z - HUMP_Z) / 3.7
	if absf(u) < 0.5:
		y += 0.075 * pow(cos(PI * u), 2.0)
	return y


## Height gained along a slope of GRADE from a to b, eased in and out over BLEND m.
func _ramp(z: float, a: float, b: float) -> float:
	var s := clampf(z, a, b) - a
	var l := b - a
	var y := GRADE * s
	if s < BLEND:
		y = GRADE * s * s / (2.0 * BLEND)
	else:
		y = GRADE * (s - BLEND * 0.5)
	if s > l - BLEND:
		var e := s - (l - BLEND)
		y -= GRADE * e * e / (2.0 * BLEND)
	return y


func _build_hill() -> void:
	var x0 := -30.0
	var x1 := float(HILL_STYLES.size() * 2 + 4) * LANE + 30.0
	var faces := PackedVector3Array()
	var z := -40.0
	while z < 520.0:
		var zb := z + 0.2
		var a0 := Vector3(x0, _h(z), z)
		var a1 := Vector3(x1, _h(z), z)
		var b0 := Vector3(x0, _h(zb), zb)
		var b1 := Vector3(x1, _h(zb), zb)
		faces.append_array(PackedVector3Array([a0, b0, a1, a1, b0, b1]))
		z = zb
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body)


func _new_car(style: String, mods: Mods, x: float, z: float) -> Car:
	var car := Car.new()
	car.style = style
	car.auto_input = true
	root.add_child(car)
	if mods != null:
		car.set_mods(mods)
	car.place(Vector3(x, _h(z) + 0.4, z), Vector3(0, 0, 1))
	return car


## Height of the car's origin above the road under it.
func _above(car: Car) -> float:
	return car.global_position.y - _h(car.global_position.z)


func _hill_run(style: String, low: bool, lane: int) -> void:
	var r := {"finite": true, "up": 1.0, "hi": -INF, "lo": INF, "scrapes": 0, "deep": 0.0}
	var x := float(lane) * LANE
	var car := _new_car(style, _mods({"ride": -0.18}) if low else null, x, 5.0)
	car.scraped.connect(func(_p: Vector3, _s: float, depth: float) -> void:
		r.scrapes += 1
		r.deep = maxf(r.deep, depth))
	for i in 360:
		await physics_frame
	var rest := _above(car)
	r["drop"] = car.ride_drop
	for pass_no in 2:
		var target := (30.0 if pass_no == 0 else 50.0) * MPH
		var stopped := pass_no == 1
		var t := 0.0
		while car.global_position.z < DN1 + 40.0 and t < 150.0:
			await physics_frame
			t += dt
			var v := car.linear_velocity.length()
			var want := target
			if not stopped and car.global_position.z > 320.0:
				want = 0.0
			car.throttle_in = clampf((want - v) * 0.5, 0.0, 1.0)
			car.brake_in = clampf((v - want - 1.0) * 0.5, 0.0, 1.0) if want > 0.0 else 1.0
			car.steer_in = clampf(-(car.global_position.x - x) * 0.05 - car.linear_velocity.x * 0.05, -0.3, 0.3)
			r.finite = r.finite and car.global_transform.is_finite() and car.linear_velocity.is_finite() and is_finite(car.rpm)
			if not r.finite:
				car.freeze = true
				break
			r.up = minf(r.up, car.global_transform.basis.y.y)
			var a := _above(car) - rest
			r.hi = maxf(r.hi, a)
			r.lo = minf(r.lo, a)
			if not stopped and want == 0.0 and v < 0.05:
				# standing on the 16% descent, on the foot brake: is the short suspension quiet?
				var buzz := 0.0
				for i in 120:
					await physics_frame          # the nose comes back up after the stop
				var z_from := car.global_position.z
				for i in 360:
					await physics_frame
					var n := car.global_transform.basis.y
					buzz = maxf(buzz, maxf(absf(car.linear_velocity.dot(n)), car.angular_velocity.length() * 0.5))
				r["buzz"] = buzz
				r["creep"] = (car.global_position.z - z_from) / 3.0
				stopped = true
				car.brake_in = 0.0
		r["t%d" % pass_no] = t
		r["dmg%d" % pass_no] = car.damage
		r["wrecked%d" % pass_no] = car.wrecked
		if pass_no == 0:
			car.place(Vector3(x, _h(5.0) + 0.4, 5.0), Vector3(0, 0, 1))
			for i in 240:
				await physics_frame
	hill["%s %s" % [style, "low" if low else "std"]] = r
	car.queue_free()
	pending -= 1


func _report_hill() -> void:
	print("-- hill: 16% up and down, ripples, pothole edge, hump (30 mph, then up to 50 mph)")
	for style in HILL_STYLES:
		var s: Dictionary = hill["%s std" % style]
		var l: Dictionary = hill["%s low" % style]
		print("     %-7s lowered %.3f m: upright %.3f (standard %.3f), body travel %+.0f / %+.0f mm (standard %+.0f / %+.0f), standing on the slope %.4f m/s (standard %.4f), creep %.1f mm/s (standard %.1f), %d scrapes deepest %.0f mm, damage %.1f then %.1f (standard %.1f then %.1f)" % [
			style, l.drop, l.up, s.up, l.lo * 1000.0, l.hi * 1000.0, s.lo * 1000.0, s.hi * 1000.0, l.get("buzz", -1.0), s.get("buzz", -1.0),
			float(l.get("creep", 0.0)) * 1000.0, float(s.get("creep", 0.0)) * 1000.0, l.scrapes, l.deep * 1000.0, l.dmg0, l.dmg1, s.dmg0, s.dmg1])
		_check(l.finite and s.finite and l.t0 < 149.0 and l.t1 < 149.0, "%s lowered: finite and finishes both runs (%.0f s, %.0f s)" % [style, l.t0, l.t1])
		_check(l.up > 0.95 and l.up > s.up - 0.02, "%s lowered: stays upright (%.3f)" % [style, l.up])
		_check(l.has("buzz") and s.has("buzz") and float(l.buzz) < maxf(0.02, float(s.buzz) * 1.25), "%s lowered: stands as quietly on the slope as the standard car (%.4f against %.4f m/s)" % [style, l.get("buzz", -1.0), s.get("buzz", -1.0)])
		_check(l.hi < maxf(s.hi, 0.0) + 0.06 and l.lo > -0.12, "%s lowered: no bouncing (body %+.0f / %+.0f mm about its rest height)" % [style, l.lo * 1000.0, l.hi * 1000.0])
		_check(not l.wrecked0 and not l.wrecked1 and l.dmg0 < float(s.dmg0) + 5.0, "%s lowered: the 30 mph run is scrapes at most, not a wreck (damage %.1f, standard %.1f)" % [style, l.dmg0, s.dmg0])
		_check(not s.wrecked0 and not s.wrecked1 and s.scrapes == 0, "%s standard: no scrape rays, not wrecked" % style)


# ---------- 2. runaway ----------

func _runaway(style: String, lane: int) -> void:
	var m := _mods({"ride": -0.18, "turbo": 3, "nos_cap": 60.0, "nos_left": 60.0, "nos_shot": 150.0, "tyres": 3, "brakes": 3, "exhaust": 3, "remap": 2})
	var car := _new_car(style, m, -1000.0 - float(lane) * 300.0, -20000.0)
	# its own flat ground far from the hill
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 40000.0)
	cs.shape = box
	ground.add_child(cs)
	root.add_child(ground)
	ground.global_position = Vector3(car.global_position.x, -0.5, 0.0)
	car.place(Vector3(car.global_position.x, 0.4, -19000.0), Vector3(0, 0, 1))
	for i in 240:
		await physics_frame
	var sp := car.spec
	var x0 := car.global_position.x
	# what the power can give: the engine at full boost plus the gas, against the standard car's drag
	var bound := pow((sp.power_w() * m.peak_power_mul() + 150000.0) / sp.drag_c(), 1.0 / 3.0)
	var ok := true
	var vmax := 0.0
	var amax := 0.0
	var spin := 0.0
	var prev := 0.0
	var t := 0.0
	var tick := 0
	var trace := PackedStringArray()
	car.throttle_in = 1.0
	car.nos_in = true
	while t < 75.0:
		await physics_frame
		t += dt
		# a weave, held to its lane
		car.steer_in = clampf(0.03 * sin(t * 1.3) - (car.global_position.x - x0) * 0.01 - car.linear_velocity.x * 0.03, -0.2, 0.2)
		var v := car.linear_velocity.length()
		ok = ok and car.global_transform.is_finite() and car.linear_velocity.is_finite() and car.angular_velocity.is_finite() \
			and is_finite(car.rpm) and car.rpm <= sp.redline_rpm + 1.0 and is_finite(car.boost_psi) and is_finite(car.heat) \
			and is_finite(car.nos_fraction) and car.nos_fraction >= 0.0 and car.nos_fraction <= 1.0 and is_finite(car.wheelspin)
		if not ok or car.global_transform.basis.y.y < 0.5:
			ok = false
			print("     %s went wrong at %.2f s; the last seconds:" % [style, t])
			for line in trace:
				print("       ", line)
			car.freeze = true
			break
		vmax = maxf(vmax, v)
		if t > 0.5:
			amax = maxf(amax, (v - prev) / dt)
		prev = v
		spin = maxf(spin, car.wheelspin)
		tick += 1
		if tick % 12 == 0:
			trace.append("t %.2f v %.1f y %.3f up %.3f pitch %.1f deg, %d wheels down, scrapes %d, damage %.1f, gear %d" % [t, v, car.global_position.y, car.global_transform.basis.y.y,
				rad_to_deg(asin(clampf(car.global_transform.basis.z.y, -1.0, 1.0))), car.wheels.filter(func(w: VehicleWheel3D) -> bool: return w.is_in_contact()).size(), car.scrape_count, car.damage, car.gear])
			if trace.size() > 30:
				trace.remove_at(0)
	print("-- runaway %s: stage 3, remap, exhaust, 150 kW shot held for a 60 s bottle: top %.1f m/s (%.0f mph), bound from the power %.1f m/s, hardest pull %.1f m/s2, wheelspin %.2f, bottle left %.2f, upright %.3f" % [
		style, vmax, vmax / MPH, bound, amax, spin, car.nos_fraction, car.global_transform.basis.y.y])
	_check(ok, "%s: position, speed, rpm, boost, heat and bottle stay finite and in range for 75 s" % style)
	_check(vmax < bound * 1.01 and amax < sp.launch_a + Car.NOS_LAUNCH_A + 2.0, "%s: no runaway (top %.1f under %.1f m/s, pull %.1f under %.1f m/s2)" % [style, vmax, bound, amax, sp.launch_a + Car.NOS_LAUNCH_A + 2.0])
	_check(car.nos_fraction == 0.0 and not car.nos_active and m.nos_remaining == 0.0 and car.global_transform.basis.y.y > 0.95, "%s: the bottle is empty, the gas is off, the car is on its wheels" % style)
	# after the bottle the speed settles back under the engine's own top speed
	car.nos_in = false
	t = 0.0
	while ok and t < 40.0:
		await physics_frame
		t += dt
		car.steer_in = clampf(-(car.global_position.x - x0) * 0.01 - car.linear_velocity.x * 0.03, -0.2, 0.2)
	var settle := car.linear_velocity.length()
	_check(settle <= m.top_speed(sp) * 1.01 and is_finite(settle), "%s: back to %.1f m/s without the gas (mods say top %.1f)" % [style, settle, m.top_speed(sp)])
	car.queue_free()
	ground.queue_free()
	pending -= 1


# ---------- 3. refits in mid-flow, a frozen car, a driverless car ----------

func _flat(x: float) -> StaticBody3D:
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 40000.0)
	cs.shape = box
	ground.add_child(cs)
	root.add_child(ground)
	ground.global_position = Vector3(x, -0.5, 0.0)
	return ground


func _refits(lane: int) -> void:
	var x := -1000.0 - float(lane) * 300.0
	var ground := _flat(x)
	var car := _new_car("tuner", null, x, -19000.0)
	car.place(Vector3(x, 0.4, -19000.0), Vector3(0, 0, 1))
	var ev := {"on": 0, "off": 0, "lit": false, "hot": false, "whistle": 0.0}
	car.nos_flame.connect(func(on: bool) -> void:
		ev.lit = on
		if on:
			ev.on += 1
		else:
			ev.off += 1)
	car.overheated.connect(func(on: bool) -> void: ev.hot = on)
	car.turbo_whistle.connect(func(l: float) -> void: ev.whistle = l)
	for i in 120:
		await physics_frame
	var kids0 := -1
	var ok := true
	var leaks := 0
	var fits := 0
	var t := 0.0
	var next := 0.0
	car.throttle_in = 1.0
	car.nos_in = true
	while t < 40.0:
		await physics_frame
		t += dt
		ok = ok and car.global_transform.is_finite() and car.linear_velocity.is_finite() and is_finite(car.rpm) and car.wheels.size() == 4
		if not ok:
			break
		if t >= next:
			next = t + rng.randf_range(0.05, 0.6)
			fits += 1
			if rng.randf() < 0.15:
				car.set_mods(null)
				if ev.lit or car.nos_active or car.boost_psi != 0.0 or ev.whistle != 0.0 or ev.hot:
					leaks += 1
			else:
				car.set_mods(_mods({"ride": rng.randf_range(-0.18, 0.05), "turbo": rng.randi_range(0, 3), "nos_cap": [0.0, 8.0, 20.0][rng.randi() % 3],
					"nos_left": rng.randf_range(0.0, 20.0), "nos_shot": 75.0, "tyres": rng.randi_range(0, 3), "exhaust": rng.randi_range(0, 3), "remap": rng.randi_range(0, 2)}))
				if not car.mods.has_nos() and ev.lit:
					leaks += 1
	car.set_mods(null)
	for i in 30:
		await physics_frame        # freed nodes go at the end of the frame
	kids0 = car.get_child_count()
	var std := Car.new()
	std.style = "tuner"
	std.auto_input = true
	root.add_child(std)
	var want_kids := std.get_child_count()
	std.queue_free()
	print("-- refits: %d changes of mods in 40 s flat out on the gas: flame on %d, off %d, speed %.1f m/s, upright %.3f, children %d (a new standard car %d)" % [
		fits, ev.on, ev.off, car.linear_velocity.length(), car.global_transform.basis.y.y, kids0, want_kids])
	_check(ok and car.global_transform.basis.y.y > 0.95 and not car.wrecked, "refitting at speed never breaks the car (finite, four wheels, upright)")
	_check(leaks == 0 and not ev.lit and ev.on == ev.off and ev.on > 3, "every flame that was lit was put out (on %d, off %d, %d left on)" % [ev.on, ev.off, leaks])
	_check(kids0 == want_kids, "no wheels, rays or parts are left behind (%d children, a new car has %d)" % [kids0, want_kids])
	# set_style in mid-flow: standard again, flame out
	car.set_mods(_mods({"turbo": 2, "nos_cap": 20.0, "nos_left": 20.0}))
	for i in 60:
		await physics_frame
	var lit_before: bool = ev.lit
	car.set_style("coupe")
	_check(lit_before and not ev.lit and car.mods == null and car.boost == null and not car.nos_active, "set_style() on the gas: standard car, flame out")
	# a driverless car does not use the gas
	var m := _mods({"turbo": 3, "nos_cap": 8.0, "nos_left": 8.0})
	car.set_mods(m)
	car.driver_present = false
	car.nos_in = true
	car.throttle_in = 1.0
	for i in 240:
		await physics_frame
	_check(m.nos_remaining == 8.0 and not car.nos_active and car.boost_psi < 0.01, "a car with nobody in it uses no gas and makes no boost")
	car.queue_free()
	ground.queue_free()
	pending -= 1


func _frozen(lane: int) -> void:
	var x := -1000.0 - float(lane) * 300.0
	var ground := _flat(x)
	var m := _mods({"turbo": 2, "nos_cap": 14.0, "nos_left": 14.0})
	var car := _new_car("civic", m, x, -19000.0)
	car.place(Vector3(x, 0.4, -19000.0), Vector3(0, 0, 1))
	var ev := {"lit": false}
	car.nos_flame.connect(func(on: bool) -> void: ev.lit = on)
	for i in 120:
		await physics_frame
	car.throttle_in = 1.0
	car.nos_in = true
	for i in 600:
		await physics_frame
	var lit_before: bool = ev.lit
	var psi_before := car.boost_psi
	car.freeze = true
	for i in 120:
		await physics_frame
	var left := m.nos_remaining
	for i in 240:
		await physics_frame
	_check(lit_before and psi_before > 5.0 and not ev.lit and not car.nos_active and car.boost_psi < 0.1 and m.nos_remaining == left,
		"freezing the car on the gas (a menu): flame out, boost gone (%.1f to %.2f psi), bottle stops draining at %.2f s" % [psi_before, car.boost_psi, left])
	car.freeze = false
	for i in 120:
		await physics_frame
	_check(ev.lit and car.linear_velocity.is_finite(), "released with the button still held: the gas flows again")
	# a lowered ride fitted to a standing car: the body drops onto its springs without scrape damage
	car.nos_in = false
	car.throttle_in = 0.0
	car.brake_in = 1.0
	var t := 0.0
	while car.linear_velocity.length() > 0.05 and t < 60.0:
		await physics_frame
		t += dt
	car.repair()
	car.set_mods(_mods({"ride": -0.18}))
	for i in 360:
		await physics_frame
	_check(car.damage == 0.0 and car.scrape_count == 0, "fitting the lowest ride to a standing car does no damage (%.3f, %d scrapes)" % [car.damage, car.scrape_count])
	car.queue_free()
	ground.queue_free()
	pending -= 1
