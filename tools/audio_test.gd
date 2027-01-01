extends SceneTree
## Headless test for the game's sound (scripts/audio, owner request 7).
## Run: Godot --headless --path . --script res://tools/audio_test.gd
## Checks: buses, every synthesised sound, engine pitch following rpm and the gearbox, the traffic voice limit and
## culling, doppler, the siren limit, ambience rules, the radio, the Kenney files, no allocation per frame and the
## CPU cost of a frame. Prints "TEST audio_<check> PASS/FAIL" lines and "TEST audio PASS/FAIL (n failed)".

const Synth = preload("res://scripts/audio/synth.gd")
const Music = preload("res://scripts/audio/music.gd")
const AudioManager = preload("res://scripts/audio/audio_manager.gd")
const EngineSound = preload("res://scripts/audio/engine_sound.gd")
const TrafficAudio = preload("res://scripts/audio/traffic_audio.gd")


class FakeCar extends Node3D:
	var alive := true
	var style := "hatch"
	var vmax := 30.0


class FakeTraffic extends Node:
	var cars: Array = []


class FakePolice extends Node:
	var sirens := false
	var units: Array = []


class FakeWanted extends Node:
	var level := 0


class FakeWeapons extends Node:
	signal shot(shooter: Node, from: Vector3, to: Vector3)
	var player_weapon := ""          # same field as scripts/weapons.gd


class FakeGame extends Node:
	var player: CharacterBody3D = null
	var weapons: Node = null


class FakeVehicle extends Node3D:
	var linear_velocity := Vector3.ZERO
	var driver_present := true
	var wrecked := false
	var throttle_in := 0.0
	var brake_in := 0.0
	var handbrake := false
	var top_speed := 50.0
	var style := "civic"
	var wheels: Array = []
	func fwd() -> Vector3:
		return -global_basis.z


var fails := 0
var passes := 0


func check(name: String, ok: bool, detail := "") -> void:
	if ok:
		passes += 1
		print("TEST audio_%s PASS %s" % [name, detail])
	else:
		fails += 1
		print("TEST audio_%s FAIL %s" % [name, detail])


func _initialize() -> void:
	_run.call_deferred()     # nodes must be inside the tree before they can play


func _run() -> void:
	AudioManager.Radio.composed = true      # the three stations of before, without the songs
	AudioManager.Radio.table = ""
	_test_synth()
	var mgr := AudioManager.new()
	mgr.set_process(false)
	root.add_child(mgr)
	mgr.setup(null, false)
	_test_buses()
	_test_engine(mgr)
	_test_traffic(mgr)
	_test_ambience(mgr)
	_test_radio(mgr)
	_test_files(mgr)
	_test_frame_cost(mgr)
	# a bare game node (no traffic, police, car_entry...): setup and a frame must not fail
	var g := Node.new()
	root.add_child(g)
	var m2 := AudioManager.new()
	m2.set_process(false)
	g.add_child(m2)
	m2.setup(g, false)
	m2.tick(0.016, Vector3.ZERO)
	check("bare_game", m2.vehicle_audio.vehicle == null and m2.traffic_audio.active_voices == 0)
	_test_hooks()
	print("TEST audio %s (%d failed, %d passed)" % ["PASS" if fails == 0 else "FAIL", fails, passes])
	quit(1 if fails > 0 else 0)


func _test_synth() -> void:
	var bad := []
	var t0 := Time.get_ticks_msec()
	for n in Synth.all_names():
		var s := Synth.make(n)
		var peak := 0.0
		var energy := 0.0
		for v in s:
			peak = maxf(peak, absf(v))
			energy += v * v
		var rms := sqrt(energy / maxf(1.0, s.size()))
		if s.size() < 100 or peak > 1.0 or rms < 0.01:
			bad.append("%s(size %d peak %.2f rms %.3f)" % [n, s.size(), peak, rms])
		elif Synth.is_loop(n) and absf(s[0] - s[s.size() - 1]) > 0.35:
			bad.append("%s(loop join %.2f)" % [n, absf(s[0] - s[s.size() - 1])])
	check("synth_all", bad.is_empty(), "%d sounds in %d ms %s" % [Synth.all_names().size(), Time.get_ticks_msec() - t0, str(bad)])
	var bar := Music.render(1, 1)
	var e := 0.0
	for v in bar:
		e += v * v
	check("music_render", bar.size() > 10000 and e / bar.size() > 0.001, "%d samples" % bar.size())
	check("stations_invented", Music.STATIONS.size() == 3)


