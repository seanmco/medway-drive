extends SceneTree
## The rules of the kart circuit (2.8.0) without a kart: points moved along the line. Lights, false start, laps, checkpoints,
## wrong way, places, finish, time limit, restart, put back; best times and the game save, old saves too.
##   godot --headless --path . --script res://tools/kart_rules_test.gd      (own APPDATA)
const Race = preload("res://scripts/karts/kart_race.gd")
const Track = preload("res://scripts/karts/kart_track.gd")
const Times = preload("res://scripts/karts/kart_times.gd")
const Save = preload("res://scripts/savegame.gd")
const DT := 1.0 / 60.0
var bad := 0
var t: Track
var r: Race
var s := []            # metres of each
var off := []
var v := []
var log_ := []


func _initialize() -> void: _run.call_deferred()


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST kartrules_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func fresh(n: int) -> void:
	r = Race.new()
	r.setup(t)
	r.rng.seed = 3
	s = []; off = []; v = []; log_ = []
	for i in n:
		r.add("k%d" % i, i == 0)
		var g := t.grid(i)
		s.append(g[0]); off.append(g[1]); v.append(0.0)
	r.started.connect(func() -> void: log_.append("green"))
	r.false_start.connect(func(k: int) -> void: log_.append("jump %d" % k))
	r.missed.connect(func(k: int) -> void: log_.append("missed %d" % k))
	r.lap_done.connect(func(k: int, l: int, _x: float, _b: bool) -> void: log_.append("lap %d %d" % [k, l]))
	r.finished.connect(func(k: int, p: int, _x: float) -> void: log_.append("home %d %d" % [k, p]))
	r.over.connect(func() -> void: log_.append("over"))


func tick() -> void:
	var at := []
	var vel := []
	for i in s.size():
		s[i] = t.ring(s[i] + v[i] * DT)
		at.append(t.at(s[i], off[i]) + t.up(s[i]) * 0.02)
		vel.append(t.along(s[i]) * v[i])
	r.step(DT, at, vel)


func run(sec: float) -> void:
	for i in int(sec / DT): tick()


func until(f: Callable, most := 400.0) -> bool:
	for i in int(most / DT):
		if f.call(): return true
		tick()
	return f.call()


## A computer driver to and fro at a wall (0.9 s at the wall, 0.9 s off it again): he must be put back.
func _wedged() -> void:
	var k = load("res://scripts/karts/kart.gd").new()
	k.auto_input = true
	k.freeze = true
	root.add_child(k)
	var a = load("res://scripts/karts/kart_ai.gd").new()
	a.setup(k, t, 1, 5)
	var told := [0]
	k.put_back.connect(func(_k: Node3D) -> void: told[0] += 1)
	var x := t.stand(120.0, t.half_at(120.0) + 3.0)
	k.global_transform = x
	var sec := 0.0
	while told[0] == 0 and sec < 30.0:
		k.linear_velocity = x.basis.z * (0.0 if fmod(sec, 1.8) < 0.9 else -1.5)
		a.drive(DT, t.find(x.origin, 120), [])
		sec += DT
	check("wedged_driver_put_back", told[0] == 1 and sec > 5.0 and sec < 8.0, "%.1f s" % sec)
	k.queue_free()


