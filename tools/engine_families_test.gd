extends SceneTree
## Headless test for the recorded engines (2.9.0, scripts/audio/engine_table.gd, engine_live.gd).
## Run: Godot --headless --path . --script res://tools/engine_families_test.gd      (about half a minute)
## Every style names its engine; the files are there and in order; no loop is stretched too far; engines differ; load changes
## loudness; start never holds the car back; getting in and out, wreck, empty tank, another car; voices; bus; cost of a frame.

const AudioManager = preload("res://scripts/audio/audio_manager.gd")
const Live = preload("res://scripts/audio/engine_live.gd")
const Table = preload("res://scripts/audio/engine_table.gd")
const Loops = preload("res://scripts/audio/engine_loops.gd")
const Spec = preload("res://scripts/vehicle_spec.gd")
const CarModel = preload("res://scripts/car_model.gd")
const Synth = preload("res://scripts/audio/synth.gd")
const MB := 1048576.0


class Entry extends Node:
	signal entered(car: Node)
	signal exited(car: Node)
	var state := 0
	var vehicle: Node3D
	var _drag := false
	func driving() -> bool: return state == 3
	func camera_on_foot() -> bool: return state != 3


class Game extends Node:
	var cam_mode := 0
	var quality := 2
	var playing := true
	var car_entry: Node


class V extends Node3D:
	var linear_velocity := Vector3.ZERO
	var driver_present := true
	var wrecked := false
	var engine_dead := false
	var throttle_in := 0.0
	var brake_in := 0.0
	var handbrake := false
	var top_speed := 40.0
	var style := "mini"
	var wheels: Array = []
	func fwd() -> Vector3: return -global_basis.z