func _test_buses() -> void:
	var missing := []
	for b in ["Music", "SFX", "Voices", "Ambience", "Places"]:
		var i := AudioServer.get_bus_index(b)
		if i == -1 or AudioServer.get_bus_send(i) != &"Master":
			missing.append(b)
	check("buses", missing.is_empty(), "missing %s" % str(missing))
	AudioManager.apply_volume("SFX", 0.5)
	check("bus_volume", absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")) - linear_to_db(0.5)) < 0.01)
	AudioManager.apply_volume("SFX", 0.9)


func _test_engine(mgr: Node) -> void:
	var e := EngineSound.new()
	root.add_child(e)
	e.setup("petrol", mgr.engine_streams("petrol"), "SFX")
	var rpms := [900.0, 1600.0, 2800.0, 4000.0, 5600.0, 6400.0]
	var loops := []
	var ok := true
	var prev_loop := -1
	for r in rpms:
		e.set_rpm(r, 0.5)
		var d := e.dominant_loop()
		loops.append(d)
		if d < prev_loop:
			ok = false
		prev_loop = d
	check("engine_loops_follow_rpm", ok and loops[0] == 0 and loops[-1] == 2, str(loops))
	# within one loop, pitch rises with rpm in proportion
	e.set_rpm(3000.0, 0.5)
	var p1: float = e.players[1].pitch_scale
	e.set_rpm(3600.0, 0.5)
	var p2: float = e.players[1].pitch_scale
	check("engine_pitch_follows_rpm", p2 > p1 and absf(p2 / p1 - 3600.0 / 3000.0) < 0.01, "%.3f -> %.3f" % [p1, p2])
	var playing := 0
	for p in e.players:
		if p.playing:
			playing += 1
	check("engine_max_two_loops", playing <= 2, "%d playing %s %s" % [playing, str(e.weights), str(e.players.map(func(q): return [q.playing, q.stream_paused]))])
	# gearbox: full throttle from rest climbs through the gears, rpm stays under the redline, drops at a shift
	e.set_profile("petrol", mgr.engine_streams("petrol"))
	var v := 0.0
	var max_rpm := 0.0
	var drops := 0
	var last := e.rpm
	var gears := 0
	for i in 2400:
		v = minf(v + 3.0 / 120.0, 55.0)
		var g0 := e.gear
		e.drive(v, 62.0, 1.0, 1.0 / 120.0)
		if e.gear > g0:
			gears += 1
		if e.rpm < last - 30.0:
			drops += 1
		last = e.rpm
		max_rpm = maxf(max_rpm, e.rpm)
	check("gearbox", e.gear >= 3 and max_rpm <= 6500.0 + 1.0 and drops > 0 and gears >= 3,
			"gear %d, upshifts %d, max rpm %.0f, rpm drops %d" % [e.gear, gears, max_rpm, drops])
	var low := EngineSound.rpm_for_speed(Synth.PROFILES.diesel, 2.0, 30.0)
	var high := EngineSound.rpm_for_speed(Synth.PROFILES.diesel, 6.5, 30.0)
	check("traffic_rpm_model", high > low and low >= 750.0, "%.0f -> %.0f" % [low, high])
	e.queue_free()


func _test_traffic(mgr: Node) -> void:
	var tr := FakeTraffic.new()
	root.add_child(tr)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 60:
		var c := FakeCar.new()
		c.style = ["hatch", "van", "bus", "gt", "suv"][i % 5]
		tr.add_child(c)
		var r := rng.randf_range(5.0, 60.0) if i < 30 else rng.randf_range(90.0, 400.0)
		var a := rng.randf() * TAU
		c.global_position = Vector3(cos(a) * r, 0, sin(a) * r)
		tr.cars.append(c)
	var ta: Node = mgr.traffic_audio
	ta.traffic = tr
	for k in 3:
		ta.update(0.25, Vector3.ZERO, Vector3.ZERO)
	var playing := 0
	var far := 0
	for i in ta.voices.size():
		if ta.voices[i].playing:
			playing += 1
		if ta.voice_car[i] != null and ta.voice_car[i].global_position.length() > TrafficAudio.CULL_DIST:
			far += 1
	check("voice_limit", ta.active_voices == TrafficAudio.MAX_VOICES and playing <= TrafficAudio.MAX_VOICES and far == 0,
			"active %d playing %d far %d (60 cars, 30 in range)" % [ta.active_voices, playing, far])
	# nearest are the ones voiced
	var nearest_ok := true
	var worst := 0.0
	for c in ta.voice_car:
		if c != null:
			worst = maxf(worst, c.global_position.length())
	var closer_unvoiced := 0
	for c in tr.cars:
		if c.global_position.length() < worst - 0.01 and not ta.voice_car.has(c):
			closer_unvoiced += 1
	check("voice_nearest", closer_unvoiced == 0, "farthest voiced %.1f m" % worst)
	# move far away: everything culled
	for k in 2:
		ta.update(0.25, Vector3(5000, 0, 5000), Vector3.ZERO)
	check("voice_cull", ta.active_voices == 0, "active %d" % ta.active_voices)
	# doppler
	var up := TrafficAudio.doppler(Vector3(50, 0, 0), Vector3(-30, 0, 0), Vector3.ZERO, Vector3.ZERO)
	var down := TrafficAudio.doppler(Vector3(50, 0, 0), Vector3(30, 0, 0), Vector3.ZERO, Vector3.ZERO)
	check("doppler", up > 1.05 and down < 0.95, "approach %.3f recede %.3f" % [up, down])
	# sirens: 6 chasing units, at most MAX_SIRENS heard
	var pol := FakePolice.new()
	root.add_child(pol)
	for i in 6:
		var c := FakeCar.new()
		root.add_child(c)
		c.global_position = Vector3(20.0 + i * 15.0, 0, 0)
		pol.units.append({"car": c, "state": "chase"})
	pol.sirens = true
	ta.police = pol
	ta.update(0.25, Vector3.ZERO, Vector3.ZERO)
	var n1: int = ta.active_sirens()
	pol.sirens = false
	ta.update(0.25, Vector3.ZERO, Vector3.ZERO)
	check("siren_limit", n1 == TrafficAudio.MAX_SIRENS and ta.active_sirens() == 0, "on %d, off %d" % [n1, ta.active_sirens()])
	# police radio while wanted
	var w := FakeWanted.new()
	root.add_child(w)
	w.level = 2
	ta.wanted = w
	var b0: int = ta.radio_bursts
	for k in 100:
		ta.update(0.25, Vector3(5000, 0, 5000), Vector3.ZERO)
	check("police_radio", ta.radio_bursts - b0 >= 2, "%d bursts in 25 s" % (ta.radio_bursts - b0))
	w.level = 0
	set_meta("traffic", tr)
	set_meta("police", pol)


func _test_ambience(mgr: Node) -> void:
	var am: Node = mgr.ambience
	am.road_probe = func(_p: Vector3) -> float: return 0.8
	am.marsh_probe = func(_p: Vector3) -> float: return 0.6
	am.night_override = 1.0
	am.update(0.6, Vector3.ZERO)
	var night_hum: float = am.target[0]
	am.night_override = 0.0
	am.update(0.6, Vector3.ZERO)
	check("ambience_rules", am.target[0] > night_hum and night_hum > 0.1 and am.target[1] > 0.3,
			"hum night %.2f day %.2f, marsh %.2f" % [night_hum, am.target[0], am.target[1]])
	var pl: Node = mgr.place_sounds          # birds, gulls, pubs and trains: tools/ambience_places_test.gd
	var rail: Vector2 = pl.map.points.rail[0]
	pl._lis = Vector3(rail.x, 5.0, rail.y)
	am.send_train(pl._lis)
	check("ambience_train", pl.trains == 1 and str(pl._queue).contains("train_pass"))
	pl.reset()
	am.road_probe = Callable()
	am.marsh_probe = Callable()


func _test_radio(mgr: Node) -> void:
	var r: Node = mgr.radio
	var baked := 0
	for s in r.streams:
		if s != null:
			baked += 1
	check("radio_baked", baked == 3, "%d of 3 stations baked (run tools/audio_bake.gd)" % baked)
	r.set_in_vehicle(true)
	r.set_station(0)
	var on0: bool = r.player.playing
	r.next_station()
	r.next_station()
	r.next_station()
	check("radio_cycle", on0 and r.station == -1 and not r.player.playing)
	r.set_in_vehicle(false)
	check("radio_names", not r.title(0).to_lower().contains("fm ") and r.title(2) != "")


func _test_files(mgr: Node) -> void:
	var missing := []
	for list in mgr.FOOT.values():
		for n in list:
			if mgr.stream_file(n) == null:
				missing.append(n)
	for list in [mgr.PUNCH_LIGHT, mgr.PUNCH_HEAVY, mgr.FALLS, mgr.HIT_LIGHT, mgr.HIT_MED, mgr.HIT_HEAVY, mgr.GLASS, mgr.WOOD]:
		for n in list:
			if mgr.stream_file(n) == null:
				missing.append(n)
	for n in mgr.UI.values():
		if mgr.stream_file(n) == null:
			missing.append(n)
	for n in ["metalLatch", "metalClick"]:
		if mgr.stream_file(n) == null:
			missing.append(n)
	check("kenney_files", missing.is_empty(), "missing %s" % str(missing))
	var baked := 0
	for n in Synth.all_names():
		if mgr.stream_file(n) != null:
			baked += 1
	check("baked_files", baked == Synth.all_names().size(), "%d of %d baked" % [baked, Synth.all_names().size()])
	check("credits", FileAccess.file_exists("res://docs/CREDITS.md"))


## A busy frame: player car at speed, 60 traffic cars (30 in range), 6 police chasing, ambience on.
## Signal hooks: the player's gun is read from weapons.player_weapon; menu sounds work while the tree is paused.
func _test_hooks() -> void:
	var g := FakeGame.new()
	g.player = CharacterBody3D.new()
	g.weapons = FakeWeapons.new()
	g.add_child(g.player)
	g.add_child(g.weapons)
	root.add_child(g)
	var m := AudioManager.new()
	m.set_process(false)
	g.add_child(m)
	m.setup(g, false)
	var res := {}
	for w in ["shotgun", "carbine", ""]:
		g.weapons.player_weapon = w
		var p0: int = m.played
		g.weapons.shot.emit(g.player, Vector3(1, 1, 1), Vector3(5, 1, 1))
		var want: String = "gun_" + (w if w != "" else "pistol")
		var heard := false
		for p in m._p3:
			if p.playing and p.stream == m.stream(want):
				heard = true
		res[want] = heard and m.played == p0 + 1
	check("gun_kind_from_player_weapon", not res.values().has(false), str(res))
	var always := true
	for p in m._pui:
		always = always and p.process_mode == Node.PROCESS_MODE_ALWAYS
	paused = true
	var u0: int = m.played
	m.ui("click")
	var ui_ok: bool = always and m.played == u0 + 1 and m._pui[(m._iui + m._pui.size() - 1) % m._pui.size()].playing
	paused = false
	check("ui_plays_when_paused", ui_ok, "players always %s" % always)


func _test_frame_cost(mgr: Node) -> void:
	var veh := FakeVehicle.new()
	root.add_child(veh)
	veh.linear_velocity = Vector3(0, 0, -20)
	veh.throttle_in = 0.6
	mgr.vehicle_audio.attach(veh)
	var pol: Node = get_meta("police")
	pol.sirens = true
	mgr.traffic_audio.police = pol
	mgr.ambience.night_override = 0.6
	var dt := 1.0 / 60.0
	mgr.preload_all()      # as scripts/warmup.gd does behind the loading screen
	for i in 120:      # warm up: voices taken, beds started, gear settled
		mgr.tick(dt, Vector3.ZERO)
	var frames := 600
	var t0 := Time.get_ticks_usec()
	for i in frames:
		mgr.tick(dt, Vector3.ZERO)
	var us := float(Time.get_ticks_usec() - t0) / frames
	# objects: the sounds of places go on choosing, but start no player, whose playback objects are no leak
	mgr.place_sounds.dry = true
	var played0: int = mgr.played
	var objs0 := Performance.get_monitor(Performance.OBJECT_COUNT)
	var nodes0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for i in frames:
		mgr.tick(dt, Vector3.ZERO)
	var objs1 := Performance.get_monitor(Performance.OBJECT_COUNT)
	var nodes1 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var new_shots: int = mgr.played - played0
	mgr.place_sounds.reset()
	mgr.place_sounds.dry = false
	check("no_alloc_per_frame", objs1 - objs0 <= new_shots and nodes1 == nodes0,
			"objects %+d (one-shots started %d), nodes %+d over %d frames" % [objs1 - objs0, new_shots, nodes1 - nodes0, frames])
	check("frame_cost", us < 300.0, "%.1f us per frame (budget 300 us)" % us)
	check("engine_running", mgr.vehicle_audio.engine.rpm > 1000.0 and mgr.traffic_audio.active_sirens() > 0,
			"rpm %.0f gear %d" % [mgr.vehicle_audio.engine.rpm, mgr.vehicle_audio.engine.gear])
	# collision: a sudden stop
	var h0: int = mgr.vehicle_audio.hits
	veh.linear_velocity = Vector3.ZERO
	mgr.tick(dt, Vector3.ZERO)
	check("collision", mgr.vehicle_audio.hits == h0 + 1 and mgr.vehicle_audio.last_hit_dv > 15.0,
			"dv %.1f" % mgr.vehicle_audio.last_hit_dv)
	mgr.vehicle_audio.attach(null)
	check("detach_silences", not mgr.vehicle_audio.engine.running)
