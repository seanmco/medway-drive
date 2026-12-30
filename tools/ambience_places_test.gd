extends SceneTree
## Do the recorded sounds play where and when they belong, and never more than eight at once?
##   Godot --headless --path . --script res://tools/ambience_places_test.gd -- [route=<file.tsv>] [quick]
## A made-up clock runs faster than real time, so nothing is heard but in the last check. route= writes a line for each
## sound that begins on a round trip Rochester, river, school, Chatham, docks, woods, Hoo, marsh, by day, evening and night, both ways.
## Prints "TEST ambience_places_<check> PASS/FAIL"; exits 1 if any failed.

const AudioManager = preload("res://scripts/audio/audio_manager.gd")
const Table = preload("res://scripts/audio/place_table.gd")
const PlaceMap = preload("res://scripts/audio/place_map.gd")
const SoundPlaces = preload("res://scripts/audio/sound_places.gd")
const DT := 1.0 / 30.0

const HIGH_STREET := Vector2(-1790, 75)
const PUB := Vector2(-1840, 10)
const ESPLANADE := Vector2(-2118, 55)
const BRIDGE := Vector2(-1985, -238)
const CENTRE := Vector2(-380, 680)
const GROUND := Vector2(2141, 629)
const HOO := Vector2(2362, -3095)            # the village
const MARSH := Vector2(3859, -3114)          # open fields beside the marsh
const TIP := Vector2(-4470, 1294)


class FakeEntry extends Node:
	var vehicle: Node3D = null
	func driving() -> bool:
		return vehicle != null


class FakeRooms extends Node:
	var room := ""
	func is_inside() -> String:
		return room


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


class FakeGame extends Node:
	var car_entry: Node = null
	var interiors: Node = null
	var cam_mode := 0
	var playing := true
	var quality := 2


var bad := 0
var g: FakeGame
var m: Node
var pl: Node
var am: Node
var heard := {}            # sound (without its number) -> times it began
var most := 0
var most_loops := 0
var twice := 0             # the same sound beginning while it still sounds
var files := {}            # sound -> files used
var ends := {}             # single sound -> when its last one ends
var now := 0.0
var rows := PackedStringArray(["trip\thour\tx\tz\tplace\tby\tkind\tsound\tdb_at_ear\tmetres\tvoices"])
var trip := ""