func _run() -> void:
	Times.use("user://kart_times_rules.json")
	if FileAccess.file_exists(Times.path): DirAccess.remove_absolute(Times.path)
	t = Track.open("duckmore_provisional")
	# lights
	fresh(3)
	var seen := []
	r.lamps.connect(func(n: int, g: bool) -> void: seen.append([n, g]))
	r.grid_up(3)
	until(func() -> bool: return r.state == "race", 20.0)
	check("lights", seen == [[0, false], [1, false], [2, false], [3, false], [4, false], [5, false], [0, true]], str(seen))
	var holds := {}
	for i in 12:
		r.grid_up(3)
		var n := 0
		while r.state == "lights":
			tick()
			n += 1
		holds[n / 6] = true
		if n * DT < 5.8 or n * DT > 7.5: check("light_time", false, "%.2f s" % (n * DT))
	check("green_not_the_same", holds.size() > 5)
	# a race: laps, places, finish
	fresh(3)
	r.grid_up(3)
	until(func() -> bool: return r.state == "race")
	check("no_false_start", not log_.has("jump 0"))
	v = [15.0, 14.0, 12.0]
	run(20.0)
	check("place", r.place_of(0) == 1 and r.place_of(1) == 2 and r.place_of(2) == 3)
	check("lap_clock", absf(r.lap_time(0) - r.clock) < 0.001 and r.karts[0].lap == 1)
	v = [10.0, 17.0, 12.0]
	run(20.0)
	check("overtaken", r.place_of(1) == 1 and r.place_of(0) != 1, str(r.order))
	v = [18.0, 15.0, 5.0]
	until(func() -> bool: return r.karts[0].done)
	check("winner", r.karts[0].place == 1 and (r.karts[0].times as Array).size() == 3 and r.state == "race")
	var sum := 0.0
	for x in r.karts[0].times: sum += x
	check("laps_add_up", absf(sum - r.karts[0].total) < 0.02, "%.3f and %.3f s" % [sum, r.karts[0].total])
	check("best_lap", r.karts[0].best == (r.karts[0].times as Array).min())
	check("over", until(func() -> bool: return r.state == "over", 200.0) and r.karts[1].place == 2 and log_.count("over") == 1, "slow one done: %s" % r.karts[2].done)
	# nobody comes: time limit
	fresh(2)
	r.grid_up(1)
	until(func() -> bool: return r.state == "race")
	v = [15.0, 0.0]
	until(func() -> bool: return r.karts[0].done)
	var c0 := r.clock
	until(func() -> bool: return r.state == "over", 100.0)
	check("time_limit", r.state == "over" and absf(r.clock - c0 - Race.TIME_AFTER) < 0.1 and not r.karts[1].done and r.place_of(1) == 2)
	# false start: 5 s, once, and it costs the win
	fresh(2)
	r.grid_up(1)
	run(2.0)
	v = [1.0, 0.0]
	run(1.0)
	v = [0.0, 0.0]
	run(1.0)
	check("false_start", log_.count("jump 0") == 1 and r.karts[0].penalty == Race.PENALTY and log_.count("jump 1") == 0)
	until(func() -> bool: return r.state == "race")
	v = [15.0, 14.6]
	until(func() -> bool: return r.state == "over")
	check("penalty_counts", r.order[0] == 1, "%.2f against %.2f s" % [r.karts[0].total, r.karts[1].total])
	# the corner of the screen and the table agree after a penalty; the best lap is there without a record
	var hud = load("res://scripts/karts/kart_hud.gd").new()
	root.add_child(hud)
	fresh(4)
	r.grid_up(2)
	run(2.0)
	v = [1.0, 0.0, 0.0, 0.0]
	run(1.0)
	v = [0.0, 0.0, 0.0, 0.0]
	until(func() -> bool: return r.state == "race")
	v = [15.0, 14.8, 14.7, 10.0]
	run(1.0)
	hud.tick(DT, r, 0, -1.0, 0.0)
	check("corner_tells_the_penalty", "+5 s" in String(hud._rows["place"][1].text), hud._rows["place"][1].text)
	until(func() -> bool: return r.karts[0].done)
	hud.tick(DT, r, 0, -1.0, 0.0)
	check("corner_best_lap", hud._rows["best"][1].text == hud.clock(r.karts[0].best), hud._rows["best"][1].text)
	hud.tick(DT, r, 0, 2.0, 0.0)
	check("corner_best_is_the_record", hud._rows["best"][1].text == hud.clock(2.0), hud._rows["best"][1].text)
	until(func() -> bool: return r.state == "over")
	hud.tick(DT, r, 0, -1.0, 0.0)
	check("corner_place_as_the_table", r.order.find(0) == 2 and hud._rows["place"][1].text == "3 / 4" and r.karts[0].place == 3, "corner %s, table %d" % [hud._rows["place"][1].text, r.order.find(0) + 1])
	hud.queue_free()
	# rolled over the line before green
	fresh(2)
	r.grid_up(1)
	v = [2.0, 0.0]
	until(func() -> bool: return r.state == "race")
	v = [15.0, 14.0]
	run(3.0)
	check("over_line_early", r.karts[0].lap == 1 and r.karts[0].penalty > 0.0 and not r.karts[0].lost)
	check("early_one_finishes", until(func() -> bool: return r.karts[0].done, 100.0))
	# round the start line at the start (through the pit lane, say): put back before it, nothing gained, then counted as ever
	fresh(2)
	r.grid_up(1)
	until(func() -> bool: return r.state == "race")
	v = [15.0, 10.0]
	off[0] = t.half_at(0.0) + Race.MARGIN + 2.0
	until(func() -> bool: return t.ahead(0.0, s[0]) > 10.0, 10.0)
	off[0] = 0.0
	check("line_not_crossed", r.karts[0].lap == 0 and r.progress(0) <= 0.0 and r.place_of(1) == 1)
	until(func() -> bool: return r.karts[0].lost, 60.0)
	var b0 := r.reset_point(0)
	check("line_missed_is_told", r.karts[0].lost and log_.count("missed 0") == 1 and absf(t.ahead(0.0, b0[0]) + 3.0) < 0.1, str(b0))
	s[0] = b0[0]
	r.moved(0)
	run(1.0)
	check("then_counted", r.karts[0].lap == 1 and r.karts[0].next == 1 and not r.karts[0].lost and r.place_of(0) == 2)
	v = [10.0, 10.0]
	check("and_gets_home", until(func() -> bool: return r.state == "over", 200.0) and r.karts[0].done and r.karts[0].place == 2)
	_wedged()
	# checkpoints: cutting from the first to the seventh
	fresh(2)
	r.grid_up(2)
	until(func() -> bool: return r.state == "race")
	v = [15.0, 15.0]
	until(func() -> bool: return r.karts[0].next == 2)
	var p0 := r.progress(0)
	s[0] = t.ring(t.gates[4] - 6.0)
	run(2.0)
	check("cut_seen", r.karts[0].lost and log_.count("missed 0") == 1 and r.karts[0].next == 2)
	check("cut_gains_nothing", r.progress(0) <= t.gates[2] and r.progress(0) >= p0 - 1.0 and r.place_of(0) == 2)
	var back := r.reset_point(0)
	check("back_before_the_missed_one", back[0] > t.gates[1] and back[0] < t.gates[2])
	s[0] = back[0]
	r.moved(0)
	run(8.0)
	check("goes_on_after", not r.karts[0].lost and r.karts[0].next > 2)
	# cutting to the finish line: no lap
	fresh(1)
	r.practice()
	v = [15.0]
	until(func() -> bool: return r.karts[0].next == 3)
	s[0] = t.ring(-10.0)
	run(2.0)
	check("no_lap_for_a_cut", r.karts[0].times.is_empty())
	# back and forth over the line
	fresh(1)
	r.practice()
	for i in 6:
		v = [6.0 if i % 2 == 0 else -6.0]
		run(3.0)
	check("line_back_and_forth", r.karts[0].times.is_empty() and r.karts[0].lap <= 1)
	check("wrong_way", r.karts[0].wrong)
	v = [6.0]
	run(0.5)
	check("right_way", not r.karts[0].wrong)
	# a full lap backwards is none
	fresh(1)
	r.practice()
	v = [-15.0]
	run(70.0)
	check("backwards_no_lap", r.karts[0].times.is_empty())
	# practice laps
	fresh(1)
	r.practice()
	v = [15.0]
	run(t.length / 15.0 * 2.0 + 3.0)
	check("practice_laps", (r.karts[0].times as Array).size() == 2 and absf(float(r.karts[0].times[1]) - t.length / 15.0) < 0.4, str(r.karts[0].times))
	# restart in the middle: all new
	r.grid_up(4)
	check("restart", r.state == "lights" and r.karts[0].lap == 0 and r.karts[0].times.is_empty() and r.clock == 0.0 and r.laps == 4)

	# best times
	check("first_is_best", Times.put(t.id, 0, 61.5) and Times.put(t.id, 5, 310.0))
	check("slower_is_not", not Times.put(t.id, 0, 62.0) and Times.lap(t.id) == 61.5)
	check("nonsense", not Times.put(t.id, 0, 0.2) and not Times.put(t.id, 0, NAN) and not Times.put(t.id, 0, -4.0))
	Times.use(Times.path)
	check("from_disk", Times.lap(t.id) == 61.5 and Times.race(t.id, 5) == 310.0 and Times.race(t.id, 3) < 0.0)
	var d := Save.fresh()
	d.karts = Times.to_save()
	var txt := JSON.stringify(d)
	DirAccess.remove_absolute(Times.path)
	Times.use(Times.path)
	check("forgotten", Times.lap(t.id) < 0.0)
	var up := Save.upgrade(JSON.parse_string(txt))
	Times.from_save(up.karts)
	check("from_the_save", Times.lap(t.id) == 61.5 and Times.race(t.id, 5) == 310.0)
	var old := Save.fresh()
	old.erase("karts")
	old.money = 77
	up = Save.upgrade(JSON.parse_string(JSON.stringify(old)))
	Times.from_save(up.karts)
	check("old_save", int(up.money) == 77 and up.karts is Dictionary and up.karts.is_empty() and Times.lap(t.id) == 61.5 and int(up.version) == Save.VERSION)
	old.karts = "rubbish"
	up = Save.upgrade(JSON.parse_string(JSON.stringify(old)))
	Times.from_save(up.karts)
	Times.from_save({t.id: {"lap": "x", "race": {"a": 3}}, "b": 4})
	check("broken_save", Times.lap(t.id) == 61.5)
	var f := FileAccess.open(Times.path, FileAccess.WRITE)
	f.store_string("{half")
	f.close()
	Times.use(Times.path)
	check("broken_file", Times.lap(t.id) < 0.0 and Times.put(t.id, 0, 60.0))
	print("TEST kart_rules %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(1 if bad else 0)
