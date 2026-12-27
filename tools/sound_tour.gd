extends SceneTree
## A fixed drive and walk through the map that writes down which sound plays where and how loud, and records it.
##   godot --headless --audio-driver Dummy --path . --script res://tools/sound_tour.gd -- --out=C:/folder [--only=marsh,m2]
## Writes to the folder: <stop>.wav (what the player hears), tour.tsv (each second: every sound playing, its bus and its
## level at the ear), summary.txt. It reads only what 2.1.0 and later have, so that the same tour can be run on an older
## version. It runs in real time (10 minutes, longer on a busy computer): the recording is the game's own mix. Traffic and people are as in
## play, so two runs differ a little in passing cars. Set APPDATA to an empty folder first.
##   ... -- --join=C:/before,C:/after --out=C:/folder
## makes before_after.wav of two tours: at each stop first the one (one beep), then the other (two beeps).

const HEAR := 10.0        # s recorded at each stop
const SETTLE := 7.0       # s before that, for the beds to come up
const LIMIT := 3400.0
## name, how, x, z, heading (dx, dz), hour, speed m/s (on foot: 0.4 of the stick is a walk)
const STOPS := [
	["high_street_day", "walk_road", -1790.0, 75.0, 0.5, 0.87, 13.0, 0.4],
	["high_street_pub_night", "walk_road", -1850.0, -18.0, 0.5, 0.87, 22.5, 0.3],
	["bridge_drive", "drive", -1925.0, -190.0, -0.75, -0.66, 13.0, 13.0],
	["riverside", "walk_road", -2118.0, 55.0, 0.0, -1.0, 13.0, 0.4],
	["rail_bridge", "stand", -1985.0, -238.0, -0.7, -0.7, 13.0, 0.0],
	["hoo_drive", "drive", 2362.0, -3095.0, 1.0, 0.0, 13.0, 11.0],
	["marsh", "walk", 3859.0, -3114.0, 1.0, -0.2, 13.0, 0.4],
	["park", "walk", 100.0, 300.0, 0.3, 1.0, 13.0, 0.4],
	["m2_drive", "drive", -1995.0, 4617.0, 0.47, 0.88, 13.0, 29.0],
]

var g: Node3D
var out := ""
var rows := PackedStringArray(["stop\ts\thour\tx\tz\ton\tsound\tbus\tdb_at_ear"])
var lines := PackedStringArray()


func _initialize() -> void:
	_watchdog()
	_run.call_deferred()


func _watchdog() -> void:
	var t0 := Time.get_ticks_msec()
	var told := 0
	while Time.get_ticks_msec() - t0 < LIMIT * 1000.0:
		await create_timer(1.0, true, false, true).timeout
		if g != null and g.waiting_spawn and Time.get_ticks_msec() - told > 15000:
			told = Time.get_ticks_msec()
			print("  %d s: loading, %d jobs, %d being built, warm-up %s" % [(told - t0) / 1000, g.jobs, g.building, g.warmup.stats])
	say("TOUR stopped: out of time")
	_save()
	quit(2)


func say(t: String) -> void:
	print(t)
	lines.append(t)


func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.substr(key.length() + 3)
	return ""


func _save() -> void:
	for pair in [["tour.tsv", rows], ["summary.txt", lines]]:
		var f := FileAccess.open(out.path_join(pair[0]), FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(pair[1]) + "\n")


func _run() -> void:
	out = _arg("out")
	if out == "" or not DirAccess.dir_exists_absolute(out):
		print("TOUR: --out= must name a folder that exists")
		quit(2)
		return
	if _arg("join") != "":
		_join(_arg("join").split(","))
		return
	Engine.max_fps = 40
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	load("res://scripts/settings.gd").set_value("sound", "mute_unfocused", false)
	g.autotest = true          # only a longer limit for the loading of tiles
	var am: Node = g.audio.ambience
	say("TOUR version %s; set: road %s water %s marsh %s tyres %s feet %s pubs %d bridges %d" % [
			ProjectSettings.get_setting("application/config/version"), am.road_probe.is_valid(), am.water_probe.is_valid(),
			am.marsh_probe.is_valid(), g.audio.surface_probe.is_valid(), g.audio.foot_surface_probe.is_valid(),
			am.pubs.size(), am.bridges.size() / 2])
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	g.playing = true
	g.menu.visible = false
	g.hud.visible = true
	seed(5)
	for s in STOPS:
		if _arg("only") == "" or s[0] in _arg("only").split(","):
			await _stop(s, rec)
			_save()
	say("TOUR done")
	_save()
	quit(0)