func check(n: String, ok: bool, d := "") -> void:
	if not ok:
		bad += 1
	print("TEST ambience_places_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _opt(k: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="):
			return a.substr(k.length() + 1)
	return ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	g = FakeGame.new()
	g.car_entry = FakeEntry.new()
	g.interiors = FakeRooms.new()
	g.add_child(g.car_entry)
	g.add_child(g.interiors)
	root.add_child(g)
	m = AudioManager.new()
	g.add_child(m)
	m.set_process(false)
	m.setup(g, false)
	pl = m.place_sounds
	am = m.ambience
	m.places = SoundPlaces.new()
	check("map", pl.map != null and m.places.setup(m, g))
	pl.seed_rng(11)
	pl.log_to = _began
	pl.dry = true
	await _times()
	await _limits()
	if not "quick" in OS.get_cmdline_user_args():
		await _route()
	_shelter()
	_soft()
	_settings()
	await _really()
	pl.reset()
	g.queue_free()
	for i in 10:
		await process_frame
	print("TEST ambience_places %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(1 if bad > 0 else 0)


func _began(kind: String, file: String, db: float, d: float) -> void:
	var n := file.trim_prefix("pl_")
	if not Table.BEDS.has(n) and not Table.SPOTS.has(n) and not Table.SHOTS.has(n):
		n = n.rstrip("0123456789").trim_suffix("_")
	heard[n] = int(heard.get(n, 0)) + 1
	if not files.has(n):
		files[n] = {}
	files[n][file] = true
	if kind == "shot":
		if float(ends.get(n, -1.0)) > now and not n.begins_with("bell") and not n.begins_with("bus_") and n != "train_pass":
			twice += 1
		ends[n] = now + m.stream(file).get_length()
	elif Table.SPOTS.has(n):
		for s in pl._spots:
			if s.name == n:
				d = pl._far(s.p.global_position)
				db += linear_to_db(minf(2.0, s.p.unit_size / maxf(s.p.global_position.distance_to(m.listener), 1.0)))
	if trip != "":
		rows.append("%s\t%.2f\t%.0f\t%.0f\t%s\t%s\t%s\t%s\t%.1f\t%.0f\t%d" % [trip, pl.hour_override, m.listener.x, m.listener.z, pl.place,
				"car" if g.car_entry.vehicle != null else "foot", kind, file, db, d, pl.voices()])


var _town := [false, false]


## The hum and the marsh wind say nothing when they begin: look.
func _town_began() -> void:
	for i in 2:
		var p: AudioStreamPlayer = [am.hum, am.marsh][i]
		if p.playing and not _town[i]:
			rows.append("%s\t%.2f\t%.0f\t%.0f\t%s\t%s\tloop\t%s\t%.1f\t0\t%d" % [trip, pl.hour_override, m.listener.x, m.listener.z, pl.place,
					"car" if g.car_entry.vehicle != null else "foot", ["amb_traffic", "amb_marsh"][i], linear_to_db(maxf(am.target[i], 0.001)) + [-5.0, -7.0][i], pl.voices()])
		_town[i] = p.playing


func _tick(at: Vector2, h: float) -> void:
	pl.hour_override = h
	am.night_override = 1.0 if h < 5.5 or h > 20.5 else 0.0
	now += DT
	m.tick(DT, Vector3(at.x, 6.0, at.y))
	if trip != "":
		_town_began()
	most = maxi(most, pl.voices())
	most_loops = maxi(most_loops, pl.loops_on())


## Stand somewhere for so many seconds: what began?
func _stand(at: Vector2, h: float, sec: float, fresh := true) -> Dictionary:
	if fresh:
		pl.reset()
		ends.clear()
	heard.clear()
	for i in int(sec / DT):
		_tick(at, h)
		if i % 300 == 0:
			await process_frame
	return heard.duplicate()


## The cell most surrounded by its own kind.
func _spot(kind: String) -> Vector2:
	var id: int = PlaceMap.KINDS.find(kind)
	var best := -1.0
	var at := Vector2.ZERO
	for j in range(4, pl.map.h - 4):
		for i in range(4, pl.map.w - 4):
			if pl.map.grid[j * pl.map.w + i] != id:
				continue
			var n := 0.0
			for dj in [-3, -1, 0, 1, 3]:
				for di in [-3, -1, 0, 1, 3]:
					n += 4.0 if pl.map.grid[(j + dj) * pl.map.w + i + di] == id else 0.0
			var p := Vector2(pl.map.x0 + (i + 0.5) * PlaceMap.CELL, pl.map.z0 + (j + 0.5) * PlaceMap.CELL)
			n -= p.distance_to(Vector2(-300, 400)) / 400.0
			if n > best:
				best = n
				at = p
	return at


## A school with no other near, so that only one playground can be meant.
func _school() -> Vector2:
	var at := HIGH_STREET
	return pl.map.points.school[pl.map.nearest("school", at.x, at.y, 5000.0)]


func _times() -> void:
	pl.match_override = 0
	var woods := _spot("woods")
	var homes := _spot("housing")
	var farm := _spot("farmland")
	var docks := _spot("docks")
	var school := _school()
	# sound, where, hour it must be heard, hour it must not, and a place it must not be heard at the first hour
	var rules := [
		["bed_dawn", homes, 5.5, 13.0, BRIDGE], ["bed_spring_wood", woods, 13.0, 1.0, CENTRE],
		["blackbird", homes, 14.0, 1.0, MARSH], ["robin", woods, 10.0, 1.0, CENTRE], ["crow", farm, 12.0, 1.0, CENTRE],
		["dog_bark", homes, 14.0, 3.0, ESPLANADE], ["dogs_far", farm, 1.0, 13.0, CENTRE], ["fox", woods, 1.0, 13.0, CENTRE],
		["gull_call", ESPLANADE, 12.0, 1.0, woods], ["gull_long", docks, 12.0, 1.0, woods], ["gull_call", TIP, 12.0, 1.0, homes],
		["bed_ducks", ESPLANADE, 12.0, 1.0, homes], ["gull_long", HIGH_STREET, 12.0, 1.0, HOO], ["sheep", MARSH, 12.0, 1.0, CENTRE], ["bed_skylark", MARSH, 12.0, 1.0, CENTRE],
		["bed_mower", homes, 14.0, 21.0, CENTRE], ["bed_pub", PUB, 20.0, 12.0, homes], ["bed_crowd", CENTRE, 13.0, 1.0, homes],
		["bed_playground", school + Vector2(30, 0), 12.6, 15.0, woods], ["bed_playground_far", school + Vector2(200, 0), 12.6, 15.0, woods],
		["cuckoo", null, 9.0, 15.0, CENTRE],
	]
	for r in rules:
		if r[1] == null:                 # the cuckoo calls from a wood beside the fields
			r[1] = _edge()
		var sec := 420.0 if r[0] not in ["cuckoo", "fox", "bed_mower"] else 1500.0
		var yes: Dictionary = await _stand(r[1], r[2], sec)
		var no: Dictionary = await _stand(r[1], r[3], 420.0)
		var off: Dictionary = await _stand(r[4], r[2], 420.0)
		check("%s_%s" % [r[0], "tip" if r[1] == TIP else ("in_rochester" if r[1] == HIGH_STREET else "place_and_time")], yes.has(r[0]) and not no.has(r[0]) and not off.has(r[0]),
				"%d times at %.1f h, %d at %.1f h, %d elsewhere" % [yes.get(r[0], 0), r[2], no.get(r[0], 0), r[3], off.get(r[0], 0)])
	# no school, no playground
	pl.school_override = 0
	var none: Dictionary = await _stand(school + Vector2(30, 0), 12.6, 120.0)
	pl.school_override = -1
	pl.match_override = 1
	var match_day: Dictionary = await _stand(school + Vector2(30, 0), 12.6, 120.0)
	check("no_school_no_playground", not none.has("bed_playground") and not match_day.has("bed_playground"))
	# the football ground, only there and only on match day
	var on: Dictionary = await _stand(GROUND + Vector2(150, 0), 15.5, 300.0)
	var away: Dictionary = await _stand(CENTRE, 15.5, 120.0)
	pl.match_override = 0
	var off_day: Dictionary = await _stand(GROUND + Vector2(150, 0), 15.5, 300.0)
	check("stadium", on.has("bed_stadium") and on.has("stadium_roar") and not away.has("bed_stadium") and not off_day.has("bed_stadium") and not off_day.has("stadium_roar"),
			"roars %d" % on.get("stadium_roar", 0))
	# trains where the rails are
	var line: Dictionary = await _stand(BRIDGE, 14.0, 600.0)
	var field: Dictionary = await _stand(MARSH, 14.0, 600.0)
	check("trains", line.get("train_pass", 0) >= 2 and not field.has("train_pass"), "%d in ten minutes at the bridge" % line.get("train_pass", 0))
	# a parish church strikes four, with more than one of its three strokes
	var church := Vector2.ZERO
	for i in range(0, pl.map.points.church.size(), 3):
		var c: Vector2 = pl.map.points.church[i]
		if c.distance_to(pl.map.points.cathedral[0]) > 1100.0 and pl.map.nearest("church", c.x, c.y, 400.0) == i:
			church = c
			break
	pl.reset()
	files.erase("bell_parish")
	await _stand(church, 15.99, 60.0)
	var struck: Dictionary = await _stand(church, 16.0, 45.0, false)
	check("church_strikes_four", struck.get("bell_parish", 0) == 4 and files.get("bell_parish", {}).size() >= 2, "%s, files %d" % [str(struck.get("bell_parish", 0)), files.get("bell_parish", {}).size()])
	pl.match_override = -1


## In a field with a wood 120 to 260 m away.
func _edge() -> Vector2:
	var id: int = PlaceMap.KINDS.find("farmland")
	for j in range(10, pl.map.h - 10):
		for i in range(10, pl.map.w - 10):
			if pl.map.grid[j * pl.map.w + i] != id:
				continue
			var p := Vector2(pl.map.x0 + (i + 0.5) * PlaceMap.CELL, pl.map.z0 + (j + 0.5) * PlaceMap.CELL)
			var n := 0
			for k in 12:
				n += 1 if PlaceMap.KINDS[pl.map.cell(p.x + cos(TAU * k / 12.0) * 190.0, p.y + sin(TAU * k / 12.0) * 190.0)] == "woods" else 0
			if n >= 4 and PlaceMap.KINDS[pl.map.cell(p.x + 64, p.y)] == "farmland" and PlaceMap.KINDS[pl.map.cell(p.x - 64, p.y)] == "farmland":
				return p
	return HOO


## The busiest moments there are: match day, the clock and a train together, in every kind of place, High and Low.
func _limits() -> void:
	for q in [2, 0]:
		g.quality = q
		most = 0
		most_loops = 0
		twice = 0
		pl.match_override = 1
		for k in PlaceMap.KINDS:
			if not PlaceMap.KINDS.find(k) in Array(pl.map.grid):
				continue
			var at := _spot(k)
			await _stand(at, 11.98, 40.0)
			pl.strike(12)
			pl.send_train()
			await _stand(at, 12.6, 50.0, false)
			await _stand(at, 22.0, 40.0, false)
		await _stand(GROUND + Vector2(100, 0), 15.5, 200.0)
		var cap := 8 if q == 2 else 6
		check("limit_%s" % ("high" if q == 2 else "low"), most <= cap and most >= cap - 1, "%d voices at most, %d loops" % [most, most_loops])
		check("nothing_doubled_%s" % ("high" if q == 2 else "low"), twice == 0, str(twice))
	g.quality = 2
	pl.match_override = -1


func _route() -> void:
	var school := _school()
	var way := [HIGH_STREET, PUB, ESPLANADE, BRIDGE, school + Vector2(40, 0), CENTRE, _spot("docks"), _spot("woods"), GROUND + Vector2(200, 0), HOO, MARSH]
	most = 0
	twice = 0
	var car := FakeCar.new()
	g.add_child(car)
	pl.match_override = 1
	for t in [["dawn", 5.5], ["day", 12.4], ["match", 15.4], ["evening", 20.5], ["night", 1.0]]:
		if t[0] == "day":
			pl.match_override = 0
		for back in [false, true]:
			trip = "%s_%s" % [t[0], "back" if back else "out"]
			pl.match_override = 1 if t[0] == "match" else 0
			pl.reset()
			ends.clear()
			heard.clear()
			var road: Array = way.duplicate()
			if back:
				road.reverse()
			var h: float = t[1]
			for i in road.size():
				g.car_entry.vehicle = null
				for f in int(45.0 / DT):                 # on foot: 45 s of slow walking about
					_tick(road[i] + Vector2(sin(f * 0.004) * 12.0, 0), h)
					if f % 300 == 0:
						await process_frame
				if i == road.size() - 1:
					break
				g.car_entry.vehicle = car                 # then by car to the next, 25 m/s
				var a: Vector2 = road[i]
				var b: Vector2 = road[i + 1]
				var n := int(a.distance_to(b) / 25.0 / DT) + 1
				for f in n:
					var p := a.lerp(b, float(f) / n)
					car.global_position = Vector3(p.x, 5.0, p.y)
					_tick(p, h)
					if f % 300 == 0:
						await process_frame
			g.car_entry.vehicle = null
			print("  route %s: %d different sounds, %d begun" % [trip, heard.size(), heard.values().reduce(func(x, y): return x + y, 0)])
	trip = ""
	pl.match_override = -1
	car.queue_free()
	check("route_limit", most <= 8, "%d voices at most, %d sounds begun" % [most, rows.size() - 1])
	check("route_nothing_doubled", twice == 0, str(twice))
	if _opt("route") != "":
		var f := FileAccess.open(_opt("route"), FileAccess.WRITE)
		f.store_string("\n".join(rows) + "\n")


## Quieter in a car and in a room.
func _shelter() -> void:
	var level := func() -> float:
		var s := 0.0
		for b in pl._beds + pl._spots:
			s += b.now
		return s
	pl.match_override = 0
	var got := []
	for how in ["out", "car", "room"]:
		pl.reset()
		var car := FakeCar.new()
		g.add_child(car)
		car.global_position = Vector3(CENTRE.x, 5, CENTRE.y)
		g.car_entry.vehicle = car if how == "car" else null
		g.interiors.room = "shop" if how == "room" else ""
		for i in 900:
			_tick(CENTRE, 13.0)
		got.append(level.call())
		g.car_entry.vehicle = null
		g.interiors.room = ""
		_tick(CENTRE, 13.0)
		car.queue_free()
	check("quieter_in_a_car", got[1] < got[0] * 0.75 and got[1] > got[0] * 0.4, "%.2f, in the car %.2f" % [got[0], got[1]])
	check("quieter_in_a_room", got[2] < got[0] * 0.3, "%.2f, in a room %.2f" % [got[0], got[2]])


## From one place to another at once: every loop comes from silence, goes to silence, and none moves in a jump.
func _soft() -> void:
	pl.reset()
	var worst := 0.0
	var start := 0.0
	var stop := 0.0
	var was := {}
	for i in int(60.0 / DT):
		_tick(CENTRE if i < 900 else MARSH, 13.0)
		var here := {}
		for b in pl._beds + pl._spots:
			if b.on:
				here[b.name] = b.now
				if was.has(b.name):
					worst = maxf(worst, absf(b.now - was[b.name]))
				else:
					start = maxf(start, b.now)
		for n in was:
			if not here.has(n):
				stop = maxf(stop, was[n])
		was = here
	check("soft_fades", worst < 0.03 and start < 0.02 and stop < 0.006, "largest step in a frame %.4f, begins at %.4f, ends at %.4f" % [worst, start, stop])


func _settings() -> void:
	var b := AudioServer.get_bus_index("Places")
	var a := AudioServer.get_bus_index("Ambience")
	AudioManager.apply_volume("Places", 0.0)
	AudioManager.apply_volume("Ambience", 0.0)
	var mute := AudioServer.is_bus_mute(b) and AudioServer.is_bus_mute(a)
	AudioManager.apply_volume("Places", 0.8)
	AudioManager.apply_volume("Ambience", 0.8)
	var right: bool = am.hum.bus == &"Ambience" and am.marsh.bus == &"Ambience"
	for x in pl._beds + pl._spots:
		right = right and x.p.bus == &"Places"
	for p in pl._shots:
		right = right and p.bus == &"Places"
	var sends := AudioServer.get_bus_send(b) == &"Master" and AudioServer.get_bus_send(a) == &"Master"
	check("volume_and_mute", mute and right and sends and not AudioServer.is_bus_mute(b))


## In real time, with the players on: what the mixer really plays, and that loops begin somewhere else each time.
func _really() -> void:
	pl.reset()
	pl.dry = false
	pl.match_override = 1
	var worst := 0
	var at := GROUND + Vector2(100, 0)
	var t0 := Time.get_ticks_msec()
	var last := t0
	while Time.get_ticks_msec() - t0 < 25000:
		await process_frame
		var t := Time.get_ticks_msec()
		if t == last:
			continue
		pl.hour_override = 15.5
		m.tick((t - last) / 1000.0, Vector3(at.x, 6.0, at.y))
		last = t
		var n := 0
		for p in pl.get_children() + am.get_children():
			n += int(p.playing)
		worst = maxi(worst, n)
	check("really_playing", worst <= 8 and worst >= 3, "%d players at most" % worst)
	var from := []
	for k in 3:
		pl.reset()
		for i in 60:
			m.tick(DT, Vector3(at.x, 6.0, at.y))
		for b in pl._beds:
			if b.name == "bed_stadium" and b.on:
				await process_frame
				from.append(snappedf(b.p.get_playback_position(), 0.1))
	check("begins_elsewhere", from.size() == 3 and (from[0] != from[1] or from[1] != from[2]), str(from))
	pl.match_override = -1
