extends SceneTree
## Does the game's sound know where it is? Loads the game to its start menu (no spawn) and asks its AudioManager about
## places in the real map, then runs the ambience by hand there.
##   godot --headless --audio-driver Dummy --path . --quit-after 20000 --script res://tools/sound_places_test.gd
## Set APPDATA to an empty folder first. Prints "TEST sound_places_<check> PASS/FAIL"; exits 1 if any failed.

const HIGH_STREET := Vector3(-1790, 7, 75)
const ESPLANADE := Vector3(-2118, 4, 55)
const MARSH := Vector3(3859, 2, -3114)
const PARK := Vector3(100, 56, 300)
const M2 := Vector3(-1995, 118, 4617)
const PUB := Vector3(-1840, 9, 10)            # the Kings Head, High Street
const RAIL := Vector3(-1985, 6, -238)

var bad := 0
var g: Node3D
var am: Node


func check(n: String, ok: bool, d := "") -> void:
	if not ok:
		bad += 1
	print("TEST sound_places_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	am = g.audio.ambience
	g.audio.set_process(false)          # from here on the ambience is run by hand
	check("road_probe_set", am.road_probe.is_valid())
	check("water_probe_set", am.water_probe.is_valid())
	check("marsh_probe_set", am.marsh_probe.is_valid())
	check("tyre_probe_set", g.audio.surface_probe.is_valid() and g.audio.vehicle_audio.surface_probe.is_valid())
	check("foot_probe_set", g.audio.foot_surface_probe.is_valid())
	check("pubs", am.pubs.size() > 100, str(am.pubs.size()))
	check("rail_bridges", am.bridges.size() / 2 > 30, str(am.bridges.size() / 2))
	am.night_override = 0.0
	var town := _beds(HIGH_STREET)
	var river := _beds(ESPLANADE)
	var marsh := _beds(MARSH)
	var park := _beds(PARK)
	var m2 := _beds(M2)
	var water: Callable = am.water_probe
	check("water_by_the_river", water.call(ESPLANADE) < 90.0 and water.call(PARK) > 400.0 and river[1] < 0.3, "river %.0f m park %.0f m" % [water.call(ESPLANADE), water.call(PARK)])
	check("wind_on_the_marsh", marsh[1] > 0.6 and town[1] < 0.05 and park[1] < 0.05, "marsh %.2f town %.2f" % [marsh[1], town[1]])
	check("m2_louder_than_park", m2[0] > 0.5 and park[0] < 0.1 and town[0] > 0.2 and town[0] < m2[0], "m2 %.2f town %.2f park %.2f" % [m2[0], town[0], park[0]])
	check("quiet_in_rooms", _beds(Vector3(-827, 1500, -650))[1] == 0.0 and water.call(Vector3(-827, 1500, -650)) > 500.0)
	# birds, gulls, pubs and trains are places.gd's now: tools/ambience_places_test.gd
	var map: Resource = g.audio.place_sounds.map
	check("pub_on_the_map", map.nearest("bar", PUB.x, PUB.z, 30.0) >= 0 and map.nearest("bar", PARK.x, PARK.z, 45.0) < 0)
	_ground()
	_trains()
	_steady()
	print("TEST sound_places %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(1 if bad > 0 else 0)


func _beds(at: Vector3) -> PackedFloat32Array:
	am._probe_t = 0.0
	am.update(0.001, at)
	return am.target.duplicate()


func _ask(probe: Callable, at: Vector3) -> String:
	if not probe.is_valid():
		return "nobody"
	probe.call(at)          # the first asks for the tile, which a worker reads
	var places = g.audio.get("places")
	for i in 200:
		OS.delay_msec(20)
		probe.call(at)
		if places != null and places._tiles.has(Vector2i(floori(at.x / 1000.0), floori(at.z / 1000.0))):
			break
	return probe.call(at)


func _ground() -> void:
	var a: Node = g.audio
	var feet := {}
	var tyres := {}
	for p in [["grass", PARK], ["pavement", HIGH_STREET], ["asphalt", M2], ["cobble", null]]:
		if p[1] == null:
			continue
		var at: Vector3 = p[1]
		at.y = Terrain.ground(at.x, at.z)
		feet[p[0]] = _ask(a.foot_surface_probe, at)
		tyres[p[0]] = _ask(a.surface_probe, at)
	check("feet", feet == {"grass": "grass", "pavement": "pavement", "asphalt": "pavement"}, str(feet))
	check("tyres", tyres.grass == "grass" and tyres.asphalt == "asphalt", str(tyres))
	var up := PARK
	up.y = Terrain.ground(up.x, up.z) + 9.0
	check("no_grass_on_a_roof", _ask(a.foot_surface_probe, up) == "pavement")
	if not a.surface_probe.is_valid():
		check("cost", false, "nothing set")
		return
	var t := Time.get_ticks_usec()
	for i in 2000:
		a.foot_surface_probe.call(PARK + Vector3(i * 0.02, 0, 0))
		am.road_probe.call(PARK)
		am.water_probe.call(PARK)
		am.marsh_probe.call(PARK)
	var us := (Time.get_ticks_usec() - t) / 2000.0
	check("cost", us < 150.0, "%.1f us for all four, asked at most a few times a second" % us)


func _trains() -> void:
	var p: Node = g.audio.place_sounds
	p.reset()
	p.dry = true
	p.hour_override = 14.0
	g.audio.listener_v = Vector3.ZERO
	p.trains = 0
	for i in 18000:          # ten minutes by the river bridge
		p.update(1.0 / 30.0, RAIL)
	check("trains_on_the_bridge", p.trains >= 3 and p.trains <= 9, "%d in 10 min" % p.trains)
	p.reset()
	p.trains = 0
	for i in 9000:
		p.update(1.0 / 30.0, PARK)
	check("no_train_in_the_park", p.trains == 0)
	p.reset()
	p.dry = false
	p.hour_override = -1.0


## A drive from the M2 to the river at 25 m/s: no bed moves more than a little in a tenth of a second.
func _steady() -> void:
	var a: Node = g.audio.ambience
	a.level.fill(0.0)
	var worst := 0.0
	var gone := 0.0
	var prev: PackedFloat32Array = a.level.duplicate()
	var top := PackedFloat32Array([0, 0])
	while gone < 1.0:
		gone += 0.1 * 25.0 / M2.distance_to(ESPLANADE)
		a.update(0.1, M2.lerp(ESPLANADE, minf(gone, 1.0)))
		for i in 2:
			worst = maxf(worst, absf(a.level[i] - prev[i]))
			top[i] = maxf(top[i], a.level[i])
		prev = a.level.duplicate()
	check("nothing_jumps_in", worst < 0.08 and top[0] > 0.3, "largest step in 0.1 s: %.3f; highest %s" % [worst, top])
