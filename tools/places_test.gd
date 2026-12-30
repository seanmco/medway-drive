extends SceneTree
## The sounds of places: a tour of many kinds of place by day and by night, and the rules they must keep.
##   Godot --headless --path . --script res://tools/places_test.gd
## After `--`:  quick  leaves the tour out;  tour=<file.txt>   writes what played where;   list=<file.md>  writes the list of sounds
## Prints "TEST places_<check> PASS/FAIL". The tour runs on a made-up clock, faster than real time; nothing is heard.

const AudioManager = preload("res://scripts/audio/audio_manager.gd")
const Table = preload("res://scripts/audio/place_table.gd")
const PlaceMap = preload("res://scripts/audio/place_map.gd")
const Synth = preload("res://scripts/audio/synth.gd")

const DT := 1.0 / 30.0
const MINUTES := 4.0            # of listening in each place, by day and by night
## name, kind of place, x, z (NAN: found on the map, the cell most surrounded by its own kind)
const STOPS := [
	["Rochester High Street by the cathedral", "old_town", -1770.0, 170.0],
	["Chatham bus station and the Pentagon", "centre", -380.0, 680.0],
	["A high street", "high_street", NAN, NAN], ["Housing", "housing", NAN, NAN], ["A school", "school", NAN, NAN],
	["Docks and marina", "docks", NAN, NAN], ["On the river", "river", NAN, NAN], ["River shore", "shore", NAN, NAN],
	["The marshes", "marsh", NAN, NAN], ["Woods", "woods", NAN, NAN], ["A park", "park", NAN, NAN],
	["Farmland", "farmland", NAN, NAN], ["A main road", "main_road", NAN, NAN], ["The M2", "motorway", NAN, NAN],
	["Chatham railway station", "station", -611.0, 1062.0], ["An industrial estate", "industrial", NAN, NAN],
	["A retail park", "retail", NAN, NAN], ["Priestfield on a match day", "stadium", 2140.0, 629.0],
	["A churchyard", "graveyard", NAN, NAN], ["A car park", "car_park", NAN, NAN],
]


class FakeCar extends Node3D:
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


class FakeEntry extends Node:
	var vehicle: Node3D = null
	func driving() -> bool:
		return vehicle != null


class FakeGame extends Node:
	var car_entry: Node = null
	var cam_mode := 0
	var playing := true


var fails := 0
var passes := 0
var heard: Array = []
var clash := 0
var most := 0


func check(n: String, ok: bool, detail := "") -> void:
	if ok:
		passes += 1
	else:
		fails += 1
	print("TEST places_%s %s %s" % [n, "PASS" if ok else "FAIL", detail])


func _initialize() -> void:
	_run.call_deferred()


