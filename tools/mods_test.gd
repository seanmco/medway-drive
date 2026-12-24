extends SceneTree
## Headless test of the car mods (plan 2.1, acceptance tests 2 to 4 and the save round trip):
##   godot --headless --path . --fixed-fps 120 --script res://tools/mods_test.gd
## Real Cars (scripts/car.gd) on flat, empty ground, each in its own lane, with a 75 mm x 3.7 m round-top
## speed hump across all the lanes:
##   ride height: the body really comes down by what the mod state says, rolls less in a set corner (full lock
##     at 45 mph), stays steady at rest, and at 20 mph scrapes the hump only when slammed (with damage);
##   turbo: each stage has more power (30-70 mph, top speed) and more lag (time to full boost), stage 3 on a
##     small engine overheats and cuts power until the driver backs off, a big engine does not;
##   nitrous: quicker 30-70, spins the tyres off the line, the bottle empties in its set time, refill;
##   tyres, brakes, exhaust and remap do what they say; FWD and AWD specs drive;
##   the mod Dictionary survives to_dict / JSON / from_dict, and a fitted car reports the bottle as it drains.
## Prints the measured numbers and "TEST mods PASS/FAIL (n failed)".

const Spec = preload("res://scripts/vehicle_spec.gd")
const Mods = preload("res://scripts/vehicle_mods.gd")
const BoostModel = preload("res://scripts/boost.gd")

const MPH := 0.44704
const STYLE := "civic"
const HUMP_H := 0.075
const HUMP_L := 3.7
const HUMP_Z := -260.0
const LANE := 400.0

var failed := 0
var checks := 0
var res := {}
var pending := 0
var dt := 1.0 / 120.0
var _events := {}


func _initialize() -> void:
	dt = 1.0 / float(Engine.physics_ticks_per_second)
	_watchdog()
	_run.call_deferred()


func _watchdog() -> void:
	await create_timer(900.0, true, true, true).timeout
	print("TEST mods FAIL (timed out)")
	quit(2)


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _mods(d: Dictionary) -> Mods:
	return Mods.from_dict(d) as Mods


