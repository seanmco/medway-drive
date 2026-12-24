extends SceneTree
## Headless test of the tuning bay (scripts/tuning_ui.gd) and the boost gauge (scripts/boost_hud.gd).
##   godot --headless --path . --fixed-fps 120 --script res://tools/tuning_test.gd
## Rolling road: its 0-60 and 30-70 against the figures measured by driving each standard car
##   (tools/vehicle_spec_test.gd BASELINE) and the tuned civic (tools/mods_test.gd), and against two cars
##   driven here on a flat plane; power and top speed against the mod state's own functions.
## Bay: prices, fitting through the car's set_mods(), money through the lock-up (scripts/garage.gd), the
##   refill charged by the second, the owned car's saved mods, the menu's buttons and slider.
## Prints "TEST tuning PASS/FAIL (n failed of N checks)" and "TEST boost_hud PASS/FAIL (n failed of N checks)".

const TuningUi = preload("res://scripts/tuning_ui.gd")
const BoostHud = preload("res://scripts/boost_hud.gd")
const Garage = preload("res://scripts/garage.gd")
const Spec = preload("res://scripts/vehicle_spec.gd")
const Mods = preload("res://scripts/vehicle_mods.gd")
const BoostModel = preload("res://scripts/boost.gd")
const Guns = preload("res://scripts/car_weapons.gd")

const MPH := 0.44704
## Measured by driving the standard cars (tools/vehicle_spec_test.gd BASELINE): [0-60 s, 30-70 s, top m/s after 100 s].
const DRIVEN := {
	"hatch": [12.9369, 14.2687, 46.5115], "civic": [7.6907, 7.3411, 58.2642], "fiesta": [8.2639, 8.0974, 52.9555],
	"golf": [8.0459, 7.8580, 58.7272], "wedge": [2.6910, 2.0057, 95.0765], "gt": [3.2389, 2.5204, 85.2038],
	"van": [16.6863, 20.0884, 39.9963], "suv": [10.2157, 10.6097, 50.8641], "estate": [9.3667, 9.4823, 54.5500],
}
## The eight 2.1 cars, measured the same way by their own chain (docs/INTEGRATE_2_1.md, new cars, step 1).
const DRIVEN_2_1 := {
	"saloon": [11.5196, 12.1877, 44.2165], "city": [14.0841, 16.3056, 40.9993], "mini": [11.9004, 14.1135, 38.7925],
	"smallvan": [16.1366, 19.1696, 40.8914], "hothatch": [6.6251, 5.7511, 62.2616], "pickup": [14.3132, 16.5349, 42.1418],
	"coupe": [6.3528, 5.8896, 65.7876], "tuner": [5.4645, 5.0060, 68.6263],
}
## Measured by driving the tuned civic (tools/mods_test.gd): [mods, 0-60 s, 30-70 s].
const DRIVEN_MODS := [
	[{"turbo": 1}, 6.79, 5.91], [{"turbo": 2}, 6.32, 5.12], [{"turbo": 3}, 6.13, 4.69],
	[{"tyres": 3, "brakes": 3, "exhaust": 3, "remap": 2}, 7.09, 6.39],
]
const ROAD_TOL := 0.02       # the rolling road against the driven car


class FakeMissions extends Node:
	var save := {"money": 0}
	var active := {}
	var writes := 0
	func money() -> int:
		return int(save.money)
	func _set_money(v: int) -> void:
		save.money = v
	func _write_save() -> void:
		writes += 1


class FakeCarEntry extends Node:
	var drive := true
	func driving() -> bool:
		return drive


class FakePhone extends Node:
	var hold := false


class FakeGame extends Node3D:
	var phone: Node = null
	var aerial := false
	var waiting_spawn := false
	var car: Node3D
	var car_entry: Node
	var missions: Node
	var garage: Node
	var hud: Control
	var playing := true
	var said := ""
	func _message(t: String) -> void:
		said = t


var fails := {"tuning": 0, "boost_hud": 0}
var counts := {"tuning": 0, "boost_hud": 0}
var dt := 1.0 / 120.0


func _initialize() -> void:
	dt = 1.0 / float(Engine.physics_ticks_per_second)
	_watchdog()
	_run.call_deferred()


func _watchdog() -> void:
	await create_timer(300.0, true, true, true).timeout
	print("TEST tuning FAIL (timed out)")
	quit(2)


func check(group: String, name: String, ok: bool, detail := "") -> void:
	counts[group] += 1
	if not ok:
		fails[group] += 1
	if not ok or detail != "":
		print("  %s %s: %s %s" % ["ok  " if ok else "FAIL", group, name, detail])


func _mods(d: Dictionary) -> Mods:
	return Mods.from_dict(d) as Mods