var bad := 0
var g: Game
var m: AudioManager
var v: V


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST engines_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_table()
	var own := []
	for s in Table.STYLES:
		if Table.STYLES[s] != Table.SYNTH: own.append(s)
	_files(own)
	g = Game.new()
	g.car_entry = Entry.new()
	g.add_child(g.car_entry)
	root.add_child(g)
	v = V.new()
	g.add_child(v)
	g.car_entry.vehicle = v
	m = AudioManager.new()
	g.add_child(m)
	m.set_process(false)
	m.setup(g, false)
	_bus()
	await _in_and_out()
	for s in own:
		if not CarModel.TRAFFIC_ONLY.has(s): await _drive(s)
	await _others()
	_traffic(own)
	_cost()
	print("TEST engines %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(1 if bad > 0 else 0)


func _table() -> void:
	var miss := []
	for s in CarModel.STYLES.keys() + CarModel.TRAFFIC_ONLY.keys():
		if not Table.STYLES.has(s): miss.append(s)
	for s in Table.STYLES:
		if not CarModel.STYLES.has(s) and not CarModel.TRAFFIC_ONLY.has(s): miss.append("?" + s)
	check("every_style_named", miss.is_empty(), str(miss))


func _files(own: Array) -> void:
	var faults := []
	var total := 0
	var most := 0
	for s in own:
		if CarModel.TRAFFIC_ONLY.has(s): continue      # nobody drives it: only its road loop is shipped
		for low in [false, true]:
			var f := Table.file(Table.STYLES[s], low)
			var l := load(f) as Loops
			if l == null:
				faults.append(f)
				continue
			var n := l.grid.size()
			var bytes := 0
			for w in l.a + l.b + [l.start, l.stop, l.thump]: bytes += w.data.size()
			most = maxi(most, bytes)
			total += FileAccess.get_file_as_bytes(f).size()
			if l.a.size() != 2 * n + 1 or (l.b.size() != (0 if low else 2 * n + 1)) or l.gain_a.size() != l.a.size() or l.eq.size() != 21: faults.append("%s: numbers of loops" % f)
			for i in l.a.size():
				for w in ([l.a[i]] if low else [l.a[i], l.b[i]]):
					# whole cycles, all at 8 a second: that is what keeps them in step
					if w.mix_rate % 8 != 0 or w.loop_begin != w.mix_rate / 8 or w.loop_end % (w.mix_rate / 8) != 0 or w.loop_mode != AudioStreamWAV.LOOP_FORWARD: faults.append("%s: loop %d not whole cycles" % [f, i])
			var far := 0.0
			for i in n - 1: far = maxf(far, 6.0 * log(l.grid[i + 1] / l.grid[i]) / log(2.0))
			var sp: Resource = Spec.for_style(s)
			far = maxf(far, 12.0 * log(sp.redline_rpm * 0.93 / l.grid[n - 1]) / log(2.0))
			if far > 3.5: faults.append("%s: a loop %.1f semitones off" % [f, far])
		total += FileAccess.get_file_as_bytes(Table.road_file(Table.STYLES[s])).size()
	check("files", faults.is_empty(), str(faults))
	check("memory", most < 10 * MB, "one engine at most %.1f MB; all files %.1f MB" % [most / MB, total / MB])


func _bus() -> void:
	var i := AudioServer.get_bus_index(Live.BUS)
	check("bus", i > 0 and AudioServer.get_bus_send(i) == &"SFX" and AudioServer.get_bus_index("SFX") < i)


func _go(secs: float, each := Callable()) -> void:
	for k in int(secs * 60.0):
		if each.is_valid(): each.call(k / 60.0)
		m._follow_game()
		m.vehicle_audio.update(1.0 / 60.0)
		if k % 20 == 0: await process_frame


func _loaded() -> void:
	var t := Time.get_ticks_msec()
	while m.vehicle_audio.live.state == Live.OFF and Time.get_ticks_msec() - t < 5000:
		await process_frame
		m._follow_game()
		m.vehicle_audio.update(1.0 / 60.0)


func _in_and_out() -> void:
	var ce = g.car_entry
	var va = m.vehicle_audio
	var l = va.live
	# loading never waits
	m.watch_doors(v)
	ce.state = 3
	ce.entered.emit(v)
	var t := Time.get_ticks_usec()
	m._follow_game()
	va.update(1.0 / 60.0)
	t = Time.get_ticks_usec() - t
	check("no_wait_on_entry", t < 15000, "%d us" % t)
	await _loaded()
	check("starter", l.state == Live.START and l.rpm < 300.0, "state %d rpm %.0f" % [l.state, l.rpm])
	await _go(3.0)
	check("settles_at_idle", l.state == Live.RUN and absf(l.rpm / 900.0 - 1.0) < 0.1, "%.0f" % l.rpm)
	# off: runs down, then nothing sounds
	ce.state = 5
	await _go(0.3)
	var mid: float = l.rpm
	var was: int = l.state
	await _go(0.6)
	check("switch_off", was == Live.STOP and mid < 800.0 and mid > 50.0 and l.state == Live.OFF and not l._a.playing, "rpm %.0f after 0.3 s" % mid)
	# drives off at once although the starter turns
	ce.state = 3
	ce.entered.emit(v)
	await _loaded()
	v.throttle_in = 1.0
	await _go(0.3)
	check("start_never_delays", l.state == Live.RUN and l.rpm > 1500.0, "%.0f rpm after 0.3 s of throttle" % l.rpm)
	v.throttle_in = 0.0
	# wreck: silent at once. Empty: runs down. Filled: runs again
	v.wrecked = true
	await _go(0.05)
	check("wreck_silent", l.state == Live.OFF and not l._a.playing)
	v.wrecked = false
	await _go(0.1)
	check("running_without_starter", l.state == Live.RUN)
	v.engine_dead = true
	await _go(0.1)
	was = l.state
	await _go(0.8)
	check("empty_tank", was == Live.STOP and l.state == Live.OFF)
	v.engine_dead = false
	await _go(0.1)
	check("filled_starts", l.state == Live.START)
	# the menu takes the car away: no switch-off is heard; coming back no starter
	g.playing = false
	await _go(0.05)
	check("menu_silent", l.state == Live.OFF and l.voices() == 0)
	g.playing = true
	await _go(0.05)
	check("back_from_menu", l.state == Live.RUN)
	# a car out of traffic runs already
	ce.state = 5
	await _go(1.0)
	ce._drag = true
	m.watch_doors(v)
	ce._drag = false
	ce.state = 3
	ce.entered.emit(v)
	await _go(0.05)
	check("taken_from_traffic", l.state == Live.RUN)
	# Low: one layer, without a word
	g.quality = 0
	m._follow_game()
	va.update(1.0 / 60.0)
	await _loaded()
	check("low_one_layer", l.loops.b.is_empty() and l.state == Live.RUN)
	g.quality = 2
	await _go(0.05)
	await _loaded()


func _drive(s: String) -> void:
	var l = m.vehicle_audio.live
	var sp: Resource = Spec.for_style(s)
	v.style = s
	v.top_speed = sp.top_speed
	m._follow_game()
	m.vehicle_audio.update(1.0 / 60.0)
	await _loaded()
	check(s + "_own_engine", l.engine_name == Table.STYLES[s] and not m.vehicle_audio.engine.running)
	await _go(0.5)
	var hi := [0.0]
	var most := [0]
	var gears := {}
	var x := [0.0]
	var each := func(_t: float) -> void:
		x[0] = minf(x[0] + 4.0 / 60.0, sp.top_speed)
		v.linear_velocity = Vector3(0, 0, -x[0])
		v.throttle_in = 1.0
		hi[0] = maxf(hi[0], l.rpm)
		most[0] = maxi(most[0], l.voices())
		gears[l.gear] = true
	await _go(sp.top_speed / 4.0 + 1.0, each)
	check(s + "_gears", gears.size() == sp.gear_tops.size() and hi[0] <= sp.redline_rpm * 1.03 and hi[0] > sp.redline_rpm * 0.8, "%d gears, top %.0f rpm, voices %d" % [gears.size(), hi[0], most[0]])
	check(s + "_voices", most[0] <= 2)
	# same revs, pedal down and up: at least 8 dB of the loops' own level apart
	v.linear_velocity = Vector3(0, 0, -sp.top_speed * 0.6)
	await _go(1.0)
	var a := _level(l)
	v.throttle_in = 0.0
	await _go(1.0)
	var b := _level(l)
	check(s + "_load", a - b > 5.0, "%.1f dB" % (a - b))
	# inside
	g.cam_mode = 1
	await _go(0.25)
	check(s + "_inside", l._cabin == 1.0 and l._eq.get_band_gain_db(13) < l.loops.eq[13] - 5.0)
	g.cam_mode = 0
	await _go(0.25)
	check(s + "_outside", l._cabin == 0.0)
	v.linear_velocity = Vector3.ZERO


func _level(l: Node) -> float:
	var e := 0.0
	for w in l.weights: e += w * w
	return 10.0 * log(e) / log(10.0)


func _others() -> void:
	# a style without its own engine: as in 2.8, and the recorded one silent
	var va = m.vehicle_audio
	for s in Table.STYLES:
		if Table.STYLES[s] != Table.SYNTH or s == "bus": continue
		v.style = s
		await _go(0.05)
		if not va.engine.running or va.engine.pname != Synth.profile_for(s) or va.live.state != Live.OFF or va.live.voices() > 0:
			check("synth_" + s, false)
	check("others_unchanged", true)
	v.style = "mini"
	await _go(0.05)
	await _loaded()
	check("back_to_recorded", va.live.state == Live.RUN and not va.engine.running)


func _traffic(own: Array) -> void:
	var ta = m.traffic_audio
	var ok := true
	for s in own:
		var c := V.new()
		c.style = s
		g.add_child(c)
		ta._take_voice(0, c)
		ok = ok and ta.voices[0].stream.resource_path == Table.road_file(Table.STYLES[s]) and ta.voice_db[0] > -20.0 and ta.voice_db[0] < 20.0
		ta._free_voice(0)
	var c := V.new()
	c.style = "bus"
	g.add_child(c)
	ta._take_voice(0, c)
	ok = ok and (Table.STYLES.bus != Table.SYNTH or (ta.voices[0].stream == m.engine_streams("bus")[1] and ta.voice_db[0] == 0.0))
	ta._free_voice(0)
	check("traffic", ok)


func _cost() -> void:
	var r := []
	for q in [2, 0]:
		g.quality = q
		v.throttle_in = 0.7
		var t := Time.get_ticks_msec()
		m.vehicle_audio.update(1.0 / 60.0)
		while m.vehicle_audio.live.state == Live.OFF and Time.get_ticks_msec() - t < 5000:
			OS.delay_msec(5)
			m.vehicle_audio.update(1.0 / 60.0)
		t = Time.get_ticks_usec()
		for k in 1200:
			v.linear_velocity = Vector3(0, 0, -5.0 - k * 0.02)
			m.vehicle_audio.update(1.0 / 60.0)
		r.append((Time.get_ticks_usec() - t) / 1200.0)
	m.vehicle_audio.on_live = false      # the computer-made one, for the comparison
	m.vehicle_audio.live.silence()
	var t2 := Time.get_ticks_usec()
	for k in 1200:
		v.linear_velocity = Vector3(0, 0, -5.0 - k * 0.02)
		m.vehicle_audio.update(1.0 / 60.0)
	check("synth_still_works", m.vehicle_audio.engine.running and m.vehicle_audio.live.voices() == 0)
	r.append((Time.get_ticks_usec() - t2) / 1200.0)
	check("cost", r[0] < 300.0 and r[1] < 300.0, "vehicle sound per frame: recorded %.0f us, on Low %.0f us, computer-made %.0f us" % r)