func _stop(s: Array, rec: AudioEffectRecord) -> void:
	var at := Vector2(s[2], s[3])
	var dir := Vector2(s[4], s[5]).normalized()
	var how: String = s[1]
	g.daynight.set_hour(s[6])
	await g._spawn_at(at)
	if g.waiting_spawn:
		say("%s: NOT LOADED in time" % s[0])
		return
	g.audio.radio.set_station(-1)
	var car: Node3D = g.car
	if how == "drive":
		var n: Dictionary = g.nearest_road(at, 2, true)
		if n.dir.dot(dir) < 0.0:
			n.dir = -n.dir
		car.auto_input = true
		car.place(Vector3(n.point.x, n.h + 0.7, n.point.y), Vector3(n.dir.x, 0, n.dir.y))
		car.linear_velocity = Vector3(n.dir.x, 0, n.dir.y) * s[7]
	else:
		var y := Terrain.ground(at.x, at.y)
		var p := at
		if how != "walk":
			var n: Dictionary = g.nearest_road(at, 2)
			if not n.is_empty():
				p = n.point
				y = maxf(Terrain.ground(p.x, p.y), n.h)
		g.car_entry.start_on_foot(Vector3(p.x, y + 0.3, p.y), atan2(dir.x, dir.y))
	var t := -SETTLE
	var next := 0.0
	var sent := false
	var sums := {}
	var count := 0
	var steps := {}
	var low := 0.0
	var amb := AudioServer.get_bus_index("Ambience")
	var prev := PackedFloat32Array(g.audio.ambience.level)
	var jump := 0.0
	var began := false
	while t < HEAR:
		await physics_frame
		var dt := 1.0 / Engine.physics_ticks_per_second
		t += dt
		if how == "drive":
			dir = _drive(car, dir, s[7])
		elif how == "walk_road":
			var q := Vector2(g.player.global_position.x, g.player.global_position.z)
			var n: Dictionary = g.nearest_road(q + dir * 6.0, 1)
			if not n.is_empty() and Engine.get_physics_frames() % 30 == 0:
				var to: Vector2 = (n.point + n.dir.orthogonal() * 1.0 - q)
				if to.length() > 1.0 and to.normalized().dot(dir) > 0.2:
					dir = to.normalized()
			g.player.auto_move = Vector3(dir.x, 0, dir.y) * float(s[7])
		elif how == "walk":
			g.player.auto_move = Vector3(dir.x, 0, dir.y) * float(s[7])
		if s[0] == "rail_bridge" and not sent and t > -3.0:
			sent = true
			g.audio.ambience.send_train(g.audio.listener)      # the next train on time; without bridges none comes
		if not began and t >= 0.0:
			began = true
			rec.set_recording_active(true)
		if t >= 0.0:
			low = maxf(low, db_to_linear(AudioServer.get_bus_peak_volume_left_db(amb, 0)))
			for i in prev.size():
				jump = maxf(jump, absf(g.audio.ambience.level[i] - prev[i]))
		prev = g.audio.ambience.level.duplicate()
		if t >= next:
			next += 1.0
			count += 1
			var here := _playing()
			var pos: Vector3 = g.car_entry.focus_position()
			for k in here:
				rows.append("%s\t%.0f\t%.1f\t%.0f\t%.0f\t%s\t%s\t%s\t%.1f" % [s[0], t, g.daynight.hour, pos.x, pos.z,
						"wheels" if how == "drive" else "foot", k, here[k][0], here[k][1]])
				sums[k] = sums.get(k, 0.0) + db_to_linear(here[k][1])
		var ts: String = g.audio.vehicle_audio.surface if how == "drive" else ""
		if ts != "" and t > -5.0:
			steps[ts] = true
	rec.set_recording_active(false)
	g.player.auto_move = Vector3.ZERO
	car.auto_input = false
	var wav := rec.get_recording()
	var loud := "nothing recorded"
	if wav != null:
		wav.save_to_wav(out.path_join(str(s[0]) + ".wav"))
		loud = _loudness(_frames(out.path_join(str(s[0]) + ".wav")))
	var end: Vector3 = g.car_entry.focus_position()
	var list := []
	for k in sums:
		list.append([sums[k] / count, k])
	list.sort_custom(func(a, b): return a[0] > b[0])
	var txt := PackedStringArray()
	for e in list:
		if e[0] > 0.003:
			txt.append("%s %.0f dB" % [e[1], linear_to_db(e[0])])
	say("%-22s moved %.0f m, traffic %d; ambience peak %.0f dB, largest bed step a tick %.4f; tyres on %s\n    recorded: %s\n    %s" % [s[0],
			Vector2(end.x, end.z).distance_to(at), g.traffic.cars.size(), linear_to_db(maxf(low, 0.0001)), jump, steps.keys(), loud, ", ".join(txt)])


## Steer for a point of the road ahead and keep the speed. Returns the way the car is going.
func _drive(car: Node3D, dir: Vector2, want: float) -> Vector2:
	var p := Vector2(car.global_position.x, car.global_position.z)
	var f := Vector2(car.fwd().x, car.fwd().z).normalized()
	var spd: float = car.linear_velocity.length()
	if Engine.get_physics_frames() % 6 == 0:
		var ahead := p + f * (8.0 + spd * 0.7)
		var n: Dictionary = g.nearest_road(ahead, 1, true)
		if not n.is_empty():
			dir = (n.point - p).normalized()
	car.steer_in = clampf(atan2(f.y * dir.x - f.x * dir.y, f.dot(dir)) * 2.5, -1.0, 1.0)
	car.throttle_in = 0.7 if spd < want else 0.0
	car.brake_in = 0.6 if spd > want + 3.0 else 0.0
	return dir