func _opt(k: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="):
			return a.substr(k.length() + 1)
	return ""


func _run() -> void:
	var g := FakeGame.new()
	g.car_entry = FakeEntry.new()
	g.add_child(g.car_entry)
	root.add_child(g)
	var m := AudioManager.new()
	g.add_child(m)
	m.set_process(false)          # after it is in the tree, which turns _process on
	m.setup(g, false)
	var pl: Node = m.place_sounds
	pl.seed_rng(5)
	_files(m)
	_table()
	check("map", pl.map != null and pl.map.grid.size() == pl.map.w * pl.map.h, "%d x %d" % [pl.map.w, pl.map.h])
	if not "quick" in OS.get_cmdline_user_args():
		pl.dry = true
		await _tour(m, pl)
		pl.reset()
		pl.dry = false
	_rules(m, pl)
	_car(m, g)
	_cost(m, pl)
	if _opt("list") != "":
		_write_list(_opt("list"))
	pl.reset()
	g.queue_free()
	for i in 30:
		await process_frame      # let the sound thread put away what the tour started
	print("TEST places %s (%d failed, %d passed)" % ["PASS" if fails == 0 else "FAIL", fails, passes])
	quit(1 if fails > 0 else 0)


func _files(m: Node) -> void:
	var missing := []
	var bad_loop := []
	var bytes := 0
	var count := 0
	for f in Table.all_files():
		var s: AudioStream = m.stream(f)
		count += 1
		if s == null:
			missing.append(f)
			continue
		bytes += FileAccess.get_file_as_bytes("res://assets/audio/%s.ogg" % f).size()
		if s.loop != Table.is_loop(f):
			bad_loop.append(f)
	check("files", missing.is_empty(), "%d files, missing %s" % [count, str(missing)])
	check("loops", bad_loop.is_empty(), str(bad_loop))
	check("size", bytes < 30 * 1024 * 1024, "%.1f MB" % (bytes / 1048576.0))
	var unused := []
	var all := Table.all_files()
	for f in DirAccess.get_files_at("res://assets/audio"):
		if f.begins_with("pl_") and f.ends_with(".ogg") and not all.has(f.get_basename()):
			unused.append(f)
	check("no_stray_files", unused.is_empty(), str(unused))


func _table() -> void:
	var bad := []
	for t in [Table.BEDS, Table.SPOTS, Table.SHOTS]:
		for n in t:
			var e: Dictionary = t[n]
			for k in e["in"]:
				if k != "any" and not PlaceMap.KINDS.has(k):
					bad.append(n + ":" + k)
			for k in e.get("on", []):
				if not PlaceMap.KINDS.has(k):
					bad.append(n + ":on " + k)
			if t != Table.BEDS and not e.has("d"):
				bad.append(n + ":no distance")
	check("table", bad.is_empty(), str(bad))
	# what the list itself offers each kind of place at two in the afternoon and at one at night
	var few := []
	var line := ""
	for k in PlaceMap.KINDS:
		var c := {}
		for t in [Table.BEDS, Table.SPOTS, Table.SHOTS]:
			for n in t:
				var e: Dictionary = t[n]
				if not e["in"].has(k) or str(e.get("if", "")) in ["rain", "rain_car", "storm", "match", "tunnel", "event", "high"]:
					continue
				for h in [14.0, 1.0]:
					if not e.has("h") or load("res://scripts/audio/places.gd").in_hours(e.h, h) > 0.4:
						c[h] = int(c.get(h, 0)) + 1
		line += "%s %d/%d  " % [k, c.get(14.0, 0), c.get(1.0, 0)]
		if int(c.get(14.0, 0)) < 4 and k != "open":
			few.append(k)
	check("four_by_day_in_the_list", few.is_empty(), "day/night: " + line)


func _spot(map: Resource, kind: String) -> Vector2:
	var id: int = PlaceMap.KINDS.find(kind)
	var best := -1
	var at := Vector2.ZERO
	var near := Vector2(-300.0, 400.0)
	for j in range(4, map.h - 4):
		for i in range(4, map.w - 4):
			if map.grid[j * map.w + i] != id:
				continue
			var n := 0
			for dj in [-3, -1, 0, 1, 3]:
				for di in [-3, -1, 0, 1, 3]:
					n += 4 if map.grid[(j + dj) * map.w + i + di] == id else 0
			var p := Vector2(map.x0 + (i + 0.5) * PlaceMap.CELL, map.z0 + (j + 0.5) * PlaceMap.CELL)
			n -= int(p.distance_to(near) / 400.0)      # of two as good, the one nearer the towns
			if n > best:
				best = n
				at = p
	return at


func _tour(m: Node, pl: Node) -> void:
	var out := "The sounds of places: what played, %d minutes of listening at each stop by day (2 pm) and by night (1 am).\n" % int(MINUTES)
	out += "The clock stands still, except that the hour is struck once at 3 pm. Loops: level of the player. Single sounds: how often, and the usual level at the ear.\n"
	pl.log_to = func(kind: String, file: String, db: float, d: float) -> void: heard.append([kind, file, db, d])
	var few := []
	var small := []
	var kinds := {}
	for s in STOPS:
		var at := Vector2(s[2], s[3])
		if is_nan(at.x):
			at = _spot(pl.map, s[1])
		kinds[s[1]] = true
		out += "\n== %s (%s) at %.0f, %.0f\n" % [s[0], s[1], at.x, at.y]
		for night in [false, true]:
			pl.reset()
			pl.match_override = 1 if s[1] == "stadium" else 0
			pl.hour_override = (15.4 if s[1] == "stadium" else 14.0) if not night else 1.0
			m.ambience.night_override = 1.0 if night else 0.0
			heard.clear()
			var lis := Vector3(at.x, 6.0, at.y)
			m.tick(DT, lis)
			var last := ""
			var loops := {}
			for f in int(MINUTES * 60.0 / DT):
				var n0 := heard.size()
				m.tick(DT, lis)
				most = maxi(most, pl.voices())
				for i in range(n0, heard.size()):
					if heard[i][0] == "shot":
						if heard[i][1] == last:
							clash += 1
						last = heard[i][1]
				if f % 90 == 0:
					await process_frame      # the engine tidies up old volume changes once a frame, and slowly if there are many
					for l in pl.loops():
						var c: PackedStringArray = str(l).split(" ")
						loops[c[0]] = maxf(float(loops.get(c[0], -99.0)), float(c[1]))
			var shots := {}
			for x in heard:
				if x[0] == "shot":
					var b: String = str(x[1]).substr(3)
					if not shots.has(b):
						shots[b] = []
					shots[b].append(x[2])
			var names := {}
			for l in loops:
				names[l] = true
			for b in shots:
				names[b.rstrip("0123456789").trim_suffix("_")] = true
			out += "  %s: place read as %s, %d different sounds\n" % ["night" if night else "day  ", pl.place, names.size()]
			var lt := PackedStringArray()
			for l in loops:
				lt.append("%s %.0f dB" % [l.substr(4), loops[l]])
			out += "     loops:  %s\n" % ", ".join(lt)
			var st := PackedStringArray()
			for b in shots:
				var sum := 0.0
				for v in shots[b]:
					sum += v
				st.append("%s x%d %.0f dB" % [b, shots[b].size(), sum / shots[b].size()])
			st.sort()
			out += "     single: %s\n" % ", ".join(st)
			if not night and names.size() < 4:
				few.append("%s %d" % [s[1], names.size()])
			if night and names.size() < 1:
				small.append(s[1])
			if pl.place != s[1]:
				out += "     (the ground here reads as %s)\n" % pl.place
	pl.match_override = -1
	pl.log_to = Callable()
	check("tour_places", kinds.size() >= 12, "%d kinds" % kinds.size())
	check("tour_four_by_day", few.is_empty(), "too few: %s" % str(few))
	check("tour_night_not_silent", small.is_empty(), str(small))
	check("eight_voices", most <= 8, "most at once %d" % most)
	check("never_twice_running", clash == 0, "%d" % clash)
	if _opt("tour") != "":
		var f := FileAccess.open(_opt("tour"), FileAccess.WRITE)
		f.store_string(out)
	else:
		print(out)


func _rules(m: Node, pl: Node) -> void:
	var P: GDScript = load("res://scripts/audio/places.gd")
	check("hours", P.in_hours([9.0, 18.0], 12.0) == 1.0 and P.in_hours([9.0, 18.0], 3.0) == 0.0 and P.in_hours([21.0, 4.5], 1.0) == 1.0 and P.in_hours([21.0, 4.5], 12.0) == 0.0)
	# the cathedral strikes three
	pl.reset()
	heard.clear()
	pl.log_to = func(kind: String, file: String, db: float, d: float) -> void: heard.append([kind, file, db, d])
	var lis := Vector3(-1770.0, 6.0, 170.0)
	pl.hour_override = 14.99
	for i in 60:
		m.tick(DT, lis)
	pl.hour_override = 15.0
	for i in 600:
		m.tick(DT, lis)
	var strokes := heard.filter(func(x): return x[1] == "pl_bell_hour").size()
	check("cathedral_strikes_three", strokes == 3, "%d strokes" % strokes)
	# a fade takes seconds, not a frame
	pl.reset()
	pl.hour_override = 14.0
	m.tick(DT, lis)
	var first: float = pl._beds.map(func(b): return b.now).max()
	for i in 240:
		m.tick(DT, lis)
	var later: float = pl._beds.map(func(b): return b.now).max()
	check("soft_fades", first < later * 0.1 and later > 0.01, "%.4f -> %.3f" % [first, later])
	# rain, once there is weather
	pl.rain = 1.0
	for i in 240:
		m.tick(DT, lis)
	check("rain_ready", str(pl.loops()).contains("rain"), str(pl.loops()))
	pl.rain = 0.0
	# match day is heard streets away, and not on another day
	pl.reset()
	pl.hour_override = 15.5
	pl.match_override = 1
	for i in 240:
		m.tick(DT, Vector3(2140.0 + 380.0, 6.0, 629.0))
	var yes := str(pl.loops()).contains("stadium")
	pl.match_override = 0
	for i in 400:
		m.tick(DT, Vector3(2140.0 + 380.0, 6.0, 629.0))
	check("match_day", yes and not str(pl.loops()).contains("stadium"))
	pl.match_override = -1
	# the buses stand at the bus station the game shows (its canopy in lm_chatham.gd), and nowhere else
	var canopy := Vector2(-409.6, 579.6)
	var stray: Array = Array(pl.map.points.bus_stop).filter(func(q): return q.distance_to(canopy) > 30.0)
	check("bus_station", pl.map.points.bus_stop.size() >= 1 and stray.is_empty(), "%s" % str(pl.map.points.bus_stop))
	# walking from one bar to the next, the bass is soon heard from the next
	var bars: PackedVector2Array = pl.map.points.bar
	var walks := 0
	var left_behind := 0
	for i in bars.size():
		for j in bars.size():
			var gap := bars[i].distance_to(bars[j])
			if walks >= 6 or i == j or gap < 55.0 or gap > 90.0 or not PlaceMap.KINDS[pl.map.cell(bars[j].x, bars[j].y)] in ["high_street", "centre", "old_town"]:
				continue
			pl.reset()
			pl.dry = true
			pl.hour_override = 22.0
			for f in int(8.0 / DT):
				m.tick(DT, Vector3(bars[i].x, 6.0, bars[i].y))
			for f in int(75.0 / DT):
				var q := bars[i].lerp(bars[j], minf(1.0, f * DT * 1.5 / gap))
				m.tick(DT, Vector3(q.x, 6.0, q.y))
			for s in pl._spots:
				if s.name == "bed_bass":
					walks += 1
					left_behind += 1 if pl._far(s.p.global_position) > 20.0 else 0
	pl.reset()
	pl.dry = false
	pl.hour_override = 14.0
	check("bass_from_the_nearest_bar", walks > 0 and left_behind == 0, "%d walks, left behind %d" % [walks, left_behind])
	# echo on in a tunnel, off outside
	var b := AudioServer.get_bus_index("SFX")
	var fx: int = P._find(b, "PlaceEcho")
	pl.in_tunnel = true
	pl.hold = true
	for i in 60:
		m.tick(DT, lis)
	var wet := AudioServer.is_bus_effect_enabled(b, fx)
	pl.hold = false
	for i in 90:
		m.tick(DT, lis)
	check("echo", wet and not AudioServer.is_bus_effect_enabled(b, fx))
	# the train at a station comes in order
	pl.reset()
	heard.clear()
	pl.hour_override = 14.0
	var st: Vector2 = pl.map.points.platform[0]
	pl._lis = Vector3(st.x, 6.0, st.y)
	pl.send_train()
	for i in int(28.0 / DT):
		m.tick(DT, Vector3(st.x, 6.0, st.y))
	var order := heard.filter(func(x): return x[0] == "shot" and (str(x[1]).contains("train_") or str(x[1]).contains("chime"))).map(func(x): return x[1])
	check("train_in_order", order.size() >= 3 and order[0] == "pl_station_chime" and str(order[1]).begins_with("pl_train_pass") and order[-1] == "pl_train_doors", str(order))
	pl.log_to = Callable()


func _car(m: Node, g: Node) -> void:
	var pl: Node = m.place_sounds
	var car := FakeCar.new()
	g.add_child(car)
	g.car_entry.vehicle = car
	g.cam_mode = 1
	var at := Vector3(-1770.0, 6.0, 170.0)
	car.global_position = at
	for i in 60:
		m.tick(DT, at)
	car.handbrake = true
	m.tick(DT, at)
	car.handbrake = false
	m.tick(DT, at)
	for i in 60:
		m.tick(DT, at)
	var b := AudioServer.get_bus_index("Places")
	var fx: int = load("res://scripts/audio/places.gd")._find(b, "PlaceMuffle")
	var muffled := AudioServer.is_bus_effect_enabled(b, fx) and (AudioServer.get_bus_effect(b, fx) as AudioEffectLowPassFilter).cutoff_hz < 1200.0
	car.linear_velocity = Vector3(0, 0, -12)
	m.tick(DT, at)
	car.linear_velocity = Vector3(0, 2.4, -12)
	m.tick(DT, at)
	m.vehicle_audio.surface_probe = func(_p: Vector3) -> String: return "gravel"
	for i in 120:
		m.tick(DT, at)
	var c: Dictionary = m.details.counts
	check("car_details", c.get("belt_click", 0) == 1 and c.get("handbrake_on", 0) == 1 and c.get("handbrake_off", 0) == 1 and c.get("bump", 0) >= 1 and c.get("stone_ping", 0) >= 2, str(c))
	g.car_entry.vehicle = null
	for i in 90:
		m.tick(DT, at)
	check("muffled_in_the_car", muffled and not AudioServer.is_bus_effect_enabled(b, fx))
	# the slider
	AudioManager.apply_volume("Places", 0.0)
	var mute := AudioServer.is_bus_mute(b)
	AudioManager.apply_volume("Places", 0.8)
	check("slider", mute and not AudioServer.is_bus_mute(b) and pl._beds.all(func(x): return x.p.bus == "Places") and pl._shots.all(func(x): return x.bus == "Places"))
	car.queue_free()


func _cost(m: Node, pl: Node) -> void:
	pl.reset()
	pl.hour_override = 14.0
	var worst := 0
	var sum := 0
	var n := 3600
	var all := PackedInt32Array()
	var by := {}
	for i in n:
		var st: int = pl._step
		var t0 := Time.get_ticks_usec()
		pl.update(1.0 / 60.0, Vector3(-380.0 + i * 0.1, 6.0, 680.0))
		var t := Time.get_ticks_usec() - t0
		sum += t
		all.append(t)
		if not by.has(st):
			by[st] = []
		by[st].append(t)
	all.sort()
	worst = all[int(n * 0.999)]
	var line := ""
	for st in by:
		by[st].sort()
		line += "%d:%d " % [st, by[st][by[st].size() / 2]]
	print("  middle time of each step, us: ", line, " all: ", all[n / 2])
	# the same length of work that has nothing to do with sound, to tell our own slow frames from a busy computer's
	var idle := PackedInt32Array()
	for i in n:
		var t0 := Time.get_ticks_usec()
		var x := 0.0
		for k in 400:
			x += sin(k)
		idle.append(Time.get_ticks_usec() - t0)
	idle.sort()
	var slow_step := 0
	for st in by:
		slow_step = maxi(slow_step, by[st][by[st].size() / 2])
	check("frame_cost", all[n / 2] < 80 and slow_step < 200, "middle frame %d us, dearest step %d us, mean %.0f; slowest in a thousand %d us (plain sums on this busy computer: middle %d, slowest %d)" % [
		all[n / 2], slow_step, float(sum) / n, worst, idle[n / 2], idle[int(n * 0.999)]])

func _write_list(path: String) -> void:
	var o := "# The sounds of places\n\nWritten by tools/places_test.gd from scripts/audio/place_table.gd: change the table, not this file.\n\n"
	o += "Loudness is what the table adds to files levelled to -24 LUFS (loops) or -17 to -27 LUFS (single sounds); the mixer adds 9 dB to all. "
	o += "\"Made\": S = synthesis, K = layered and altered Kenney CC0 recordings, SK = both, R = a real recording (CC0). \"Listen first\" marks the doubtful ones.\n"
	var total := 0
	var files := 0
	for t in [["Loops all round", Table.BEDS], ["Loops that stand somewhere", Table.SPOTS], ["Single sounds", Table.SHOTS]]:
		o += "\n## %s\n\n| Sound | File | Where (how much) | Hours | Loudness | How often | Distance | Made |\n|---|---|---|---|---|---|---|---|\n" % t[0]
		for n in t[1]:
			var e: Dictionary = t[1][n]
			total += 1
			files += int(e.get("n", 1))
			var w := PackedStringArray()
			for k in e["in"]:
				w.append(("everywhere" if k == "any" else str(k).replace("_", " ")) + ("" if float(e["in"][k]) == 1.0 else " %.1f" % float(e["in"][k])))
			var where := ", ".join(w)
			if e.has("near"):
				where += "; within %d m of %s" % [int(e.near[1]), e.near[0]]
			if e.has("at"):
				where += "; from the nearest %s" % e.at
			if e.has("on"):
				where += "; from ground that is %s" % " or ".join(PackedStringArray(e.on))
			if str(e.get("if", "")) != "":
				where += "; only: %s" % str(e["if"]).replace("_", " ")
			var often := "steady" if t[1] == Table.BEDS else ("while near" if not e.has("gap") else "every %d to %d s" % [int(e.gap[0]), int(e.gap[1])])
			if str(e.get("if", "")) == "event":
				often = "when it happens"
			o += "| %s | pl_%s%s | %s | %s | %+.0f dB | %s | %s | %s%s |\n" % [e.what, n, " (%d)" % e.n if e.has("n") else "", where,
				_hours(e), e.db, often,
				"all round" if not e.has("d") else "%d to %d m" % [int(e.d[0]), int(e.d[1])], e.how, ", **listen first**" if e.get("doubt", false) else ""]
	o += "\n## The car and steps\n\n| Sound | File | When | Loudness | Made |\n|---|---|---|---|---|\n"
	for n in Table.DETAILS:
		var e: Dictionary = Table.DETAILS[n]
		total += 1
		files += int(e.get("n", 1))
		o += "| %s | pl_%s%s | %s | %+.0f dB | %s |\n" % [e.what, n, " (%d)" % e.n if e.has("n") else "", e.when, e.db, e.how]
	o += "\n%d sounds in %d files.\n" % [total, files]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(o)
	print("LIST %d sounds in %d files -> %s" % [total, files, path])


func _hours(e: Dictionary) -> String:
	if not e.has("h"):
		return "always"
	var o := PackedStringArray()
	for h in (e.h if e.h[0] is Array else [e.h]):
		o.append("%s to %s" % [_clock(h[0]), _clock(h[1])])
	return ", ".join(o)


func _clock(h: float) -> String:
	return "%d.%02d" % [int(h), int(round((h - int(h)) * 60.0))]