## Flat out from rest on the plane: [0-60, 30-70] in seconds, as tools/vehicle_spec_test.gd measures them.
func _drive(style: String, m: Mods, lane: float, nos := false) -> Array:
	var car := Car.new()
	car.style = style
	car.auto_input = true
	root.add_child(car)
	car.place(Vector3(lane, 0.4, 0.0), Vector3(0, 0, 1))
	if m != null:
		car.set_mods(m)
	for i in 240:
		await physics_frame
	var t := 0.0
	var prev := 0.0
	var marks := {30.0 * MPH: -1.0, 60.0 * MPH: -1.0, 70.0 * MPH: -1.0}
	car.throttle_in = 1.0
	car.nos_in = nos
	while t < 40.0 and marks[70.0 * MPH] < 0.0:
		await physics_frame
		t += dt
		var v := car.linear_velocity.dot(car.fwd())
		for k in marks:
			if marks[k] < 0.0 and v >= k:
				marks[k] = t - dt * (v - k) / maxf(v - prev, 0.000001)
		prev = v
	car.queue_free()
	return [marks[60.0 * MPH], marks[70.0 * MPH] - marks[30.0 * MPH]]


func _press(tu: Node, text: String) -> bool:
	var b: Button = tu.button(text)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	return true


func _run() -> void:
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	root.add_child(ground)
	var g := "tuning"

	# ---------- the rolling road against the driven cars ----------
	var worst := 0.0
	var driven := DRIVEN.duplicate()
	for style in DRIVEN_2_1:
		if CarModel.STYLES.has(style):
			driven[style] = DRIVEN_2_1[style]
	for style in driven:
		var sp: Spec = Spec.for_style(style) as Spec
		var rr: Dictionary = TuningUi.rolling_road(sp, null)
		var d: Array = driven[style]
		var e60 := absf(float(rr.zero_sixty) - float(d[0])) / float(d[0])
		var e37 := absf(float(rr.thirty_seventy) - float(d[1])) / float(d[1])
		worst = maxf(worst, maxf(e60, e37))
		check(g, "rolling road, standard %s" % style, e60 <= ROAD_TOL and e37 <= ROAD_TOL,
			"(0-60 %.2f s, driven %.2f; 30-70 %.2f s, driven %.2f; %d kW, %d mph)" % [float(rr.zero_sixty), float(d[0]),
			float(rr.thirty_seventy), float(d[1]), roundi(rr.power_kw), roundi(rr.top_mph)])
		check(g, "%s: power and top speed are the spec's" % style, is_equal_approx(float(rr.power_kw), sp.power_kw)
			and is_equal_approx(float(rr.top_ms), sp.top_speed) and absf(float(rr.top_ms) - float(d[2])) / float(d[2]) < 0.08,
			"(top %.1f m/s; driven, %.1f m/s after 100 s)" % [float(rr.top_ms), float(d[2])])
	var civic: Spec = Spec.for_style("civic") as Spec
	for row in DRIVEN_MODS:
		var m := _mods(row[0])
		var rr: Dictionary = TuningUi.rolling_road(civic, m)
		var e60 := absf(float(rr.zero_sixty) - float(row[1])) / float(row[1])
		var e37 := absf(float(rr.thirty_seventy) - float(row[2])) / float(row[2])
		worst = maxf(worst, maxf(e60, e37))
		check(g, "rolling road, civic %s" % str(row[0]), e60 <= ROAD_TOL and e37 <= ROAD_TOL,
			"(0-60 %.2f s, driven %.2f; 30-70 %.2f s, driven %.2f; %d kW, %d mph)" % [float(rr.zero_sixty), float(row[1]),
			float(rr.thirty_seventy), float(row[2]), roundi(rr.power_kw), roundi(rr.top_mph)])
		check(g, "power and top speed are the mod state's own", is_equal_approx(float(rr.power_kw), m.peak_power_kw(civic))
			and is_equal_approx(float(rr.top_ms), m.top_speed(civic)))
	print("  rolling road against the measured figures: largest difference %.2f%% (allowed %.0f%%)" % [worst * 100.0, ROAD_TOL * 100.0])
	# driven here, now, against the rolling road (a set-up nobody has measured before)
	var combo := _mods({"turbo": 2, "remap": 2, "exhaust": 2, "tyres": 2, "ride": -0.05})
	var nosm := _mods({"nos_cap": 14.0, "nos_left": 14.0, "nos_shot": 55.0})
	var runs := {}
	var pending := [3]
	var job := func(key: String, style: String, m: Mods, lane: float, nos: bool) -> void:
		runs[key] = await _drive(style, m, lane, nos)
		pending[0] -= 1
	job.call("std", "golf", null, 0.0, false)
	job.call("combo", "civic", combo, 300.0, false)
	job.call("nos", "civic", nosm, 600.0, true)
	while pending[0] > 0:
		await physics_frame
	var rr_std: Dictionary = TuningUi.rolling_road(Spec.for_style("golf") as Spec, null)
	check(g, "driven now: standard golf", absf(float(runs.std[0]) - float(rr_std.zero_sixty)) / float(runs.std[0]) <= ROAD_TOL
		and absf(float(runs.std[1]) - float(rr_std.thirty_seventy)) / float(runs.std[1]) <= ROAD_TOL,
		"(driven 0-60 %.2f s, 30-70 %.2f s; rolling road %.2f s, %.2f s)" % [float(runs.std[0]), float(runs.std[1]), float(rr_std.zero_sixty), float(rr_std.thirty_seventy)])
	var rr_combo: Dictionary = TuningUi.rolling_road(civic, _mods(combo.to_dict()))
	check(g, "driven now: civic, stage 2 turbo, map, exhaust, tyres, lowered 50 mm", absf(float(runs.combo[0]) - float(rr_combo.zero_sixty)) / float(runs.combo[0]) <= ROAD_TOL
		and absf(float(runs.combo[1]) - float(rr_combo.thirty_seventy)) / float(runs.combo[1]) <= ROAD_TOL,
		"(driven 0-60 %.2f s, 30-70 %.2f s; rolling road %.2f s, %.2f s)" % [float(runs.combo[0]), float(runs.combo[1]), float(rr_combo.zero_sixty), float(rr_combo.thirty_seventy)])
	var rr_nos: Dictionary = TuningUi.rolling_road(civic, _mods({"nos_cap": 14.0, "nos_left": 14.0, "nos_shot": 55.0}))
	check(g, "driven now: civic on a 55 kW shot of nitrous", absf(float(runs.nos[1]) - float(rr_nos.nos_thirty_seventy)) / float(runs.nos[1]) <= 0.03,
		"(driven 30-70 %.2f s; rolling road %.2f s on the gas, %.2f s off it)" % [float(runs.nos[1]), float(rr_nos.nos_thirty_seventy), float(rr_nos.thirty_seventy)])
	check(g, "nitrous is not counted in the plain figures", is_equal_approx(float(rr_nos.thirty_seventy), float(TuningUi.rolling_road(civic, null).thirty_seventy))
		and float(rr_nos.nos_thirty_seventy) < float(rr_nos.thirty_seventy) * 0.7 and is_equal_approx(float(rr_nos.power_kw), civic.power_kw))
	# each part visibly does something
	var base: Dictionary = TuningUi.rolling_road(civic, null)
	var last37 := float(base.thirty_seventy)
	var last_kw := float(base.power_kw)
	var last_spool := 0.0
	var steps_ok := true
	for st in [1, 2, 3]:
		var r: Dictionary = TuningUi.rolling_road(civic, _mods({"turbo": st}))
		if not (float(r.thirty_seventy) < last37 and float(r.power_kw) > last_kw and float(r.spool_s) > last_spool and float(r.top_mph) > float(base.top_mph)):
			steps_ok = false
		last37 = float(r.thirty_seventy)
		last_kw = float(r.power_kw)
		last_spool = float(r.spool_s)
	check(g, "each turbo stage: more power, quicker 30-70, more lag", steps_ok)
	check(g, "stage 3 runs hot on the 2.0 l, not on the V8", bool(TuningUi.rolling_road(civic, _mods({"turbo": 3})).runs_hot)
		and not bool(TuningUi.rolling_road(Spec.for_style("gt") as Spec, _mods({"turbo": 3})).runs_hot))
	var low: Dictionary = TuningUi.rolling_road(civic, _mods({"ride": -0.18, "tyres": 3, "brakes": 2}))
	check(g, "ride, grip and brakes in the read-out", absf(float(low.drop_mm) - 70.0) < 2.0 and float(low.camber_deg) < -1.0
		and is_equal_approx(float(low.grip), 1.16) and is_equal_approx(float(low.brakes), 1.2), "(drop %.0f mm, camber %.1f deg)" % [float(low.drop_mm), float(low.camber_deg)])
	var txt := TuningUi.rolling_text(civic, _mods({"turbo": 2, "nos_cap": 14.0, "nos_left": 14.0}))
	check(g, "read-out text", txt.contains("Sorrel Vantis") and txt.contains("->") and txt.contains("12 psi") and txt.contains("Nitrous") and txt.contains("0-60 mph"), "\n" + txt)
	check(g, "standard read-out has no arrows", not TuningUi.rolling_text(civic, null).contains("->"))

	# ---------- prices ----------
	check(g, "eight parts on sale", TuningUi.PARTS.size() == 8)
	var gun_prices: Array = TuningUi.part("gun").prices
	check(g, "the roof gun's prices are data/car_weapons.json's", gun_prices.size() == Guns.max_level("gun") + 1
		and range(gun_prices.size()).all(func(i: int) -> bool: return int(gun_prices[i]) == Guns.price("gun", i)), str(gun_prices))
	var mono := true
	for p in TuningUi.PARTS:
		var pr: Array = p.prices
		if pr.size() != (p.levels as Array).size() or int(pr[0]) != 0:
			mono = false
		for i in range(1, pr.size()):
			if int(pr[i]) <= int(pr[i - 1]):
				mono = false
	check(g, "every level has a price, dearer each step", mono)
	check(g, "going up costs the difference", TuningUi.step_price("turbo", 0, 2) == 1100 and TuningUi.step_price("turbo", 1, 2) == 650 and TuningUi.step_price("turbo", 2, 3) == 1300)
	check(g, "going down is free", TuningUi.step_price("turbo", 3, 1) == 0 and TuningUi.step_price("tyres", 2, 2) == 0 and TuningUi.step_price("nope", 0, 1) == 0)
	check(g, "refill by the second", TuningUi.refill_price(14.0) == 70 and TuningUi.refill_price(0.0) == 0 and TuningUi.refill_price(3.1) == 16 and TuningUi.refill_price(10.0) == 50)
	var lm := Mods.new()
	TuningUi.apply_level(lm, "nos_bottle", 2)
	check(g, "a new bottle comes full, on the small jets", lm.nos_capacity == 14.0 and lm.nos_remaining == 14.0 and lm.nos_shot_kw == 35.0 and TuningUi.level_of(lm, "nos_bottle") == 2)
	TuningUi.apply_level(lm, "nos_shot", 2)
	TuningUi.apply_level(lm, "turbo", 3)
	TuningUi.apply_level(lm, "remap", 9)
	check(g, "levels map onto the mod state", lm.nos_shot_kw == 75.0 and TuningUi.level_of(lm, "nos_shot") == 2 and lm.turbo_stage == 3 and lm.remap == 2 and TuningUi.level_of(null, "turbo") == 0)

	# ---------- the bay, free roam ----------
	var game := FakeGame.new()
	root.add_child(game)
	var ce := FakeCarEntry.new()
	game.add_child(ce)
	game.car_entry = ce
	game.hud = Control.new()
	game.add_child(game.hud)
	var car := Car.new()
	car.freeze = true
	car.auto_input = false
	game.add_child(car)
	game.car = car
	car.global_position = Vector3(Garage.BAY.x, 5.0, Garage.BAY.y)
	var tu: Node = TuningUi.new()
	game.add_child(tu)
	tu.setup(game)
	var log: Array = []
	tu.fitted.connect(func(part: String, level: int, cost: int) -> void: log.append([part, level, cost]))
	tu.refilled.connect(func(secs: float, cost: int) -> void: log.append(["refill", secs, cost]))
	await process_frame
	check(g, "free roam: stage 2 turbo fits for nothing", tu.fit("turbo", 2) == "" and car.mods != null and car.mods.turbo_stage == 2 and car.boost != null
		and tu.money() == 0 and log[-1] == ["turbo", 2, 0])
	check(g, "the car's own numbers follow", is_equal_approx(car.top_speed, car.mods.top_speed(car.spec)) and car.top_speed > car.spec.top_speed)
	check(g, "fitting the same again is refused", tu.fit("turbo", 2) == "Already fitted" and tu.fit("turbo", 7) == "No such part" and tu.fit("wings", 1) == "No such part")
	check(g, "jets need a bottle", tu.fit("nos_shot", 2) == "Fit a bottle first")
	check(g, "bottle then jets", tu.fit("nos_bottle", 3) == "" and tu.fit("nos_shot", 1) == "" and car.mods.nos_capacity == 20.0 and car.mods.nos_shot_kw == 55.0
		and is_equal_approx(car.nos_fraction, 1.0))
	check(g, "ride height", tu.set_ride(-0.18) == "" and absf(car.ride_drop - 0.070) < 0.002 and car.camber < 0.0 and car._scrape_rays.size() == 5
		and tu.set_ride(-0.18) == "Already set", "(asked -180 mm, the civic sits %.0f mm lower)" % (car.ride_drop * 1000.0))
	car.damage = 0.03          # the sills touching as the body drops onto its new springs
	tu._physics_process(0.1)
	var held: float = car.damage
	tu._physics_process(2.0)
	car.damage = 4.0
	tu._physics_process(0.1)
	check(g, "settling after a fit is not damage; a knock afterwards is", is_zero_approx(held) and is_equal_approx(car.damage, 4.0) and not tu.is_physics_processing())
	car.damage = 0.0
	check(g, "ride height is clamped to the range", tu.set_ride(0.5) == "" and is_equal_approx(car.mods.ride_height_offset, 0.05) and tu.set_ride(-3.0) == "" and is_equal_approx(car.mods.ride_height_offset, -0.18))
	car.mods.nos_remaining = 5.0
	check(g, "free refill", tu.refill() == "" and car.mods.nos_remaining == 20.0 and car.boost.nos_remaining == 20.0 and tu.refill() == "The bottle is full"
		and log[-1][0] == "refill" and absf(float(log[-1][1]) - 15.0) < 0.001 and int(log[-1][2]) == 0)
	check(g, "back to standard", tu.strip() == "" and car.mods == null and car.boost == null and is_equal_approx(car.top_speed, car.spec.top_speed) and car._scrape_rays.is_empty())
	check(g, "no bottle, no refill", tu.refill() == "No bottle fitted")
	car.wrecked = true
	check(g, "not on a wreck", tu.fit("tyres", 1) == "Repair it first")
	car.wrecked = false
	# the overlay
	check(g, "free overlay opens with the car stopped", tu.toggle_free() == "" and tu.is_open and not tu.charge and car.auto_input and car.handbrake)
	await process_frame
	var n_buttons: int = tu.menu_buttons().size()
	check(g, "menu has a button for every level", n_buttons >= 26 + 2, "(%d buttons)" % n_buttons)
	check(g, "nothing is priced in free roam", tu.button("Stage 2") != null and tu.button("Stage 2").text == "Stage 2" and tu.button("Set up") == null)
	check(g, "press Stage 2", _press(tu, "Stage 2") and car.mods != null and car.mods.turbo_stage == 2)
	await process_frame
	check(g, "the fitted level is marked and cannot be pressed", tu.button("Stage 2") != null and tu.button("Stage 2").disabled and not tu.button("Stage 1").disabled)
	check(g, "the focus stays on what was pressed, not on what would strip it", tu._first == tu.button("Stage 2"), "(%s)" % tu._first.text)
	check(g, "read-out follows the press", tu._road.text.contains("->") and tu._road.text.contains("12 psi"))
	var sl: HSlider = tu.ride_slider()
	sl.value = -0.04
	check(g, "the slider lowers the car as it moves", is_equal_approx(car.mods.ride_height_offset, -0.04) and absf(car.ride_drop - 0.04) < 0.001 and tu._ride_lbl.text.begins_with("-40 mm"))
	sl.value = -0.15
	check(g, "the slider says where the car bottoms out", tu._ride_lbl.text.contains("bottoms out at -70 mm"), "(%s)" % tu._ride_lbl.text)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	tu._input(esc)
	await process_frame
	check(g, "Esc shuts it and hands the car back", not tu.is_open and tu.menu_buttons().is_empty() and not car.auto_input and not car.handbrake)
	if not InputMap.has_action(&"tune"):
		InputMap.add_action(&"tune")       # the row controls.gd is to gain
	var key := InputEventAction.new()
	key.action = &"tune"
	key.pressed = true
	tu._input(key)
	check(g, "the tune key opens the free overlay", tu.is_open and not tu.charge)
	tu._input(key)
	await process_frame
	check(g, "and shuts it", not tu.is_open)
	for busy in ["aerial", "waiting_spawn"]:
		game.set(busy, true)
		tu._input(key)
		check(g, "the key does nothing while %s" % busy, not tu.is_open)
		game.set(busy, false)
	var phone := FakePhone.new()
	game.add_child(phone)
	game.phone = phone
	tu._input(key)
	check(g, "the phone waits while it is open", tu.is_open and phone.hold)
	var had_pause := InputMap.has_action(&"pause")
	if not had_pause:
		InputMap.add_action(&"pause")
	var start := InputEventAction.new()
	start.action = &"pause"
	start.pressed = true
	tu._input(start)
	await process_frame
	check(g, "the pause button shuts it, and the phone is let go", not tu.is_open and not phone.hold)
	if not had_pause:
		InputMap.erase_action(&"pause")
	car.freeze = false
	car.linear_velocity = Vector3(0.0, 0.0, 9.0)
	tu._input(key)
	check(g, "not while the car is moving", not tu.is_open and game.said == "Stop the car first", "(%s)" % game.said)
	car.linear_velocity = Vector3.ZERO
	car.freeze = true
	InputMap.erase_action(&"tune")
	tu.set_story_mode(true)
	check(g, "no free overlay in story mode", tu.toggle_free() == "Tune at the lock-up" and not tu.is_open)
	tu.set_story_mode(false)
	ce.drive = false
	check(g, "nor on foot", tu.toggle_free() == "Get in the car")
	ce.drive = true
	tu.strip()

	# ---------- the bay at the lock-up: money ----------
	var ms := FakeMissions.new()
	game.add_child(ms)
	game.missions = ms
	var gar: Node = Garage.new()
	game.add_child(gar)
	gar.setup(game)
	game.garage = gar
	gar.data()
	tu.charge = true
	ms.save.money = 400
	check(g, "lock-up: not enough money", tu.fit("turbo", 1) == "Not enough money (£450)" and car.mods == null and ms.money() == 400)
	ms.save.money = 3000
	var w0 := ms.writes
	check(g, "lock-up: stage 1 costs £450", tu.fit("turbo", 1) == "" and ms.money() == 2550 and car.mods.turbo_stage == 1 and log[-1] == ["turbo", 1, 450] and ms.writes > w0)
	var entry: Dictionary = gar.data().owned[int(gar.data().current)]
	check(g, "the owned car keeps its mods", entry.get("mods") is Dictionary and int(entry.mods.get("turbo", 0)) == 1)
	check(g, "stage 2 costs the difference", tu.price("turbo", 2) == 650 and tu.fit("turbo", 2) == "" and ms.money() == 1900)
	check(g, "back to stage 1 is free, no refund", tu.fit("turbo", 1) == "" and ms.money() == 1900 and car.mods.turbo_stage == 1)
	check(g, "medium bottle £320, full", tu.fit("nos_bottle", 2) == "" and ms.money() == 1580 and car.mods.nos_remaining == 14.0)
	car.mods.nos_remaining = 4.0
	car.boost.nos_remaining = 4.0
	check(g, "refill charges for the gas added", tu.refill_cost() == 50 and tu.refill() == "" and ms.money() == 1530 and car.mods.nos_remaining == 14.0
		and log[-1][0] == "refill" and absf(float(log[-1][1]) - 10.0) < 0.001 and int(log[-1][2]) == 50, "(10 s of gas, £%d)" % int(log[-1][2]))
	check(g, "a full bottle costs nothing more", tu.refill() == "The bottle is full" and ms.money() == 1530 and tu.refill_cost() == 0)
	check(g, "ride set-up £120", tu.set_ride(-0.03) == "" and ms.money() == 1410 and is_equal_approx(car.mods.ride_height_offset, -0.03))
	ms.save.money = 60
	check(g, "cannot afford a refill", (func() -> bool:
		car.mods.nos_remaining = 0.0
		return tu.refill() == "Not enough money (£70)" and car.mods.nos_remaining == 0.0 and ms.money() == 60).call())
	car.mods.nos_remaining = 14.0
	entry = gar.data().owned[int(gar.data().current)]
	var back := Mods.from_dict(JSON.parse_string(JSON.stringify(entry.mods))) as Mods
	check(g, "saved mods read back the same", back.turbo_stage == 1 and back.nos_capacity == 14.0 and is_equal_approx(back.ride_height_offset, -0.03)
		and back.to_dict().hash() == car.mods.to_dict().hash(), str(entry.mods))
	ms.active = {"id": "job"}
	check(g, "not during a job", tu.fit("tyres", 1) == "Not during a job")
	ms.active = {}
	car.global_position = Vector3(Garage.BAY.x + 200.0, 5.0, Garage.BAY.y)
	check(g, "the car must be at the lock-up", tu.fit("tyres", 1) == "Bring the car to the lock-up")
	car.global_position = Vector3(Garage.BAY.x, 5.0, Garage.BAY.y)
	ms.save.money = 1000
	tu.charge = false
	car.mods.nos_remaining = 0.0
	tu.open(true)
	await process_frame
	check(g, "lock-up menu shows prices and the money", tu.is_open and tu.charge and tu._title.text.contains("£1000") and tu.button("Stage 2  £650") != null
		and tu.button("Stage 3  £1950") != null and tu.button("Stage 3").disabled and tu.button("Set up £120") != null and tu.button("Refill £70") != null)
	check(g, "buy through the menu", _press(tu, "Sport  £220") and ms.money() == 780 and car.mods.tyres == 2)
	await process_frame
	var before: float = car.mods.ride_height_offset
	tu.ride_slider().value = -0.1
	check(g, "at the lock-up the slider only previews", is_equal_approx(car.mods.ride_height_offset, before) and ms.money() == 780 and tu._road.text.contains("Ride -70 mm"))
	check(g, "Set up fits what the slider shows", _press(tu, "Set up") and is_equal_approx(car.mods.ride_height_offset, -0.1) and ms.money() == 660)
	await process_frame
	# taking a paid part off: the button has to be pressed twice
	check(g, "taking a part off asks first", _press(tu, "Road") and car.mods.tyres == 2 and tu._msg.text.contains("Press again"), "(%s)" % tu._msg.text)
	await process_frame
	check(g, "the second press does it, for nothing", _press(tu, "Road") and car.mods.tyres == 1 and ms.money() == 660)
	await process_frame
	check(g, "Back to standard asks first too", _press(tu, "Back to standard") and car.mods != null and car.mods.turbo_stage == 1)
	await process_frame
	check(g, "another button forgets the question", _press(tu, "Sport  £130") and car.mods.tyres == 2 and ms.money() == 530
		and _press(tu, "Back to standard") and car.mods != null)
	await process_frame
	var dimmer: Control = null
	for ch in tu._layer.get_children():
		if ch is ColorRect:
			dimmer = ch
	check(g, "the lock-up's menu underneath cannot be clicked", dimmer != null and dimmer.mouse_filter == Control.MOUSE_FILTER_STOP
		and dimmer.anchor_right == 1.0 and dimmer.anchor_bottom == 1.0 and tu._layer.get_child(0) == dimmer)
	tu.close()
	await process_frame
	check(g, "closed", not tu.is_open and tu._layer == null)
	# the free overlay leaves the story's lock-up alone
	entry = gar.data().owned[int(gar.data().current)]
	var saved_hash: int = (entry.mods as Dictionary).hash()
	var cur0 := int(gar.data().current)
	var w1 := ms.writes
	tu.charge = false
	check(g, "free overlay: the lock-up's list is not written", tu.fit("brakes", 3) == "" and car.mods.brakes == 3 and (entry.mods as Dictionary).hash() == saved_hash
		and int(gar.data().current) == cur0 and ms.writes == w1 and ms.money() == 530)
	car.set_mods(Mods.from_dict(entry.mods) as Mods)
	# a car that is not the player's own (taken in the street): nothing is sold for it
	tu.charge = true
	gar.data().current = -1
	check(g, "lock-up: only an owned car is tuned", tu.fit("brakes", 1) == "Only a car from your lock-up can be tuned" and ms.money() == 530
		and tu.set_ride(0.0) == "Only a car from your lock-up can be tuned" and tu.refill() == "Only a car from your lock-up can be tuned")
	gar.data().current = cur0
	car.style = "golf"
	check(g, "nor a car of another style than the one taken out", tu.fit("brakes", 1) == "Only a car from your lock-up can be tuned" and ms.money() == 530)
	car.style = "civic"
	check(g, "the owned car again", tu.fit("brakes", 1) == "" and ms.money() == 450 and int(gar.data().owned[cur0].mods.get("brakes", 0)) == 1)
	tu.charge = false
	# opened from the lock-up's own menu (its Tune button), and that menu shut underneath it (a teleport)
	gar.close_menu()           # (it opened by itself when the car was found standing in the bay)
	await process_frame
	car.auto_input = false
	gar.open_menu()
	await process_frame
	tu.open(true)
	await process_frame
	check(g, "over the lock-up's menu", gar.is_open and tu.is_open and tu.charge and car.auto_input and tu._layer.layer > gar._layer.layer)
	gar.close_menu()
	await process_frame
	check(g, "the lock-up shutting shuts the bay and hands the car back", not gar.is_open and not tu.is_open and not car.auto_input and not car.handbrake
		and not gar.is_connected("closed", tu.close))
	gar.open_menu()
	await process_frame
	tu.open(true)
	tu.close()
	await process_frame
	check(g, "Done goes back to the lock-up's menu, the car still held", gar.is_open and not tu.is_open and car.auto_input and not gar.is_connected("closed", tu.close))
	gar.close_menu()
	await process_frame
	check(g, "and the lock-up hands it back", not car.auto_input)
	# starting a story slot: free-roam parts do not ride in, the slot's own do
	var own: Dictionary = gar.data().owned[cur0].mods
	car.set_mods(_mods({"turbo": 3, "tyres": 3, "nos_cap": 20.0, "nos_left": 20.0}))
	tu.refit_owned()
	check(g, "a story start fits what the slot's lock-up says", car.mods != null and car.mods.to_dict().hash() == (Mods.from_dict(own) as Mods).to_dict().hash()
		and car.mods.turbo_stage == 1 and car.mods.tyres == 2)
	gar.data().current = -1
	tu.refit_owned()
	check(g, "a car that is not the slot's own starts standard", car.mods == null)
	gar.data().current = cur0
	tu.refit_owned()
	check(g, "the slot's own car again", car.mods != null and car.mods.turbo_stage == 1)
	var full: float = car.mods.nos_capacity
	car.mods.nos_remaining = 3.0
	var live: Mods = car.mods
	tu.refit_owned()
	check(g, "the same parts already on the car: its bottle is not topped up", full > 3.0 and car.mods == live and car.mods.nos_remaining == 3.0
		and float(gar.data().owned[cur0].mods.get("nos_left", -1.0)) == 3.0)
	car.mods.nos_remaining = full
	tu.refit_owned()

	# ---------- the roof gun ----------
	tu.charge = true
	ms.save.money = 5000
	check(g, "light gun £600, belt full", tu.fit("gun", 1) == "" and ms.money() == 4400 and Guns.of(car) != null and Guns.of(car).gun == 1
		and Guns.of(car).ammo == Guns.full_load("gun", 1))
	check(g, "heavy gun costs the difference", tu.price("gun", 3) == 2300 and tu.fit("gun", 3) == "" and ms.money() == 2100
		and int(gar.data().owned[cur0].mods.weapons.gun) == 3)
	check(g, "a full belt is not sold", tu.rounds_cost() == 0 and tu.buy_rounds() == "The belt is full" and ms.money() == 2100)
	for i in 100:
		Guns.of(car)._take_round("gun")
	check(g, "rounds fired come off the car's own state", int(car.mods.weapons.ammo) == Guns.full_load("gun", 3) - 100, str(car.mods.weapons))
	live = car.mods
	tu.refit_owned()
	check(g, "continuing does not reload it", car.mods == live and int(gar.data().owned[cur0].mods.weapons.ammo) == Guns.full_load("gun", 3) - 100)
	ms.save.money = 39
	check(g, "100 rounds cost £40", tu.rounds_cost() == 40 and tu.buy_rounds() == "Not enough money (£40)" and ms.money() == 39)
	ms.save.money = 1000
	tu.open(true)
	await process_frame
	check(g, "the menu sells the rounds", _press(tu, "Rounds £40") and ms.money() == 960 and Guns.of(car).ammo == Guns.full_load("gun", 3)
		and int(gar.data().owned[cur0].mods.weapons.ammo) == Guns.full_load("gun", 3))
	await process_frame
	check(g, "and then says the belt is full", tu.button("Belt full") != null and tu.button("Belt full").disabled)
	tu.close()
	# free roam's free parts do not get into the lock-up's list
	var paid: Dictionary = (gar.data().owned[cur0].mods as Dictionary).duplicate(true)
	tu.charge = false
	check(g, "free: remap, gun off", tu.fit("remap", 2) == "" and tu.fit("gun", 0) == "" and not Guns.of(car).is_armed())
	gar.sync_current()
	check(g, "the lock-up looking at the car does not save free parts", (gar.data().owned[cur0].mods as Dictionary).hash() == paid.hash())
	gar.close_menu()
	gar.open_menu()
	await process_frame
	tu.open(true)
	await process_frame
	check(g, "the paying bay starts from what was paid for", car.mods.remap == int(paid.remap) and Guns.of(car).gun == 3 and ms.money() == 960
		and tu._msg.text.contains("Free-roam parts are off"), "(%s)" % tu._msg.text)
	check(g, "the menu underneath takes no keys", gar.menu_buttons().all(func(b: Button) -> bool: return b.focus_mode == Control.FOCUS_NONE))
	tu.close()
	await process_frame
	check(g, "and takes them again afterwards", gar.menu_buttons().all(func(b: Button) -> bool: return b.focus_mode == Control.FOCUS_ALL))
	gar.close_menu()
	# free roam's gun is the same as the paid one, but its rounds were free
	car.mods.weapons.ammo = 50
	gar.sync_current()
	tu.charge = false
	check(g, "free: the belt filled for nothing", tu.buy_rounds() == "" and int(car.mods.weapons.ammo) == Guns.full_load("gun", 3))
	tu.open(true)
	check(g, "free rounds are not kept at the lock-up", Guns.of(car).ammo == 50 and int(gar.data().owned[cur0].mods.weapons.ammo) == 50)
	tu.close()
	await process_frame
	paid = (gar.data().owned[cur0].mods as Dictionary).duplicate(true)
	# a stolen car just like ours
	tu.charge = true
	car.set_meta("lockup_i", -1)
	check(g, "a stolen lookalike is not tuned as ours", tu.fit("brakes", 3) == "Only a car from your lock-up can be tuned")
	tu.refit_owned()
	check(g, "nor given our parts when the story starts", car.mods == null and not Guns.of(car).is_armed() and (gar.data().owned[cur0].mods as Dictionary).hash() == paid.hash())
	car.remove_meta("lockup_i")
	gar.data().current = cur0
	tu.charge = false

	# ---------- the boost gauge ----------
	g = "boost_hud"
	car.set_mods(null)
	var r0: Dictionary = BoostHud.read(car)
	check(g, "standard car: nothing to show", not r0.boost and not r0.nos)
	check(g, "no car: nothing to show", not BoostHud.read(null).boost)
	car.set_mods(_mods({"turbo": 2, "nos_cap": 14.0, "nos_left": 7.0}))
	car.boost_psi = 6.0
	var r1: Dictionary = BoostHud.read(car)
	check(g, "turbo and bottle: both shown", r1.boost and r1.nos and is_equal_approx(float(r1.full), 12.0) and is_equal_approx(float(r1.frac), 0.5)
		and is_equal_approx(float(r1.nos_frac), 0.5) and not r1.nos_on and not r1.hot)
	check(g, "needle sweeps 240 degrees", is_equal_approx(BoostHud.needle_angle(0.0), deg_to_rad(150.0)) and is_equal_approx(BoostHud.needle_angle(1.0), deg_to_rad(390.0))
		and is_equal_approx(BoostHud.needle_angle(0.5), deg_to_rad(270.0)) and is_equal_approx(BoostHud.needle_angle(7.0), deg_to_rad(390.0)))
	car.heat = 0.85
	car.nos_active = true
	var r2: Dictionary = BoostHud.read(car)
	check(g, "hot at 0.8, nitrous flowing", r2.hot and not r2.cut and r2.nos_on)
	car.heat = 1.0
	check(g, "cut at 1.0", bool(BoostHud.read(car).cut))
	check(g, "redraw only on a visible change", BoostHud.changed({}, r1) and not BoostHud.changed(r1, r1.duplicate()) and BoostHud.changed(r1, r2)
		and (func() -> bool:
			var a := r1.duplicate()
			a.psi = 6.05
			var b := r1.duplicate()
			b.psi = 6.3
			var c := r1.duplicate()
			c.nos_frac = 0.48
			return not BoostHud.changed(r1, a) and BoostHud.changed(r1, b) and BoostHud.changed(r1, c)).call())
	car.set_mods(_mods({"nos_cap": 8.0, "nos_left": 8.0}))
	var r3: Dictionary = BoostHud.read(car)
	check(g, "bottle only: bar without the gauge", r3.nos and not r3.boost and is_equal_approx(float(r3.nos_frac), 1.0))
	var hudn: Control = BoostHud.new()
	game.hud.add_child(hudn)
	hudn.car = car
	await process_frame
	await process_frame
	check(g, "on the HUD it shows for a tuned car", hudn.visible and hudn.custom_minimum_size == BoostHud.SIZE and hudn.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	car.set_mods(null)
	await process_frame
	await process_frame
	check(g, "and hides for a standard one", not hudn.visible)
	car.set_mods(_mods({"turbo": 1}))
	await process_frame
	await process_frame
	check(g, "and comes back when a turbo is fitted", hudn.visible)

	for k in ["tuning", "boost_hud"]:
		print("TEST %s %s (%d failed of %d checks)" % [k, "PASS" if fails[k] == 0 else "FAIL", fails[k], counts[k]])
	quit(0 if fails.tuning + fails.boost_hud == 0 else 1)