func _run() -> void:
	_test_dict()
	_test_boost_unit()
	_build_world()
	var runs := {
		"stock": null,
		"stock_state": _mods({}),
		"slammed": _mods({"ride": -0.18}),
		"raised": _mods({"ride": 0.05}),
		"turbo1": _mods({"turbo": 1}),
		"turbo2": _mods({"turbo": 2}),
		"turbo3": _mods({"turbo": 3}),
		"nos": _mods({"nos_cap": 14.0, "nos_left": 14.0, "nos_shot": 55.0}),
		"parts": _mods({"tyres": 3, "brakes": 3, "exhaust": 3, "remap": 2}),
		"fwd": null,
		"awd": null,
		"big_turbo3": _mods({"turbo": 3}),
		"slammed_van": _mods({"ride": -0.18}),
	}
	pending = runs.size()
	var lane := 0
	for tag in runs:
		_drive(String(tag), runs[tag], lane)
		lane += 1
	while pending > 0:
		await physics_frame
	_report()
	await _held(float(lane) * LANE)
	print("TEST mods %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)


# ---------- held still behind a menu ----------

## The tuning menu, the lock-up and the scenes hold the car with the brake and the handbrake both on. Full brake at
## a standstill also means "reverse", which used to back the car away behind the open menu.
func _held(x: float) -> void:
	print("-- held on the brake and handbrake")
	var c := Car.new()
	c.auto_input = true
	c.set_style(STYLE)
	root.add_child(c)
	c.place(Vector3(x, 0.4, 0.0), Vector3(0, 0, -1))
	c.brake_in = 1.0
	c.handbrake = true
	for i in 120:
		await physics_frame
	var from := c.global_position
	for i in 360:
		await physics_frame
	_check(c.global_position.distance_to(from) < 0.05, "it stays put for 3 s (moved %.3f m)" % c.global_position.distance_to(from))
	c.handbrake = false
	c.brake_in = 0.0
	for i in 12:
		await physics_frame
	c.brake_in = 1.0
	for i in 240:
		await physics_frame
	_check(c.linear_velocity.dot(c.fwd()) < -1.0, "handbrake off, pedal lifted and pressed again: it backs up (%.1f m/s)" % c.linear_velocity.dot(c.fwd()))
	c.handbrake = true
	for i in 30:
		await physics_frame
	c.handbrake = false
	for i in 150:
		await physics_frame
	_check(c.linear_velocity.dot(c.fwd()) < -1.0, "a dab of the handbrake while backing up: it goes on backing up (%.1f m/s)" % c.linear_velocity.dot(c.fwd()))
	c.queue_free()


# ---------- the mod Dictionary ----------

func _test_dict() -> void:
	print("-- save round trip")
	var m := Mods.new()
	m.ride_height_offset = -0.12
	m.turbo_stage = 2
	m.nos_capacity = 14.0
	m.nos_remaining = 6.25
	m.nos_shot_kw = 75.0
	m.tyres = 3
	m.brakes = 1
	m.exhaust = 2
	m.remap = 1
	var d := m.to_dict()
	var text := JSON.stringify({"garage": {"cars": [{"style": "civic", "mods": d}]}})
	var back: Dictionary = JSON.parse_string(text).garage.cars[0].mods
	var m2 := _mods(back)
	_check(m2.to_dict() == d, "to_dict -> JSON -> from_dict gives the same state: %s" % [m2.to_dict()])
	_check(m2.turbo_stage == 2 and typeof(m2.turbo_stage) == TYPE_INT and is_equal_approx(m2.nos_remaining, 6.25), "types and values survive JSON's floats")
	_check(not m2.is_stock() and Mods.new().is_stock() and _mods({}).is_stock(), "is_stock")
	var bad := _mods({"ride": -3.0, "turbo": 9, "nos_cap": 10.0, "nos_left": 99.0, "tyres": "x", "remap": 7, "junk": 1})
	_check(bad.ride_height_offset == Mods.RIDE_MIN and bad.turbo_stage == 3 and bad.nos_remaining == 10.0 and bad.tyres == 0 and bad.remap == 2,
		"out-of-range and wrong-typed values are clamped or dropped")
	var sp: Resource = Spec.for_style(STYLE)
	print("     %s: clearance %.3f m, slammed drop %.3f m (asked 0.180), camber %.2f deg, springs x%.2f, dampers x%.2f" % [
		STYLE, sp.ground_clearance(), bad.drop(sp), bad.camber_deg(sp), bad.stiffness_mul(sp), bad.damping_mul(sp)])
	_check(bad.drop(sp) > 0.03 and sp.ground_clearance() - bad.drop(sp) >= Mods.MIN_CLEARANCE - 0.0001, "a slammed car keeps %.0f mm under its sills" % (Mods.MIN_CLEARANCE * 1000.0))
	_check(bad.camber_deg(sp) < 0.0 and _mods({"ride": 0.05}).camber_deg(sp) == 0.0, "negative camber only when lowered")
	_check(is_equal_approx(m.peak_power_kw(sp), sp.power_kw * 1.02 * 1.06 * BoostModel.peak_mul(2)), "rolling-road power: %.0f kW standard, %.0f kW with these parts" % [sp.power_kw, m.peak_power_kw(sp)])


# ---------- boost.gd on its own ----------

func _spool(stage: int) -> float:
	var b := BoostModel.new()
	b.setup(stage, false, 0.0, 0.0, 0.0)
	var t := 0.0
	while b.psi < 0.95 * BoostModel.max_psi(stage) and t < 20.0:
		b.step(1.0, 1.0, false, dt)
		t += dt
	return t


func _test_boost_unit() -> void:
	print("-- boost model")
	var prev_t := 0.0
	var prev_mul := 1.0
	for stage in [1, 2, 3]:
		var t := _spool(stage)
		print("     stage %d: full boost %.0f psi, %.2f s to 95%% at full revs, power x%.2f on boost, x%.2f off boost" % [
			stage, BoostModel.max_psi(stage), t, BoostModel.peak_mul(stage), float(BoostModel.OFF_BOOST[stage])])
		_check(t > prev_t + 0.2 and BoostModel.peak_mul(stage) > prev_mul + 0.1, "stage %d: more lag and more power than stage %d" % [stage, stage - 1])
		_check(absf(t - BoostModel.spool_time(stage)) < 0.1, "stage %d: spool_time() says %.2f s" % [stage, BoostModel.spool_time(stage)])
		prev_t = t
		prev_mul = BoostModel.peak_mul(stage)
	# blow-off and whistle
	var b := BoostModel.new()
	b.setup(2, false, 0.0, 0.0, 0.0)
	var ev := {"blow": 0, "strength": 0.0, "whistle": 0, "level": 0.0}
	b.blow_off.connect(func(s: float) -> void:
		ev.blow += 1
		ev.strength = s)
	b.whistle.connect(func(l: float) -> void:
		ev.whistle += 1
		ev.level = l)
	for i in 360:
		b.step(0.9, 1.0, false, dt)
	_check(ev.blow == 0 and ev.whistle > 3 and ev.whistle < 40 and ev.level > 0.8, "whistle rises with boost (%d updates in 3 s, level %.2f)" % [ev.whistle, ev.level])
	b.step(0.9, 0.0, false, dt)
	for i in 120:
		b.step(0.7, 0.0, false, dt)
	_check(ev.blow == 1 and ev.strength > 0.9 and b.psi < 0.1 and ev.level == 0.0, "one blow-off on lifting (strength %.2f), pressure gone, whistle off" % ev.strength)
	# below the turbo's rev band there is no boost, and the engine is lazier than standard
	b.setup(3, false, 0.0, 0.0, 0.0)
	for i in 360:
		b.step(0.3, 1.0, false, dt)
	_check(b.psi < 0.5 and b.mul < 1.0, "stage 3 below its rev band: %.1f psi, power x%.2f" % [b.psi, b.mul])
	# heat: stage 3, small engine
	b.setup(3, true, 0.0, 0.0, 0.0)
	var cuts := {"on": 0, "off": 0}
	b.overheated.connect(func(on: bool) -> void:
		if on:
			cuts.on += 1
		else:
			cuts.off += 1)
	var t := 0.0
	while not b.cut and t < 60.0:
		b.step(0.9, 1.0, false, dt)
		t += dt
	var t_cut := t
	_check(b.cut and t_cut > 10.0 and t_cut < 20.0 and cuts.on == 1, "stage 3 on a small engine overheats after %.1f s at full boost" % t_cut)
	for i in 600:
		b.step(0.9, 1.0, false, dt)
	_check(b.cut and b.mul < 0.75, "kept flat out it stays in the cut: power x%.2f, %.1f psi" % [b.mul, b.psi])
	t = 0.0
	while b.cut and t < 60.0:
		b.step(0.5, 0.0, false, dt)
		t += dt
	_check(not b.cut and t < 6.0 and cuts.off == 1, "backing off clears it in %.1f s" % t)
	b.setup(3, false, 0.0, 0.0, 0.0)
	for i in 120 * 60:
		b.step(0.9, 1.0, false, dt)
	_check(b.heat == 0.0 and not b.cut and b.mul > 1.6, "stage 3 on a big engine holds full boost for a minute, no heat")
	# nitrous
	b.setup(0, false, 10.0, 10.0, 50.0)
	var n := {"on": 0, "off": 0, "purge": 0, "empty": 0}
	b.nos_flame.connect(func(on: bool) -> void:
		if on:
			n.on += 1
		else:
			n.off += 1)
	b.nos_purge.connect(func() -> void: n.purge += 1)
	b.nos_empty.connect(func() -> void: n.empty += 1)
	b.step(0.5, 0.0, true, dt)
	b.step(0.5, 0.0, true, dt)
	b.step(0.5, 0.0, false, dt)
	_check(n.purge == 1 and n.on == 0 and is_equal_approx(b.nos_remaining, 10.0 - BoostModel.PURGE_COST), "a press with the throttle up is one purge")
	b.nos_refill()
	t = 0.0
	while b.nos_remaining > 0.0 and t < 60.0:
		b.step(0.8, 1.0, true, dt)
		t += dt
		if t < 5.0 and b.nos_w != 50000.0:
			n.empty += 100
	_check(absf(t - 10.0) < 0.02 and n.on == 1 and n.off == 1 and n.empty == 1 and b.nos_w == 0.0, "a 10 s bottle gives 50 kW for %.2f s, then flame off and empty" % t)
	_check(is_equal_approx(b.nos_refill(), 10.0) and b.nos_fraction() == 1.0, "refill adds what was used")


# ---------- cars ----------

func _build_world() -> void:
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	root.add_child(ground)
	# the hump: a strip of triangles across every lane
	var x0 := -100.0
	var x1 := 20.0 * LANE
	var faces := PackedVector3Array()
	var n := 32
	for i in n:
		var za := HUMP_Z - HUMP_L * 0.5 + HUMP_L * float(i) / n
		var zb := HUMP_Z - HUMP_L * 0.5 + HUMP_L * float(i + 1) / n
		var a0 := Vector3(x0, _hump(za), za)
		var a1 := Vector3(x1, _hump(za), za)
		var b0 := Vector3(x0, _hump(zb), zb)
		var b1 := Vector3(x1, _hump(zb), zb)
		faces.append_array(PackedVector3Array([a0, b0, a1, a1, b0, b1]))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var hump := StaticBody3D.new()
	var hs := CollisionShape3D.new()
	hs.shape = shape
	hump.add_child(hs)
	root.add_child(hump)


func _hump(z: float) -> float:
	var u := (z - HUMP_Z) / HUMP_L
	return HUMP_H * pow(cos(PI * u), 2.0) if absf(u) < 0.5 else 0.0


func _speed(car: Car) -> float:
	return car.linear_velocity.length()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _stop(car: Car) -> void:
	car.throttle_in = 0.0
	car.steer_in = 0.0
	car.nos_in = false
	car.brake_in = 1.0
	var t := 0.0
	while _speed(car) > 0.1 and t < 60.0:
		await physics_frame
		t += dt
	car.brake_in = 0.0
	await _frames(60)


## Lowest point of the car's underside above the road (flat ground or the hump), metres.
func _clearance(car: Car) -> float:
	var sp := car.spec
	var sx := sp.wheel_x + 0.09
	var low := INF
	for p in [Vector3(-sx, sp.underside_y, 0.0), Vector3(sx, sp.underside_y, 0.0), Vector3(0.0, sp.underside_y, 0.0)]:
		var w: Vector3 = car.global_transform * (p as Vector3)
		low = minf(low, w.y - _hump(w.z))
	return low


func _drive(tag: String, mods: Mods, lane: int) -> void:
	var r := {}
	var style := STYLE
	if tag == "big_turbo3":
		style = "gt"
	elif tag == "slammed_van":
		style = "van"
	var car := Car.new()
	car.style = style
	car.auto_input = true
	root.add_child(car)
	if mods != null:
		car.set_mods(mods)
	if tag == "fwd" or tag == "awd":
		var sp: Spec = car.spec.duplicate()
		sp.drive = Spec.Drive.FWD if tag == "fwd" else Spec.Drive.AWD
		car.spec = sp
		car._make_wheels()
	var ev := {"scrapes": 0, "deep": 0.0, "flame_on": 0, "flame_off": 0, "empty": 0, "hot": 0, "blow": 0, "t_hot": -1.0, "now": 0.0}
	_events[tag] = ev
	car.scraped.connect(func(_p: Vector3, _s: float, depth: float) -> void:
		ev.scrapes += 1
		ev.deep = maxf(ev.deep, depth))
	car.nos_flame.connect(func(on: bool) -> void:
		if on:
			ev.flame_on += 1
		else:
			ev.flame_off += 1)
	car.nos_empty.connect(func() -> void: ev.empty += 1)
	car.turbo_blow_off.connect(func(_s: float) -> void: ev.blow += 1)
	car.overheated.connect(func(on: bool) -> void:
		if on:
			ev.hot += 1
			if ev.t_hot < 0.0:
				ev.t_hot = ev.now)
	var x0 := float(lane) * LANE
	car.place(Vector3(x0, 0.4, 0.0), Vector3(0, 0, 1))
	await _frames(360)
	r["rest_y"] = car.global_position.y
	r["clear_rest"] = _clearance(car)
	# steady at rest: the short, stiff suspension must not buzz
	var jitter := 0.0
	for i in 240:
		await physics_frame
		jitter = maxf(jitter, absf(car.linear_velocity.y))
	r["jitter"] = jitter
	r["rays"] = car._scrape_rays.size()
	# --- flat out from rest for 80 s; the nitrous car holds the button from 30 mph
	var t := 0.0
	var prev := 0.0
	var marks := {30.0 * MPH: -1.0, 60.0 * MPH: -1.0, 70.0 * MPH: -1.0}
	var peak_psi := 0.0
	var v_at_hot := 0.0
	var v_min_after_hot := INF
	car.throttle_in = 1.0
	while t < 80.0:
		await physics_frame
		t += dt
		ev.now = t
		var v := car.linear_velocity.dot(car.fwd())
		for m in marks:
			if marks[m] < 0.0 and v >= m:
				marks[m] = t - dt * (v - m) / maxf(v - prev, 0.000001)
		prev = v
		peak_psi = maxf(peak_psi, car.boost_psi)
		if tag == "nos":
			car.nos_in = marks[30.0 * MPH] >= 0.0 and marks[70.0 * MPH] < 0.0
		if ev.hot > 0:
			if v_at_hot == 0.0:
				v_at_hot = v
			v_min_after_hot = minf(v_min_after_hot, v)
	r["t60"] = marks[60.0 * MPH]
	r["t30_70"] = marks[70.0 * MPH] - marks[30.0 * MPH]
	r["vmax"] = _speed(car)
	r["peak_psi"] = peak_psi
	r["t_hot"] = ev.t_hot
	r["v_at_hot"] = v_at_hot
	r["v_cut"] = v_min_after_hot
	r["rpm_top"] = car.rpm
	r["gear_top"] = car.gear
	r["nos_left_after_run"] = car.nos_fraction
	car.nos_in = false
	await _stop(car)
	# --- stopping distance from 60 mph
	car.throttle_in = 1.0
	while car.linear_velocity.dot(car.fwd()) < 60.0 * MPH:
		await physics_frame
	var from := car.global_position
	car.throttle_in = 0.0
	car.brake_in = 1.0
	while _speed(car) > 0.1:
		await physics_frame
	r["brake60"] = from.distance_to(car.global_position)
	car.brake_in = 0.0
	await _frames(60)
	# --- time to full boost: roll at 40 mph off the throttle, then floor it
	if mods != null and mods.turbo_stage > 0:
		t = 0.0
		while t < 12.0:
			await physics_frame
			t += dt
			car.throttle_in = clampf((42.0 * MPH - _speed(car)) * 0.5, 0.0, 1.0) if t < 9.0 else 0.0
		r["roll_mph"] = _speed(car) / MPH
		r["roll_rpm"] = car.rpm
		car.throttle_in = 1.0
		t = 0.0
		var full := BoostModel.max_psi(mods.turbo_stage)
		while car.boost_psi < 0.95 * full and t < 20.0:
			await physics_frame
			t += dt
		r["t_boost"] = t
		car.throttle_in = 0.0
		await _frames(30)
		r["blow"] = ev.blow
		await _stop(car)
	# --- nitrous: off the line until the bottle is empty
	if tag == "nos":
		car.nos_refill()
		var spin := 0.0
		car.throttle_in = 1.0
		car.nos_in = true
		t = 0.0
		var on0: int = ev.flame_on
		while car.nos_fraction > 0.0 and t < 60.0:
			await physics_frame
			t += dt
			if t < 2.0:
				spin = maxf(spin, car.wheelspin)
		r["t_empty"] = t
		r["spin"] = spin
		r["flames"] = ev.flame_on - on0
		r["saved_left"] = float(mods.to_dict().nos_left)
		await _frames(10)
		r["active_after"] = car.nos_active
		car.nos_in = false
		await _stop(car)
		r["refill"] = car.nos_refill()
		r["saved_after_refill"] = float(mods.to_dict().nos_left)
	# --- steady corner: full lock at 45 mph
	var target := 45.0 * MPH
	t = 0.0
	var n := 0
	var lat := 0.0
	var roll := 0.0
	var s0: int = ev.scrapes
	while t < 22.0:
		await physics_frame
		t += dt
		var sp := _speed(car)
		car.throttle_in = clampf((target - sp) * 0.5, 0.0, 1.0)
		car.steer_in = 1.0 if t > 6.0 else 0.0
		if t > 14.0:
			n += 1
			lat += sp * absf(car.angular_velocity.y)
			var b := car.global_transform.basis
			roll += absf(atan2(b.x.y, b.y.y))
	r["lat_g"] = lat / float(n) / 9.81
	r["roll"] = rad_to_deg(roll / float(n))
	r["corner_scrapes"] = ev.scrapes - s0
	await _stop(car)
	# --- the hump at 20 mph
	car.place(Vector3(x0, 0.4, HUMP_Z - 60.0), Vector3(0, 0, 1))
	await _frames(240)
	s0 = ev.scrapes
	var low := INF
	var v_hump := 0.0
	var up := 1.0
	while car.global_position.z < HUMP_Z + 25.0:
		await physics_frame
		car.throttle_in = clampf((20.0 * MPH - _speed(car)) * 0.5, 0.0, 1.0)
		if absf(car.global_position.z - HUMP_Z) < 5.0:
			low = minf(low, _clearance(car))
			v_hump = maxf(v_hump, _speed(car))
			up = minf(up, car.global_transform.basis.y.y)
	r["hump_clear"] = low
	r["hump_mph"] = v_hump / MPH
	r["hump_scrapes"] = ev.scrapes - s0
	r["hump_deep"] = ev.deep
	r["hump_damage"] = car.damage
	r["hump_up"] = up
	r["finite"] = car.global_transform.is_finite() and not car.wrecked
	car.throttle_in = 0.0
	res[tag] = r
	car.queue_free()
	pending -= 1


func _report() -> void:
	var st: Dictionary = res.stock
	print("-- standard %s: 0-60 %.2f s, 30-70 %.2f s, top %.2f m/s, stop from 60 %.2f m, corner %.3f g, roll %.2f deg, rest y %.4f, sill clearance %.3f m" % [
		STYLE, st.t60, st.t30_70, st.vmax, st.brake60, st.lat_g, st.roll, st.rest_y, st.clear_rest])
	var ss: Dictionary = res.stock_state
	var off := 0.0
	for k in ["t60", "t30_70", "vmax", "brake60", "lat_g", "roll"]:
		off = maxf(off, absf(float(ss[k]) - float(st[k])) / absf(float(st[k])))
	_check(off < 0.002 and ss.rays == 0, "an empty mod state drives like no mod state (largest difference %.4f%%, another lane), and adds no scrape rays" % (off * 100.0))
	print("-- ride height")
	var sl: Dictionary = res.slammed
	var ra: Dictionary = res.raised
	var sp: Resource = Spec.for_style(STYLE)
	var want: float = _mods({"ride": -0.18}).drop(sp)
	print("     slammed: body %.3f m lower (state says %.3f), clearance %.3f m, roll %.2f deg (standard %.2f), corner %.3f g, jitter at rest %.4f m/s, %d corner scrapes" % [
		st.rest_y - sl.rest_y, want, sl.clear_rest, sl.roll, st.roll, sl.lat_g, sl.jitter, sl.corner_scrapes])
	print("     raised:  body %.3f m higher, clearance %.3f m, roll %.2f deg, jitter %.4f m/s" % [ra.rest_y - st.rest_y, ra.clear_rest, ra.roll, ra.jitter])
	_check(absf((st.rest_y - sl.rest_y) - want) < 0.01, "slammed: the body comes down by what drop() says, within 10 mm")
	_check(absf((ra.rest_y - st.rest_y) - 0.05) < 0.01, "raised: the body goes up 50 mm, within 10 mm")
	_check(sl.roll < st.roll * 0.85, "slammed rolls less in the set corner: %.2f deg against %.2f (%.0f%% less)" % [sl.roll, st.roll, (1.0 - sl.roll / st.roll) * 100.0])
	_check(ra.roll > st.roll, "raised rolls more: %.2f deg" % ra.roll)
	_check(sl.lat_g > st.lat_g * 0.97, "slammed still corners as hard (%.3f g against %.3f)" % [sl.lat_g, st.lat_g])
	_check(sl.jitter < 0.02 and ra.jitter < 0.02 and sl.finite and ra.finite, "both sit steady at rest")
	_check(sl.corner_scrapes == 0, "slammed does not scrape in the flat corner")
	print("     hump (%.0f mm x %.1f m) at %.1f mph: standard clears by %.0f mm; slammed lowest point %.0f mm, %d scrape events, deepest %.0f mm, damage %.2f; raised clears by %.0f mm" % [
		HUMP_H * 1000.0, HUMP_L, sl.hump_mph, st.hump_clear * 1000.0, sl.hump_clear * 1000.0, sl.hump_scrapes, sl.hump_deep * 1000.0, sl.hump_damage, ra.hump_clear * 1000.0])
	_check(absf(sl.hump_mph - 20.0) < 1.5 and absf(st.hump_mph - 20.0) < 1.5, "both took the hump at 20 mph")
	_check(sl.hump_scrapes > 0 and sl.hump_clear < 0.005 and sl.hump_damage > 0.0, "slammed scrapes the hump and is damaged")
	_check(sl.hump_damage < 5.0 and sl.hump_up > 0.98 and sl.finite, "one hump is a scrape, not a crash (damage %.2f of 100)" % sl.hump_damage)
	_check(st.hump_clear > 0.01 and st.rays == 0 and st.hump_damage == 0.0, "standard height clears the hump (no rays, no damage)")
	_check(ra.hump_clear > st.hump_clear and ra.rays == 0, "raised clears it by more")
	var vn: Dictionary = res.slammed_van
	var vsp: Resource = Spec.for_style("van")
	print("     van slammed the full %.3f m: clearance %.3f m, jitter %.4f m/s, roll %.2f deg, hump scrapes %d" % [
		_mods({"ride": -0.18}).drop(vsp), vn.clear_rest, vn.jitter, vn.roll, vn.hump_scrapes])
	_check(vn.jitter < 0.02 and vn.finite and absf(vn.clear_rest - (vsp.ground_clearance() - _mods({"ride": -0.18}).drop(vsp))) < 0.012, "a full 0.18 m drop (the van has the room) is steady and as low as it says")
	print("-- turbo")
	var prev: Dictionary = st
	var prev_lag := 0.0
	for stage in [1, 2, 3]:
		var r: Dictionary = res["turbo%d" % stage]
		print("     stage %d: 0-60 %.2f s, 30-70 %.2f s, top %.2f m/s (%.1f mph), peak %.1f psi, full boost %.2f s after flooring it at %.0f mph (%.0f rpm), blow-offs %d" % [
			stage, r.t60, r.t30_70, r.vmax, r.vmax / MPH, r.peak_psi, r.t_boost, r.roll_mph, r.roll_rpm, r.blow])
		_check(r.t30_70 < prev.t30_70 * 0.97, "stage %d: quicker 30-70 than %s" % [stage, "standard" if stage == 1 else "stage %d" % (stage - 1)])
		if stage < 3:
			_check(r.vmax > prev.vmax * 1.03, "stage %d: more top speed" % stage)
		_check(r.t_boost > prev_lag + 0.2, "stage %d: more lag (%.2f s to full boost)" % [stage, r.t_boost])
		_check(absf(r.peak_psi - BoostModel.max_psi(stage)) < 0.3 and r.blow >= 1, "stage %d: reaches full boost and blows off on lifting" % stage)
		prev = r
		prev_lag = r.t_boost
	var t3: Dictionary = res.turbo3
	print("     stage 3 on the 2.0 litre: overheats %.1f s into the run at %.1f mph, falls to %.1f mph in the cut; after 80 s flat out %.1f mph" % [
		t3.t_hot, t3.v_at_hot / MPH, t3.v_cut / MPH, t3.vmax / MPH])
	_check(t3.t_hot > 10.0 and t3.v_cut < t3.v_at_hot - 1.0 and t3.vmax < st.vmax * 0.9, "stage 3 on a small engine overheats; kept flat out it ends up slower than the standard car (%.1f against %.1f mph)" % [t3.vmax / MPH, st.vmax / MPH])
	var big: Dictionary = res.big_turbo3
	print("     stage 3 on the V8 GT: 0-60 %.2f s, 30-70 %.2f s, top %.2f m/s (%.1f mph), no overheating (%s)" % [big.t60, big.t30_70, big.vmax, big.vmax / MPH, big.t_hot < 0.0])
	_check(big.t_hot < 0.0 and big.vmax > 87.2 * 1.1, "stage 3 on a big engine does not overheat and adds top speed")
	print("-- nitrous")
	var nn: Dictionary = res.nos
	print("     30-70 %.2f s (standard %.2f), bottle after that run %.0f%%; from rest: empty in %.2f s (bottle 14 s), wheelspin %.2f, refill added %.2f s" % [
		nn.t30_70, st.t30_70, nn.nos_left_after_run * 100.0, nn.t_empty, nn.spin, nn.refill])
	_check(nn.t30_70 < st.t30_70 * 0.8, "nitrous: 30-70 at least 20%% quicker (%.0f%%)" % [(1.0 - nn.t30_70 / st.t30_70) * 100.0])
	_check(nn.t60 < st.t60, "0-60 with the button held only from 30 mph: %.2f s" % nn.t60)
	_check(absf(nn.t_empty - 14.0) < 0.05, "the 14 s bottle empties in 14 s of use")
	_check(nn.spin > 0.2, "from rest the nitrous spins the driven tyres")
	_check(nn.flames == 1 and not nn.active_after and _events.nos.empty == 1, "flame on once, off when empty")
	_check(nn.saved_left == 0.0 and is_equal_approx(nn.refill, 14.0) and nn.saved_after_refill == 14.0, "the saved state follows the bottle: empty, then refilled")
	print("-- other parts")
	var pp: Dictionary = res.parts
	print("     tyres 3, brakes 3, exhaust 3, remap 2: 0-60 %.2f s, 30-70 %.2f s, top %.2f m/s, stop from 60 %.2f m (standard %.2f), corner %.3f g (standard %.3f)" % [
		pp.t60, pp.t30_70, pp.vmax, pp.brake60, st.brake60, pp.lat_g, st.lat_g])
	_check(pp.t30_70 < st.t30_70 * 0.95 and pp.vmax > st.vmax * 1.02, "remap and exhaust add power")
	_check(pp.brake60 < st.brake60 * 0.93, "brakes stop it shorter")
	_check(pp.lat_g > st.lat_g * 1.08, "tyres corner harder")
	var e := _mods({"exhaust": 3})
	_check(e.exhaust_loudness() == 1.0 and _mods({"exhaust": 1}).exhaust_loudness() > 0.0 and _mods({}).exhaust_loudness() == 0.0, "exhaust loudness for the audio: 0 standard to 1")
	print("-- drive")
	for tag in ["fwd", "awd"]:
		var r: Dictionary = res[tag]
		print("     %s spec: 0-60 %.2f s, top %.2f m/s, corner %.3f g, roll %.2f deg" % [tag.to_upper(), r.t60, r.vmax, r.lat_g, r.roll])
		_check(r.t60 > 0.0 and absf(r.t60 - st.t60) / st.t60 < 0.1 and absf(r.vmax - st.vmax) / st.vmax < 0.02 and r.finite, "%s drives (0-60 within 10%% of the same car as RWD)" % tag.to_upper())
