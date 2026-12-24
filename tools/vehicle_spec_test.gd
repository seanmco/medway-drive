extends SceneTree
## Headless test that every drivable style still drives as it did in 2.0.0 (plan 2.1, acceptance test 1):
##   godot --headless --path . --fixed-fps 120 --script res://tools/vehicle_spec_test.gd
## Each style's Car (scripts/car.gd) is driven on flat, empty ground and measured: 0-60 mph, 30-70 mph, the
## speed after 100 s flat out, the stopping distance from 60 mph, the sideways g and body roll in a steady
## full-lock corner at 45 mph, and the full-lock turning circle forwards and in reverse (the same procedure
## as main.gd's --turning test). The numbers are compared with BASELINE below, which was recorded from
## 2.0.0's car.gd before VehicleSpec existed; each must be within TOLERANCE.
## Since 2.1 it also checks that data/cars/<style>.tres holds exactly the numbers in CarModel.STYLES.
##   -- --record    print a new BASELINE table instead of comparing
##   -- --only=civic,wedge    measure only those styles
## Prints "TEST vehicle_spec PASS/FAIL (n failed)".

const TOLERANCE := 0.02
const MPH := 0.44704
const SPEC_PATH := "res://scripts/vehicle_spec.gd"

## Recorded 23 Dec 2026 from 2.0.0's car.gd (stats straight from CarModel.STYLES), 120 physics ticks a second.
## t60, t30_70: seconds. vmax: m/s after 100 s flat out. brake60: metres. lat_g: g. roll: degrees.
## circle_fwd / circle_rev: metres across. rest_y: height of the car's origin at rest, metres.
const BASELINE := {
	"hatch": {"t60": 12.9369, "t30_70": 14.2687, "vmax": 46.5115, "brake60": 17.8203, "lat_g": 0.9725, "circle_fwd": 11.3037, "circle_rev": 26.9709, "roll": 3.1609, "rest_y": -0.1038},
	"civic": {"t60": 7.6907, "t30_70": 7.3411, "vmax": 58.2642, "brake60": 19.6191, "lat_g": 1.0237, "circle_fwd": 11.3783, "circle_rev": 11.3014, "roll": 3.1401, "rest_y": -0.0894},
	"fiesta": {"t60": 8.2639, "t30_70": 8.0974, "vmax": 52.9555, "brake60": 17.8115, "lat_g": 0.9712, "circle_fwd": 11.2782, "circle_rev": 27.7964, "roll": 3.1890, "rest_y": -0.1038},
	"golf": {"t60": 8.0459, "t30_70": 7.8580, "vmax": 58.7272, "brake60": 19.2109, "lat_g": 1.0025, "circle_fwd": 11.3605, "circle_rev": 11.2723, "roll": 3.0824, "rest_y": -0.0942},
	"wedge": {"t60": 2.6910, "t30_70": 2.0057, "vmax": 95.0765, "brake60": 21.6670, "lat_g": 1.4100, "circle_fwd": 12.7303, "circle_rev": 12.6438, "roll": 3.3164, "rest_y": -0.0655},
	"gt": {"t60": 3.2389, "t30_70": 2.5204, "vmax": 85.2038, "brake60": 22.0044, "lat_g": 1.3133, "circle_fwd": 12.6813, "circle_rev": 12.5976, "roll": 3.3939, "rest_y": -0.0655},
	"van": {"t60": 16.6863, "t30_70": 20.0884, "vmax": 39.9963, "brake60": 24.3750, "lat_g": 0.8348, "circle_fwd": 11.6855, "circle_rev": 11.5259, "roll": 2.1362, "rest_y": -0.0558},
	"suv": {"t60": 10.2157, "t30_70": 10.6097, "vmax": 50.8641, "brake60": 22.2529, "lat_g": 0.9263, "circle_fwd": 11.4294, "circle_rev": 11.3403, "roll": 2.7466, "rest_y": -0.0462},
	"executive": {"t60": 6.4944, "t30_70": 5.8082, "vmax": 64.9995, "brake60": 22.8496, "lat_g": 1.0540, "circle_fwd": 12.3326, "circle_rev": 12.2419, "roll": 2.9638, "rest_y": -0.0209},
	"police": {"t60": 9.3667, "t30_70": 9.4823, "vmax": 54.5500, "brake60": 20.6709, "lat_g": 0.9758, "circle_fwd": 11.3932, "circle_rev": 11.3141, "roll": 3.0027, "rest_y": -0.0894},
	"estate": {"t60": 9.3667, "t30_70": 9.4823, "vmax": 54.5500, "brake60": 20.6709, "lat_g": 0.9758, "circle_fwd": 11.4077, "circle_rev": 11.3141, "roll": 3.0028, "rest_y": -0.0894},
	# the eight 2.1 cars (CarModel.STYLES_2_1): no 2.0.0 figures, recorded with this procedure when they were made
	"saloon": {"t60": 11.5196, "t30_70": 12.1877, "vmax": 44.2165, "brake60": 17.4863, "lat_g": 0.8909, "circle_fwd": 11.3350, "circle_rev": 28.5755, "roll": 3.8718, "rest_y": -0.0330},
	"city": {"t60": 14.0841, "t30_70": 16.3056, "vmax": 40.9993, "brake60": 15.1821, "lat_g": 0.9431, "circle_fwd": 9.9265, "circle_rev": 28.4299, "roll": 3.5921, "rest_y": -0.0290},
	"mini": {"t60": 11.9004, "t30_70": 14.1135, "vmax": 38.7925, "brake60": 12.4536, "lat_g": 1.0072, "circle_fwd": 9.2570, "circle_rev": 28.2852, "roll": 3.7222, "rest_y": -0.0234},
	"smallvan": {"t60": 16.1366, "t30_70": 19.1696, "vmax": 40.8914, "brake60": 19.8228, "lat_g": 0.9112, "circle_fwd": 11.3435, "circle_rev": 18.2106, "roll": 2.7052, "rest_y": -0.0307},
	"hothatch": {"t60": 6.6251, "t30_70": 5.7511, "vmax": 62.2616, "brake60": 18.1377, "lat_g": 1.0527, "circle_fwd": 11.0726, "circle_rev": 27.6250, "roll": 3.0545, "rest_y": -0.0273},
	"pickup": {"t60": 14.3132, "t30_70": 16.5349, "vmax": 42.1418, "brake60": 23.4949, "lat_g": 0.8677, "circle_fwd": 12.9939, "circle_rev": 12.9056, "roll": 2.6799, "rest_y": -0.0334},
	"coupe": {"t60": 6.3528, "t30_70": 5.8896, "vmax": 65.7876, "brake60": 20.2363, "lat_g": 1.0913, "circle_fwd": 11.8298, "circle_rev": 11.7532, "roll": 3.0794, "rest_y": -0.0284},
	"tuner": {"t60": 5.4645, "t30_70": 5.0060, "vmax": 68.6263, "brake60": 20.7012, "lat_g": 1.1525, "circle_fwd": 11.6013, "circle_rev": 11.5278, "roll": 3.3039, "rest_y": -0.0273},
}
## What is compared (roll and rest_y are a few millimetres or tenths of a degree, so they get an absolute band).
const KEYS := ["t60", "t30_70", "vmax", "brake60", "lat_g", "circle_fwd", "circle_rev"]
const ABS_KEYS := {"roll": 0.15, "rest_y": 0.004}

