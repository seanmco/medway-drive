extends SceneTree
## Script-driven karts on the circuit (2.8.0): one kart alone for some laps, then whole races at every level, flat and on hills.
##   godot --headless --path . --fixed-fps 120 --script res://tools/kart_lap_test.gd      (own APPDATA)
##   -- --quick    the lap alone       -- --track=<file in data/karts>
const Session = preload("res://scripts/karts/kart_session.gd")
const Track = preload("res://scripts/karts/kart_track.gd")
const Times = preload("res://scripts/karts/kart_times.gd")
const Controls = preload("res://scripts/controls.gd")
var bad := 0


func _initialize() -> void:
	Times.use("user://kart_times_test.json")
	_run.call_deferred()


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST kartlap_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func open(file: String, hills := 0.0) -> Track:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/karts/%s.json" % file))
	d.origin = [300.0, 20.0, -500.0]          # not at the origin and turned: nothing may count on that
	d.yaw = 35.0
	if hills > 0.0:
		d.id += "_hills"
		for p in d.points:
			p[1] = hills * (sin(p[0] * 0.035) + cos(p[2] * 0.045 + 0.6))
			while p.size() < 5: p.append(0.0)
			p[4] = 3.0 * sin(p[0] * 0.05)
	var t := Track.new()
	return t if t.read(d) else null


func session(t: Track, o: Dictionary) -> Session:
	var s := Session.new()
	root.add_child(s)
	o.looks = false
	s.setup(t, o)
	s.race.rng.seed = 5
	return s


func alone(t: Track, tag: String) -> void:
	for lv in 3:
		var s := session(t, {"karts": 1, "level": lv, "laps": 3})
		s.autopilot = true
		await physics_frame
		s.race_now()
		var top := 0.0
		var off := 0.0
		var n := 0
		while s.race.state != "over" and n < 120 * 400:
			await physics_frame
			n += 1
			top = maxf(top, s.karts[0].linear_velocity.length() * 3.6)
			if s.race.state == "race": off = maxf(off, absf(s.race.karts[0].where.off) - t.half[s.race.karts[0].where.i])
		var k: Dictionary = s.race.karts[0]
		check("%s_alone_%s" % [tag, s.ais[0].skill.name], k.done and s.resets == 0 and off < 0.7, "laps %s, plan %.1f s, top %.1f km/h, %.2f m over the edge at most, %d put back, %d mistakes" % [
			str(k.times.map(func(x: float) -> String: return "%.2f" % x)), s.ais[0].plan_time(), top, off, s.resets, s.ais[0].mistakes])
		s.queue_free()
		await physics_frame


func races(t: Track, tag: String, levels: Array) -> void:
	for lv in levels:
		var s := session(t, {"karts": 8, "level": lv, "laps": 4})
		s.autopilot = true
		await physics_frame
		s.race_now()
		var n := 0
		var swaps := 0
		var was: Array = []
		var knocks := 0
		var hard := 0.0
		var turned := {}
		var pv := []
		for k in s.karts: pv.append(Vector3.ZERO)
		var tick := 0
		while s.race.state != "over" and n < 120 * 500:
			await physics_frame
			n += 1
			tick = maxi(tick, s.tick_us) if n > 200 else 0
			if s.race.state == "race" and s.race.clock > 8.0 and n % 60 == 0:
				if not was.is_empty() and was != s.race.order: swaps += 1
				was = s.race.order.duplicate()
			for i in 8:
				var dv := (s.karts[i].linear_velocity - (pv[i] as Vector3)).length()
				if s.race.state == "race" and dv > 0.8:
					knocks += 1
					if dv > 2.0: print("  knock %.1f m/s kart %d at %.0f m, %.1f off, was %.1f m/s, put back so far %d, race clock %.1f" % [dv, i, s.race.karts[i].s, s.race.karts[i].where.off, (pv[i] as Vector3).length(), s.resets, s.race.clock])
					hard = maxf(hard, dv)
				pv[i] = s.karts[i].linear_velocity
				if s.race.state == "race" and s.karts[i].linear_velocity.length() > 3.0:
					var a := rad_to_deg(s.karts[i].fwd().angle_to(t.dir[s.race.karts[i].where.i]))
					if a > 50.0 and n - int(turned.get(i, -999)) > 240: print("  kart %d stands %.0f deg across at %.0f m, %.1f off, %.1f m/s, clock %.1f" % [i, a, s.race.karts[i].s, s.race.karts[i].where.off, s.karts[i].linear_velocity.length(), s.race.clock])
					if a > 50.0: turned[i] = n
		var home := 0
		var best := []
		for k in s.race.karts:
			home += int(k.done)
			best.append("%.1f" % k.best)
		check("%s_race_%s" % [tag, s.ais[0].skill.name], home == 8 and s.resets <= 3, "%d of 8 home in %.0f s, best laps %s, %d changes of order, %d put back, %d knocks (hardest %.1f m/s)" % [
			home, s.race.clock, str(best), swaps, s.resets, knocks, hard])
		s.queue_free()
		await physics_frame


