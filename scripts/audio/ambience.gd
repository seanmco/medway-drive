extends Node
## The two sounds of the town that have no place: the hum of traffic, by the size of the roads, and the wind on the
## marshes. Two loops, made once; levels are re-aimed every PROBE_EVERY s and eased every frame; a loop at silence is
## stopped so it costs no mixing. update() allocates nothing.
## Birds, gulls, pubs and trains were made up here until 2.4.0. They are recordings now and belong to places.gd, which
## also counts the voices of both scripts: it says when one of these two has to be quiet (cut).
##
## The world is described by the integrator (all optional; anything missing stays silent or uses a fallback):
##   road_probe:  Callable(pos) -> float 0..1, how big the roads near pos are (0 lanes, 0.3 residential,
##                0.6 B road, 1.0 A road / dual carriageway). Fallback: traffic cars within 120 m / 10.
##   water_probe: Callable(pos) -> float metres to the Medway or the estuary shore (read by places.gd: gulls, ducks).
##   marsh_probe: Callable(pos) -> float 0..1, how open / marshy the ground round pos is.
##   add_pub(pos), add_rail_bridge(a, b): positions from the map data, kept for the tools; places.gd has its own points.
##   daynight: the DayNight node (reads .night 0..1 and .hour).

const PROBE_EVERY := 0.5
const IN_CAR := 0.6                # the town heard from inside a car: with the engine and tyres at full level it clipped

var mgr: Node = null
var daynight: Node = null
var traffic: Node = null
var road_probe: Callable = Callable()
var water_probe: Callable = Callable()
var marsh_probe: Callable = Callable()
var pubs := PackedVector3Array()
var bridges := PackedVector3Array()   # pairs: a0, b0, a1, b1, ...
var night_override := -1.0            # tests: >= 0 replaces daynight.night

var hum: AudioStreamPlayer
var marsh: AudioStreamPlayer
## Target and current linear levels: hum, marsh.
var target := PackedFloat32Array([0.0, 0.0])
var level := PackedFloat32Array([0.0, 0.0])
var cut: Array[bool] = [false, false]      # set by places.gd: louder sounds have the voices

var _probe_t := 0.0
var _life := 0.0                   # s, for the slow swell of the beds
var _rng := RandomNumberGenerator.new()


func setup(manager: Node) -> void:
	mgr = manager
	name = "Ambience"
	_rng.randomize()
	hum = _p2("amb_traffic")
	marsh = _p2("amb_marsh")


func _p2(sound: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = mgr.BUS_AMBIENCE
	p.stream = mgr.stream(sound)
	add_child(p)
	return p


func add_pub(pos: Vector3) -> void:
	pubs.append(pos)


func add_rail_bridge(a: Vector3, b: Vector3) -> void:
	bridges.append(a)
	bridges.append(b)


func night() -> float:
	if night_override >= 0.0:
		return night_override
	if daynight != null and is_instance_valid(daynight) and daynight.get("night") != null:
		return float(daynight.get("night"))
	return 0.0


## How many of the two sound now (places.gd counts them among its voices).
func voices() -> int:
	return int(hum.playing) + int(marsh.playing)


func update(dt: float, lis: Vector3) -> void:
	_probe_t -= dt
	if _probe_t <= 0.0:
		_probe_t = PROBE_EVERY
		_aim(lis)
	var k := minf(1.0, dt * 0.8)
	for i in 2:
		level[i] += ((0.0 if cut[i] else target[i]) - level[i]) * k
	# each swells and sinks slowly and runs a little fast or slow, at different rates: the short loops (10 to 14 s)
	# then never line up the same way twice
	_life += dt
	var t := _life
	_bed(0, hum, 0.88 + 0.12 * sin(t * 0.13), 1.0 + 0.02 * sin(t * 0.041))
	_bed(1, marsh, 0.8 + 0.2 * sin(t * 0.17) * sin(t * 0.061 + 0.5), 1.0 + 0.04 * sin(t * 0.037))


func _aim(lis: Vector3) -> void:
	var day := 1.0 - night()
	var road := 0.0
	if road_probe.is_valid():
		road = clampf(float(road_probe.call(lis)), 0.0, 1.0)
	else:
		road = clampf(_cars_near(lis, 120.0) / 10.0, 0.0, 1.0)
	target[0] = road * (0.55 + 0.45 * day) * 0.6
	var open := clampf(float(marsh_probe.call(lis)), 0.0, 1.0) if marsh_probe.is_valid() else 0.0
	target[1] = open * 0.7
	var va: Node = mgr.vehicle_audio if mgr != null else null
	if va != null and va.vehicle != null and not va.is_boat:
		for i in 2:
			target[i] *= IN_CAR

func _cars_near(lis: Vector3, r: float) -> float:
	if traffic == null or not is_instance_valid(traffic):
		return 0.0
	var cars = traffic.get("cars")
	if not (cars is Array):
		return 0.0
	var n := 0.0
	var r2 := r * r
	for c in cars:
		if c != null and c.alive and c.global_position.distance_squared_to(lis) < r2:
			n += 1.0
	return n


func _bed(i: int, p: AudioStreamPlayer, swell: float, pitch: float) -> void:
	var vol := level[i] * swell
	if vol < 0.01:
		if p.playing:
			p.stop()
		return
	if not p.playing:
		var pl: Node = mgr.place_sounds
		if pl != null and not pl.may_loop():
			level[i] = 0.0                # every voice is taken: wait in silence, so that it still comes in softly
			return
	p.volume_db = linear_to_db(vol)
	p.pitch_scale = pitch
	if not p.playing:
		p.play(_rng.randf() * 9.0)


## Send a train now over the nearest rails (tests, missions).
func send_train(_lis: Vector3) -> void:
	if mgr != null and mgr.place_sounds != null:
		mgr.place_sounds.send_train()