var failed := 0
var checks := 0
var worst := 0.0
var results := {}
var pending := 0
var dt := 1.0 / 120.0


func _initialize() -> void:
	dt = 1.0 / float(Engine.physics_ticks_per_second)
	_watchdog()
	_run.call_deferred()


func _watchdog() -> void:
	await create_timer(900.0, true, true, true).timeout
	print("TEST vehicle_spec FAIL (timed out)")
	quit(2)


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("  FAIL ", what)


func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return ""


func _run() -> void:
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	root.add_child(ground)
	var styles: Array = CarModel.STYLES.keys()
	var only := _arg("--only")
	if only != "":
		styles = Array(only.split(","))
	pending = styles.size()
	var lane := 0
	for style in styles:
		_measure(String(style), lane)
		lane += 1
	while pending > 0:
		await physics_frame
	if "--record" in OS.get_cmdline_user_args():
		print("const BASELINE := {")
		for style in styles:
			var r: Dictionary = results[style]
			var parts := PackedStringArray()
			for k in KEYS + ABS_KEYS.keys():
				parts.append("\"%s\": %.4f" % [k, float(r[k])])
			print("\t\"%s\": {%s}," % [style, ", ".join(parts)])
		print("}")
		quit(0)
		return
	for style in styles:
		var r: Dictionary = results[style]
		print("MEASURED %s: 0-60 %.2f s, 30-70 %.2f s, top %.2f m/s (%.1f mph), stop from 60 %.2f m, corner %.3f g, roll %.2f deg, circle %.2f / %.2f m, rest y %.4f" % [
			style, r.t60, r.t30_70, r.vmax, r.vmax / MPH, r.brake60, r.lat_g, r.roll, r.circle_fwd, r.circle_rev, r.rest_y])
		if not BASELINE.has(style):
			_check(false, "%s: no baseline" % style)
			continue
		var b: Dictionary = BASELINE[style]
		for k in KEYS:
			var rel := absf(float(r[k]) - float(b[k])) / maxf(absf(float(b[k])), 0.0001)
			worst = maxf(worst, rel)
			_check(rel <= TOLERANCE, "%s %s: %.4f, baseline %.4f (%.2f%% off)" % [style, k, float(r[k]), float(b[k]), rel * 100.0])
		for k in ABS_KEYS:
			_check(absf(float(r[k]) - float(b[k])) <= float(ABS_KEYS[k]), "%s %s: %.4f, baseline %.4f" % [style, k, float(r[k]), float(b[k])])
	print("largest difference from the 2.0.0 baseline: %.4f%% (allowed %.0f%%)" % [worst * 100.0, TOLERANCE * 100.0])
	_check_specs()
	print("TEST vehicle_spec %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)


## data/cars/<style>.tres against CarModel.STYLES: the spec must hold exactly today's numbers.
func _check_specs() -> void:
	if not ResourceLoader.exists(SPEC_PATH):
		print("  (no VehicleSpec yet: spec files not checked)")
		return
	var spec_script: GDScript = load(SPEC_PATH)
	for style in CarModel.STYLES:
		var st: Dictionary = CarModel.STYLES[style]
		var path := "res://data/cars/%s.tres" % style
		_check(ResourceLoader.exists(path), "%s: %s exists" % [style, path])
		if not ResourceLoader.exists(path):
			continue
		var sp: Resource = load(path)
		_check(sp != null and sp.get_script() == spec_script, "%s: the file is a VehicleSpec" % style)
		if sp == null:
			continue
		_check(String(sp.style_name) == style, "%s: style_name" % style)
		_check(sp.mass == float(st.mass), "%s: mass" % style)
		_check(sp.power_kw == float(st.get("kw", 80.0)), "%s: power_kw" % style)
		_check(sp.efficiency == float(st.get("eff", 0.62)), "%s: efficiency" % style)
		_check(sp.top_speed == float(st.top), "%s: top_speed" % style)
		_check(sp.launch_a == float(st.get("launch", 4.5)), "%s: launch_a" % style)
		_check(sp.grip == float(st.grip), "%s: grip" % style)
		_check(sp.engine_n == float(st.engine), "%s: engine_n" % style)
		_check(sp.wheel_radius == float(st.wr), "%s: wheel_radius" % style)
		_check(sp.wheel_z_front == float(st.wz) and sp.wheel_z_rear == CarModel.rear_axle(st), "%s: axles" % style)
		_check(is_equal_approx(sp.wheel_x, float(st.hw) - 0.14), "%s: wheel_x" % style)
		_check(sp.drag_c() == sp.power_w() / pow(sp.top_speed, 3.0), "%s: drag" % style)
		_check(int(sp.price) > 0 and String(sp.display_name) != "" and String(sp.car_class) != "", "%s: price, name and class" % style)
		for bad in ["Civic", "Fiesta", "Golf"]:
			_check(not String(sp.display_name).contains(bad), "%s: no real model name in display_name" % style)
		if style in CarModel.STYLES_2_1:
			continue    # hand-written specs: drive, suspension and steering are not CarModel's defaults
		# the built-in fallback (a style with no file) gives the same numbers as the file
		var fb: Resource = spec_script.from_style(style)
		for p in ["mass", "power_kw", "efficiency", "top_speed", "launch_a", "grip", "engine_n", "wheel_radius",
				"wheel_z_front", "wheel_z_rear", "wheel_x", "wheel_y", "susp_rest", "susp_travel", "susp_stiffness",
				"susp_max_force", "damp_compression", "damp_relaxation", "roll_influence", "front_slip", "rear_slip",
				"turn_radius", "underside_y", "drive"]:
			_check(fb.get(p) == sp.get(p), "%s: from_style() and the file agree on %s (%s vs %s)" % [style, p, fb.get(p), sp.get(p)])


func _speed(car: Car) -> float:
	return car.linear_velocity.length()


func _stop(car: Car) -> void:
	car.throttle_in = 0.0
	car.steer_in = 0.0
	car.brake_in = 1.0
	var t := 0.0
	while _speed(car) > 0.1 and t < 60.0:
		await physics_frame
		t += dt
	car.brake_in = 0.0
	for i in 60:
		await physics_frame


func _measure(style: String, lane: int) -> void:
	var r := {}
	var car := Car.new()
	car.style = style
	car.auto_input = true
	root.add_child(car)
	var x0 := float(lane) * 400.0
	car.place(Vector3(x0, 0.4, 0.0), Vector3(0, 0, 1))
	for i in 360:
		await physics_frame
	r["rest_y"] = car.global_position.y
	# --- flat out from rest for 100 s: 0-60, 30-70, top speed
	var t := 0.0
	var prev := 0.0
	var marks := {30.0 * MPH: -1.0, 60.0 * MPH: -1.0, 70.0 * MPH: -1.0}
	car.throttle_in = 1.0
	while t < 100.0:
		await physics_frame
		t += dt
		var v := car.linear_velocity.dot(car.fwd())
		for m in marks:
			if marks[m] < 0.0 and v >= m:
				marks[m] = t - dt * (v - m) / maxf(v - prev, 0.000001)   # where inside this tick the mark was passed
		prev = v
	r["t60"] = marks[60.0 * MPH]
	r["t30_70"] = marks[70.0 * MPH] - marks[30.0 * MPH]
	r["vmax"] = _speed(car)
	await _stop(car)
	# --- stopping distance from 60 mph
	car.throttle_in = 1.0
	while car.linear_velocity.dot(car.fwd()) < 60.0 * MPH:
		await physics_frame
	var from := car.global_position
	car.throttle_in = 0.0
	car.brake_in = 1.0
	t = 0.0
	while _speed(car) > 0.1 and t < 30.0:
		await physics_frame
		t += dt
	r["brake60"] = from.distance_to(car.global_position)
	car.brake_in = 0.0
	for i in 60:
		await physics_frame
	# --- steady corner: full lock held at 45 mph (the steering gives only what the tyres hold)
	var target := 45.0 * MPH
	t = 0.0
	var n := 0
	var lat := 0.0
	var roll := 0.0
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
	await _stop(car)
	# --- turning circle, as main.gd _turning_test(): full lock at car-park speed, forwards then in reverse
	for mode in ["fwd", "rev"]:
		car.place(Vector3(x0, 0.4, -200.0), Vector3(0.9086, 0, 0.4175))
		car.steer_in = 0.0
		car.throttle_in = 0.0
		car.brake_in = 0.0
		for i in 240:
			await physics_frame
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		t = 0.0
		while t < 16.0:
			await physics_frame
			t += dt
			car.steer_in = 1.0
			car.throttle_in = clampf((5.0 - _speed(car)) * 0.3, 0.0, 0.3) if mode == "fwd" else 0.0
			car.brake_in = 0.0 if mode == "fwd" else 0.45
			if t > 6.0:
				var q := Vector2(car.global_position.x, car.global_position.z)
				lo = lo.min(q)
				hi = hi.max(q)
		r["circle_" + mode] = maxf(hi.x - lo.x, hi.y - lo.y)
	car.throttle_in = 0.0
	car.brake_in = 0.0
	car.steer_in = 0.0
	results[style] = r
	car.queue_free()
	pending -= 1