## Somebody creeping round and somebody standing on the racing line: the others go past without a knock.
func passing(t: Track) -> void:
	for still in [false, true]:
		var s := session(t, {"karts": 5, "level": 2, "laps": 2})
		await physics_frame
		s.race_now()
		while s.race.state == "lights": await physics_frame
		var k := s.karts[0]
		var spot := 0.0
		if still:
			spot = 60.0
			k.place(t.at(spot, s.ais[1]._at(s.ais[1].line, spot)) + Vector3.UP * 0.03, t.along(spot))
			s.race.moved(0)
		var pv := []
		for q in s.karts: pv.append(q.linear_velocity)
		var hard := 0.0
		var past := 0
		for n in 120 * 75:
			if not still:
				# the player's kart, slowly along the quick line, and never out of the way
				var w: Dictionary = s.race.karts[0].where
				if not w.is_empty():
					s.ais[0].drive(1.0 / 120.0, w, [])
					k.throttle_in = minf(k.throttle_in, 1.0 if k.linear_velocity.length() < 7.0 else 0.0)
				k.auto_input = true
			else: k.brake_hold = true
			await physics_frame
			for i in 5:
				hard = maxf(hard, (s.karts[i].linear_velocity - (pv[i] as Vector3)).length()) if n > 30 else 0.0
				pv[i] = s.karts[i].linear_velocity
			past = 0
			for i in range(1, 5): past += int(s.race.progress(i) > s.race.progress(0) + 20.0)
			if past == 4: break
		check("pass_%s" % ("standing" if still else "slow"), past == 4 and hard < 2.0 and s.resets == 0, "%d of 4 past in %.0f s, hardest knock %.1f m/s" % [past, s.race.clock, hard])
		s.queue_free()
		await physics_frame


## The player's kart driven through the game's own actions with keys that are only down or up, no in-between.
func keyboard(t: Track) -> void:
	Controls.setup()
	var s := session(t, {"karts": 1, "level": 1, "laps": 2})
	await physics_frame
	s.race_now()
	var k := s.karts[0]
	var off := 0.0
	var n := 0
	while s.race.state != "over" and n < 120 * 250:
		n += 1
		if s.race.state == "race":
			s.ais[0].drive(1.0 / 120.0, s.race.karts[0].where, [])
			for a in [[&"accelerate", k.throttle_in > 0.3], [&"brake", k.brake_in > 0.25], [&"steer_left", k.steer_in > 0.4], [&"steer_right", k.steer_in < -0.4]]:
				if a[1]: Input.action_press(a[0])
				else: Input.action_release(a[0])
			off = maxf(off, absf(s.race.karts[0].where.off) - t.half[s.race.karts[0].where.i])
		await physics_frame
	for a in [&"accelerate", &"brake", &"steer_left", &"steer_right"]: Input.action_release(a)
	check("keys_only", s.race.karts[0].done and s.resets == 0 and off < 1.0, "laps %s, %.2f m over the edge at most, %d put back" % [
		str(s.race.karts[0].times.map(func(x: float) -> String: return "%.2f" % x)), off, s.resets])
	s.queue_free()
	await physics_frame


func _run() -> void:
	var file := "duckmore_provisional"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--track="): file = a.substr(8)
	var t := open(file)
	if not "--races" in OS.get_cmdline_user_args():
		await alone(t, "flat")
		await keyboard(t)
	if not "--quick" in OS.get_cmdline_user_args():
		await passing(t)
		await races(t, "flat", [0, 1, 2])
		var h := open(file, 2.6)
		var lo := INF
		var hi := -INF
		var steep := 0.0
		for i in h.count():
			lo = minf(lo, h.pos[i].y)
			hi = maxf(hi, h.pos[i].y)
			steep = maxf(steep, absf(h.dir[i].y))
		check("hills_are_hills", hi - lo > 5.0, "%.1f m up and down, %.0f %% at the steepest" % [hi - lo, steep * 100.0])
		await alone(h, "hills")
		await races(h, "hills", [1])
		await alone(open("duckmore_heights"), "own_heights")
	print("TEST kart_lap %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(1 if bad else 0)