## Every sound now playing: name -> [bus, level at the ear in dB, without the buses].
func _playing() -> Dictionary:
	var here := {}
	var lis: Vector3 = g.audio.listener
	for p in g.audio.find_children("*", "", true, false):
		var db := -80.0
		if not (p is AudioStreamPlayer or p is AudioStreamPlayer3D) or not p.playing or p.stream == null:
			continue
		db = p.volume_db
		if p is AudioStreamPlayer3D:
			var d: float = p.global_position.distance_to(lis)
			if p.max_distance > 0.0 and d > p.max_distance:
				continue
			db += minf(linear_to_db(p.unit_size / maxf(d, 0.01)), p.max_db)
			if p.max_distance > 0.0:
				db += linear_to_db(maxf(1.0 - d / p.max_distance, 0.0001))
		var k: String = p.stream.resource_path.get_file().get_basename()
		if k == "":
			k = "made_at_run_time"
		if db > (here[k][1] if here.has(k) else -60.0):
			here[k] = [str(p.bus), db]
	return here


# ------------------------------------------------------------------ before and after in one file

const RATE := 44100
const PART := 3.7

func _join(dirs: PackedStringArray) -> void:
	var data := PackedByteArray()
	var stops := 0
	for s in STOPS:
		var pair := []
		for d in dirs:
			var w := _frames(d.path_join(str(s[0]) + ".wav"))
			if not w.is_empty():
				pair.append(w)
		if pair.size() != dirs.size():
			print("JOIN: %s is missing in one of the folders" % s[0])
			continue
		stops += 1
		for i in pair.size():
			data.append_array(_beep(i + 1))
			data.append_array(_part(pair[i]))
	var out_wav := AudioStreamWAV.new()
	out_wav.format = AudioStreamWAV.FORMAT_16_BITS
	out_wav.stereo = true
	out_wav.mix_rate = RATE
	out_wav.data = data
	var path := out.path_join("before_after.wav")
	out_wav.save_to_wav(path)
	print("JOIN: %d stops, %.1f s, %s" % [stops, data.size() / 4.0 / RATE, path])
	quit(0 if stops == STOPS.size() else 1)


## The samples of a recording as 16 bit stereo frames at RATE.
func _frames(path: String) -> PackedByteArray:
	var w := AudioStreamWAV.load_from_file(path) if FileAccess.file_exists(path) else null
	if w == null or w.format != AudioStreamWAV.FORMAT_16_BITS or not w.stereo:
		return PackedByteArray()
	if w.mix_rate == RATE:
		return w.data
	var n := int(w.data.size() / 4 * float(RATE) / w.mix_rate)
	var o := PackedByteArray()
	o.resize(n * 4)
	for i in n:
		var k := mini(int(i * float(w.mix_rate) / RATE), w.data.size() / 4 - 1)
		o.encode_u32(i * 4, w.data.decode_u32(k * 4))
	return o


## Loudness over all and the largest rise from one fifth of a second to the next.
static func _loudness(w: PackedByteArray) -> String:
	var all := 0.0
	var peak := 0
	var rise := 0.0
	var last := -1.0
	var n := RATE / 5
	var parts := w.size() / 4 / n
	for k in parts:
		var e := 0.0
		for i in range(k * n, (k + 1) * n, 4):
			var v := w.decode_s16(i * 4)
			peak = maxi(peak, absi(v))
			e += float(v) * v
		e = e * 4.0 / n / 1073741824.0
		all += e / parts
		var db := 10.0 * log(maxf(e, 1e-9)) / log(10.0)
		if last > -1000.0 and k > 0:
			rise = maxf(rise, db - last)
		last = db
	return "mean %.1f dB, peak %.1f dB, largest rise in 0.2 s %.1f dB" % [10.0 * log(maxf(all, 1e-9)) / log(10.0), linear_to_db(maxf(peak, 1) / 32768.0), rise]


## PART seconds from the middle, faded in and out.
func _part(w: PackedByteArray) -> PackedByteArray:
	var n := mini(int(PART * RATE), w.size() / 4)
	var from := (w.size() / 4 - n) / 2
	var o := w.slice(from * 4, (from + n) * 4)
	var fade := int(0.12 * RATE)
	for i in fade:
		var k := float(i) / fade
		for j in [i, n - 1 - i]:
			for c in 2:
				o.encode_s16(j * 4 + c * 2, int(o.decode_s16(j * 4 + c * 2) * k))
	return o


## Half a second: this many short quiet beeps.
func _beep(times: int) -> PackedByteArray:
	var o := PackedByteArray()
	o.resize(int(0.5 * RATE) * 4)
	for i in o.size() / 4:
		var t := float(i) / RATE - 0.1
		if t > 0.0 and int(t / 0.15) < times and fmod(t, 0.15) < 0.07:
			var v := int(3500.0 * sin(TAU * 880.0 * t) * sin(PI * fmod(t, 0.15) / 0.07))
			o.encode_s16(i * 4, v)
			o.encode_s16(i * 4 + 2, v)
	return o
